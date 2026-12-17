package com.pandora.server.services;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshotCodec;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;



import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.AuditStatsResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.BusinessAuditLog;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.OffsetDateTime;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 系统日志的只读查询与最近 52 周统计。
 *
 * <p>权限先于参数校验：非管理员即使提交非法日期也只得到 403，不能借字段错误探测
 * 记录范围。列表条件、计数与取页使用同一谓词；默认范围为当前业务日及此前六个
 * 业务日，最长 31 个业务日。
 *
 * <p>统计窗口独立于列表筛选：固定为当前业务日所在周的周一往前 51 周至本周末周日，
 * 共 364 个业务日。数据库按业务日聚合，服务层只做零填充与总量求和；查询失败原样
 * 冒泡，不伪装成全零。
 */
@Service
public class AuditLogService {

    static final int DEFAULT_SIZE = 20;
    static final int DEFAULT_RANGE_DAYS = 7;
    static final int MAX_RANGE_DAYS = 31;
    static final int STATS_WEEKS = 52;

    private final BusinessAuditLogRepository logs;
    private final PermissionService permissions;
    private final BusinessDate dates;
    private final BusinessTime times;

    public AuditLogService(BusinessAuditLogRepository logs,
                           PermissionService permissions,
                           BusinessDate dates,
                           BusinessTime times) {
        this.logs = logs;
        this.permissions = permissions;
        this.dates = dates;
        this.times = times;
    }

    /** 兼容旧调用：不按结果筛选。 */
    @Transactional(readOnly = true)
    public PageResult<AuditLogItem> page(UserFact actor,
                                         String startText,
                                         String endText,
                                         String actorKeyword,
                                         String actionText,
                                         String targetTypeText,
                                         int page,
                                         int size) {
        return page(actor, startText, endText, actorKeyword, actionText, targetTypeText,
                null, page, size);
    }

