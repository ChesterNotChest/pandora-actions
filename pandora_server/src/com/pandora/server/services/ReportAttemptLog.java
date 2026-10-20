package com.pandora.server.services;

import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.GenerationOutcome;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.atomic.AtomicReference;

/**
 * 每个「持有者 + 日期」最近一次生成尝试的结局。
 *
 * <p>每次投递分配一个进程内 ticket；只有当前最新 ticket 的完成、失败、CAS
 * 拒绝或队列拒绝才能更新状态。旧任务晚到只能空操作，不能把新任务重新标成
 * 生成中/成功/失败。这样同一人日有两个排队任务时，仍有任务未完成就不会
 * 出现 {@code canRetry=true}，旧成功也不能抹掉新失败。
 *
 * <p>重启后记录丢失，允许退化为「有报告 + 无尝试记录」；不建立失败审计，
 * 不新增失败表或列。
 */
@Component
public class ReportAttemptLog {

    private final ConcurrentMap<String, Entry> attempts = new ConcurrentHashMap<>();
    private final AtomicLong ticketSequence = new AtomicLong();

    /**
     * 投递新任务时登记一次最新尝试。
     *
     * <p>只有投递入口调用；后台任务开始时不得再次调用，否则旧任务会重新
     * 成为最新。
     *
     * @return 本次投递的进程内 ticket
     */
    public Ticket begin(Long holderId, LocalDate date) {
        long ticketId = ticketSequence.incrementAndGet();
        attempts.put(key(holderId, date), new Entry(ticketId, GenerationAttempt.inProgress()));
        return new Ticket(holderId, date, ticketId);
    }

    /**
     * 仅当最近一次尝试是真实失败时，原子地登记新的重试 ticket。
     *
     * @return 取得资格时返回新 ticket；成功、无原文、生成中、无记录均空
     */
    public Optional<Ticket> beginRetry(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        String key = key(holderId, date);
        AtomicReference<Ticket> claimed = new AtomicReference<>();
        attempts.compute(key, (ignored, current) -> {
            if (current != null && GenerationOutcome.FAILED.value().equals(current.attempt.outcome())) {
                long ticketId = ticketSequence.incrementAndGet();
                Ticket ticket = new Ticket(holderId, date, ticketId);
                claimed.set(ticket);
                return new Entry(ticketId, GenerationAttempt.inProgress());
            }
            return current;
        });
        return Optional.ofNullable(claimed.get());
    }

    /**
     * 只有当前仍为该 ticket 时才记录结局。
     *
     * @return 是否真正写入；旧 ticket 或已被更新 ticket 取代时返回 false
     */
    public boolean record(Ticket ticket, GenerationAttempt attempt) {
        if (ticket == null || attempt == null) {
            return false;
        }
        AtomicBoolean updated = new AtomicBoolean(false);
        attempts.computeIfPresent(key(ticket.holderId, ticket.date), (ignored, current) -> {
            if (current.ticketId != ticket.id) {
                return current;
            }
            updated.set(true);
            return new Entry(ticket.id, attempt);
        });
        return updated.get();
    }

    /** 最近一次尝试是否为真实失败；重启后无记录时为 {@code false}。 */
    public boolean canRetry(Long holderId, LocalDate date) {
        return last(holderId, date)
                .map(attempt -> GenerationOutcome.FAILED.value().equals(attempt.outcome()))
                .orElse(false);
    }

    /**
     * 取最近一次尝试。
     *
     * @param holderId 被分析用户
     * @param date     报告日期
     */
    public Optional<GenerationAttempt> last(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return Optional.empty();
        }
        return Optional.ofNullable(attempts.get(key(holderId, date)))
                .map(Entry::attempt);
    }

    private static String key(Long holderId, LocalDate date) {
        return holderId + "@" + date;
    }

    /** 一次投递的进程内身份；不进入持久化，也不进入 API。 */
    public record Ticket(Long holderId, LocalDate date, long id) {
    }

    private record Entry(long ticketId, GenerationAttempt attempt) {
    }
}
