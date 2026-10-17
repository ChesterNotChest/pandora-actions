package com.pandora.server.tests;

import com.pandora.server.repositories.AIReportRepository;
import com.pandora.server.schema.AIReport;

import java.time.LocalDate;
import java.time.LocalDateTime;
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
    private final AtomicLong sequence = new AtomicLong();

    @Override
    public <S extends AIReport> S save(S entity) {
        if (EntityIds.read(entity, "id") == null) {
            EntityIds.assign(entity, "id", sequence.incrementAndGet());
            // 建库时由 DEFAULT CURRENT_TIMESTAMP 盖章，这里照着做。
            EntityIds.assign(entity, "createdAt", LocalDateTime.now());
        }
        // updated_at 随更新自动刷新的行为也照搬：读取时要用它作为生成时间。
        EntityIds.assign(entity, "updatedAt", LocalDateTime.now());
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
    public Optional<AIReport> findByHolderIdAndReportDate(Long holderId, LocalDate reportDate) {
        return Optional.ofNullable(byKey.get(key(holderId, reportDate)));
    }

    @Override
    public List<AIReport> findByHolderIdOrderByReportDateDesc(Long holderId) {
        List<AIReport> found = new ArrayList<>(byKey.values().stream()
                .filter(report -> report.getHolderId().equals(holderId))
                .toList());
        found.sort(Comparator.comparing(AIReport::getReportDate).reversed());
        return found;
    }

    @Override
    public Optional<AIReport> findFirstByHolderIdOrderByReportDateDesc(Long holderId) {
        return findByHolderIdOrderByReportDateDesc(holderId).stream().findFirst();
    }

    private static String key(Long holderId, LocalDate reportDate) {
        return holderId + "@" + reportDate;
    }
}