    /**
     * 读取系统日志。
     *
     * @param success 可选结果筛选；缺省返回全部
     */
    @Transactional(readOnly = true)
    public PageResult<AuditLogItem> page(UserFact actor,
                                         String startText,
                                         String endText,
                                         String actorKeyword,
                                         String actionText,
                                         String targetTypeText,
                                         Boolean success,
                                         int page,
                                         int size) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.audt,
                new ResourceFacts(null, List.of()));
        DateRange range = range(startText, endText);
        String keyword = normalizeKeyword(actorKeyword);
        AuditAction action = parseAction(actionText);
        AuditTargetType targetType = parseTargetType(targetTypeText);
        validatePaging(page, size);

        Instant from = times.startOfDay(range.start());
        Instant to = times.startOfDay(range.end().plusDays(1));
        long total = logs.count(from, to, keyword, action, targetType, success);
        long offset = (long) page * size;
        if (com.pandora.server.services.shared.Paging.beyondIntOffset(offset)) {
            return new PageResult<>(List.of(), page, size, total, true);
        }
        List<AuditLogItem> items = new ArrayList<>();
        if (offset < total) {
            for (BusinessAuditLog row : logs.page(from, to, keyword, action, targetType,
                    success, Math.toIntExact(offset), size)) {
                items.add(toItem(row));
            }
        }
        return PageResult.of(items, page, size, total);
    }

    /**
     * 最近 52 周按业务日聚合的操作结果统计。
     *
     * <p>窗口固定，不接受任何列表筛选参数；{@code days} 升序且每天都有条目，
     * 未来日期 future=true 且计数为 0，总量只由这些分日计数求和。
     */
    @Transactional(readOnly = true)
    public AuditStatsResponse stats(UserFact actor) {
        permissions.require(actor, PermissionOperation.view, PermissionResource.audt,
                new ResourceFacts(null, List.of()));
        LocalDate asOf = dates.today();
        LocalDate windowStart = asOf.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))
                .minusWeeks(STATS_WEEKS - 1L);
        LocalDate windowEnd = asOf.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));

        Instant from = times.startOfDay(windowStart);
        Instant to = times.startOfDay(windowEnd.plusDays(1));
        String offset = OffsetDateTime.ofInstant(times.now(), times.zone())
                .getOffset().getId();
        Map<LocalDate, long[]> byDate = new HashMap<>();
        for (Object[] row : logs.countDailyByBusinessDate(from, to, offset)) {
            LocalDate date = businessDate(row[0]);
            long succeeded = number(row[1]);
            long failed = number(row[2]);
            byDate.put(date, new long[]{succeeded, failed});
        }

        List<AuditStatsResponse.AuditDayStat> days = new ArrayList<>(364);
        long total = 0;
        long succeeded = 0;
        long failed = 0;
        LocalDate date = windowStart;
        while (!date.isAfter(windowEnd)) {
            boolean future = date.isAfter(asOf);
            long[] counts = byDate.getOrDefault(date, new long[]{0, 0});
            long daySucceeded = future ? 0 : counts[0];
            long dayFailed = future ? 0 : counts[1];
            long dayTotal = daySucceeded + dayFailed;
            days.add(new AuditStatsResponse.AuditDayStat(
                    date, daySucceeded, dayFailed, dayTotal, future));
            succeeded += daySucceeded;
            failed += dayFailed;
            total += dayTotal;
            date = date.plusDays(1);
        }
        return new AuditStatsResponse(windowStart, windowEnd, asOf,
                total, succeeded, failed, days);
    }

    private static AuditLogItem toItem(BusinessAuditLog row) {
        return new AuditLogItem(
                row.getId(),
                row.getOccurredAt(),
                row.getActorUserId(),
                row.getActorName(),
                row.getActorPosition(),
                row.getAction(),
                row.getTargetType(),
                row.getTargetId(),
                row.getRelatedType(),
                row.getRelatedId(),
                row.isSuccess(),
                row.getErrorCode(),
                row.getErrorReason(),
                AuditSnapshotCodec.decode(row.getBeforeJson()),
                AuditSnapshotCodec.decode(row.getAfterJson()),
                row.isBeforeTruncated(),
                row.isAfterTruncated());
    }

    private static LocalDate businessDate(Object value) {
        if (value instanceof java.sql.Date sqlDate) {
            return sqlDate.toLocalDate();
        }
        if (value instanceof LocalDate localDate) {
            return localDate;
        }
        if (value instanceof LocalDateTime localDateTime) {
            return localDateTime.toLocalDate();
        }
        if (value instanceof java.util.Date date) {
            return date.toInstant().atZone(java.time.ZoneOffset.UTC).toLocalDate();
        }
        return LocalDate.parse(String.valueOf(value));
    }

    private static long number(Object value) {
        return value instanceof Number number ? number.longValue() : 0L;
    }

    private DateRange range(String startText, String endText) {
        LocalDate start = parseDate(startText, "start");
        LocalDate end = parseDate(endText, "end");
        if (start == null && end == null) {
            end = dates.today();
            start = end.minusDays(DEFAULT_RANGE_DAYS - 1L);
        }
        if (start == null || end == null) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("start", "start 与 end 必须成对提供",
                            "end", "start 与 end 必须成对提供"));
        }
        if (start.isAfter(end)) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("start", "起始日期不得晚于结束日期",
                            "end", "结束日期不得早于起始日期"));
        }
        long days = ChronoUnit.DAYS.between(start, end) + 1;
        if (days > MAX_RANGE_DAYS) {
            throw new BusinessException("VALIDATION_FAILED", 400, "请求参数校验失败",
                    Map.of("start", "日期范围最多 31 个业务日",
                            "end", "日期范围最多 31 个业务日"));
        }
        return new DateRange(start, end);
    }

    private static LocalDate parseDate(String text, String field) {
        if (text == null || text.isBlank()) {
            return null;
        }
        try {
            return LocalDate.parse(text.trim());
        } catch (DateTimeParseException ex) {
            throw BusinessException.invalid(field, "日期格式应为 YYYY-MM-DD");
        }
    }

    private static String normalizeKeyword(String keyword) {
        if (keyword == null) {
            return null;
        }
        String trimmed = keyword.strip();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static AuditAction parseAction(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        try {
            return AuditAction.valueOf(text.trim());
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("action", "未知动作码");
        }
    }

    private static AuditTargetType parseTargetType(String text) {
        if (text == null || text.isBlank()) {
            return null;
        }
        try {
            return AuditTargetType.valueOf(text.trim());
        } catch (IllegalArgumentException ex) {
            throw BusinessException.invalid("targetType", "未知目标类型");
        }
    }

    private static void validatePaging(int page, int size) {
        if (page < 0) {
            throw BusinessException.invalid("page", "页码不能为负数");
        }
        if (size < 1 || size > 100) {
            throw BusinessException.invalid("size", "每页数量须为 1 至 100");
        }
    }

    private record DateRange(LocalDate start, LocalDate end) {
    }
}
