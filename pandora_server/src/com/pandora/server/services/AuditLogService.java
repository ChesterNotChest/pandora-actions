package com.pandora.server.services;

import com.pandora.server.repositories.BusinessAuditLogRepository;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;

/**
 * 系统日志的只读查询。
 *
 * <p>权限先于参数校验：非管理员即使提交非法日期也只得到 403，不能借字段错误探测
 * 记录范围。查询条件、计数与取页使用同一谓词；默认范围为当前业务日及此前六个
 * 业务日，最长 31 个业务日。
 */
@Service
public class AuditLogService {

    static final int DEFAULT_SIZE = 20;
    static final int DEFAULT_RANGE_DAYS = 7;
    static final int MAX_RANGE_DAYS = 31;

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

    @Transactional(readOnly = true)
    public PageResult<AuditLogItem> page(UserFact actor,
                                         String startText,
                                         String endText,
                                         String actorKeyword,
                                         String actionText,
                                         String targetTypeText,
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
        long total = logs.count(from, to, keyword, action, targetType);
        long offset = (long) page * size;
        List<AuditLogItem> items = offset >= total
                ? List.of()
                : logs.page(from, to, keyword, action, targetType, Math.toIntExact(offset), size);
        return PageResult.of(items, page, size, total);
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
