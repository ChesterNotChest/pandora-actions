package com.pandora.server.services;

import com.pandora.server.requests.AIReportDtos.GenerationAttempt;
import com.pandora.server.requests.AIReportDtos.GenerationOutcome;
import org.springframework.stereotype.Component;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * 每个「持有者 + 日期」最近一次生成尝试的结局。
 *
 * <h2>为什么需要它</h2>
 *
 * <p>报告表只留成功的结果 —— 不合格的输出不落库。于是读取时会出现一个
 * 说不清的场景：<b>当天已有旧报告，而最近一次生成失败了</b>。只看报告表，
 * 这跟「今天生成成功、只是内容旧」长得一模一样。
 *
 * <p>规格要求两者可区分，且旧报告不能被标成本次结果。故这里单独记一份
 * 「最近一次尝试怎么了」，读取时随报告一起给出，并据最新状态派生
 * {@code canRetry}。重试只允许本人当日最近一次真实失败，且同一时刻只允许
 * 一个重试把 {@code FAILED} 原子地换成 {@code IN_PROGRESS}。
 *
 * <h2>进程内存储的代价</h2>
 *
 * <p>重启后「上一次失败」这条记录会丢，读取会退化成「有报告 + 无尝试记录」。
 * 该限制已确认接受：允许重启丢失，不为生成失败建立持久化审计，也不新增
 * 失败表或列。报告内容与日志原文不受影响。
 */
@Component
public class ReportAttemptLog {

    private final ConcurrentMap<String, GenerationAttempt> attempts = new ConcurrentHashMap<>();

    /**
     * 记一次尝试。
     *
     * @param holderId 被分析用户
     * @param date     报告日期
     * @param attempt  结局
     */
    public void record(Long holderId, LocalDate date, GenerationAttempt attempt) {
        if (holderId == null || date == null || attempt == null) {
            return;
        }
        attempts.put(key(holderId, date), attempt);
    }

    /**
     * 标记一次生成开始。
     *
     * <p>开始后最新状态为 {@code IN_PROGRESS}，读取时 {@code canRetry} 为
     * {@code false}，避免在自动生成进行中再启动重试。
     */
    public void begin(Long holderId, LocalDate date) {
        record(holderId, date, GenerationAttempt.inProgress());
    }

    /**
     * 仅当最近一次尝试是真实失败时，原子地进入重试。
     *
     * <p>成功、无原文、生成中、从未尝试或重启后无记录都不会被放行；并发
     * 点击只有一个调用能把 {@code FAILED} 换成 {@code IN_PROGRESS}。
     *
     * @return 是否成功取得本次重试资格
     */
    public boolean beginRetry(Long holderId, LocalDate date) {
        if (holderId == null || date == null) {
            return false;
        }
        String key = key(holderId, date);
        AtomicBoolean started = new AtomicBoolean(false);
        attempts.compute(key, (ignored, current) -> {
            if (current != null && GenerationOutcome.FAILED.value().equals(current.outcome())) {
                started.set(true);
                return GenerationAttempt.inProgress();
            }
            return current;
        });
        return started.get();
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
        return Optional.ofNullable(attempts.get(key(holderId, date)));
    }

    private static String key(Long holderId, LocalDate date) {
        return holderId + "@" + date;
    }
}
