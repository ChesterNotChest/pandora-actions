package com.pandora.server.tests.AIReportTest;

import com.pandora.server.tests.shared.EntityIds;

import com.pandora.server.tests.*;

import com.pandora.server.repositories.AIReportRepository.AIReportRepository;
import com.pandora.server.schema.AIReport;
import com.pandora.server.schema.AccountStatus;

import java.time.LocalDate;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 报告仓储的内存实现。
 *
 * <p>它<b>照着唯一键 {@code (holder_id, report_date)} 落库</b>：
 * 同一人同一天写两次只会留下一条。人日唯一这一条因此可以在没有数据库的
 * 情况下被测到。
 */
class InMemoryAIReportRepository implements AIReportRepository {

    private final Map<String, AIReport> byKey = new LinkedHashMap<>();
    /** 日志表现存原文，按日志行标识；用于复现「提交前核验输入仍是当前原文」。 */
    private final Map<Long, String> journalContent = new java.util.HashMap<>();
    /** 非空时下一次写入直接抛错。 */
    private RuntimeException failure;
    private final AtomicLong sequence = new AtomicLong();

    /** 登记一条日志行的当前原文。 */
    void journal(long journalId, String content) {
        journalContent.put(journalId, content);
    }

    /** 让下一次写入抛错，用于验证「写入失败」也被记录。 */
    void failWith(RuntimeException failure) {
        this.failure = failure;
    }

    /** 测试用：把一份报告标记为逻辑停用，模拟全局逻辑删除后的存量。 */
    void disable(Long holderId, LocalDate reportDate) {
        AIReport report = byKey.get(key(holderId, reportDate));
        if (report != null) {
            EntityIds.assign(report, "status", AccountStatus.DISABLED);
        }
    }

    @Override
    public <S extends AIReport> S save(S entity) {
        if (EntityIds.read(entity, "id") == null) {
            EntityIds.assign(entity, "id", sequence.incrementAndGet());
            // 建库时由 DEFAULT CURRENT_TIMESTAMP 盖章，这里照着做。
            EntityIds.assign(entity, "createdAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        }
        // updated_at 随更新自动刷新的行为也照搬：读取时要用它作为生成时间。
        EntityIds.assign(entity, "updatedAt", Instant.now().truncatedTo(ChronoUnit.MILLIS));
        byKey.put(key(entity.getHolderId(), entity.getReportDate()), entity);
        return entity;
    }

    @Override
    public Optional<AIReport> findById(Long id) {
        return byKey.values().stream().filter(report -> report.getId().equals(id)).findFirst();
    }

    @Override
    public boolean existsById(Long id) {
        return findById(id).isPresent();
    }

    @Override
    public List<AIReport> findAll() {
        return List.copyOf(byKey.values());
    }

    @Override
    public long count() {
        return byKey.size();
    }

    @Override
    public Optional<AIReport> findByHolderIdAndReportDateAndStatus(
            Long holderId, LocalDate reportDate, AccountStatus status) {
        return Optional.ofNullable(byKey.get(key(holderId, reportDate)))
                .filter(report -> report.getStatus() == status);
    }

    @Override
    public List<AIReport> findByHolderIdAndStatusOrderByReportDateDesc(Long holderId, AccountStatus status) {
        List<AIReport> found = new ArrayList<>(byKey.values().stream()
                .filter(report -> report.getHolderId().equals(holderId))
                .filter(report -> report.getStatus() == status)
                .toList());
        found.sort(Comparator.comparing(AIReport::getReportDate).reversed());
        return found;
    }

    @Override
    public Optional<AIReport> findFirstByHolderIdAndStatusOrderByReportDateDesc(
            Long holderId, AccountStatus status) {
        return findByHolderIdAndStatusOrderByReportDateDesc(holderId, status).stream().findFirst();
    }

    @Override
    public int writeIfSourceCurrent(Long holderId, LocalDate reportDate, String reportContent,
                                    String sourceDigest, long journalId, String currentContent) {
        if (failure != null) {
            throw failure;
        }
        String stored = journalContent.get(journalId);
        if (stored == null || !stored.equals(currentContent)) {
            // 日志行里已不是这份原文：本次结果过时，影响 0 行。
            return 0;
        }
        AIReport existing = byKey.get(key(holderId, reportDate));
        if (existing != null) {
            existing.replaceContent(reportContent, sourceDigest);
            save(existing);
            return 2;
        }
        save(new AIReport(holderId, reportDate, reportContent, sourceDigest));
        return 1;
    }

    private static String key(Long holderId, LocalDate reportDate) {
        return holderId + "@" + reportDate;
    }
}
