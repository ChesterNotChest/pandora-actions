package com.pandora.server.controller;

import com.pandora.server.requests.HolidayCalendarDayView;
import com.pandora.server.requests.HolidayCalendarDiagnosticsView;
import com.pandora.server.requests.HolidayCalendarRangeResponse;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.HolidayCalendarModule.HolidayCalendarRangeResult;
import com.pandora.server.services.HolidayCalendarService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 供四处月历共用的公共节假日日历只读接口。
 *
 * <p>身份沿用现有 Bearer 入口：先由 {@link PermissionService#currentActor(String)}
 * 确认操作者，再校验查询参数。任何已认证员工都可读取，不额外要求角色或资源权限。
 *
 * <p>区间为左闭右开 {@code [from, to)}，按日期升序逐日返回；上限 366 天，足够
 * 覆盖一个闰年。没有可信快照、日期越出快照覆盖或快照过期时，单日结果如实返回
 * {@code UNKNOWN}，绝不按星期或相邻日期补出“工作日/周末”。本接口不触发任何
 * 公网请求，也不改变节假日来源的加载策略。
 *
 * <p>主源失败并真实切换到备选源时，响应的顶层 {@code diagnostics} 字段才出现；
 * 它只服务后端检修，前端不消费。健康状态不出现该字段。既有 {@code success}、
 * {@code data}、{@code error} 形状保持不变。
 */
@RestController
@RequestMapping(HolidayCalendarController.BASE_PATH)
@Tag(name = "节假日日历", description = "公共只读节假日与调休工作日，供月历复用")
public class HolidayCalendarController {

    public static final String BASE_PATH = "/api/holiday-calendar";
    public static final String AUTHORIZATION_HEADER = "Authorization";

    /** 查询区间最多 366 天，恰好覆盖一个闰年。 */
    public static final int MAX_RANGE_DAYS = 366;

    private static final DateTimeFormatter DATE_FORMAT = DateTimeFormatter.ISO_LOCAL_DATE;

    private final PermissionService permissions;
    private final HolidayCalendarService calendar;

    public HolidayCalendarController(PermissionService permissions,
                                     HolidayCalendarService calendar) {
        this.permissions = permissions;
        this.calendar = calendar;
    }

    /**
     * 读取指定日期区间的逐日类型。
     *
     * @param token Bearer 凭据；身份只从这里取得
     * @param from  起始日期 {@code YYYY-MM-DD}，包含
     * @param to    结束日期 {@code YYYY-MM-DD}，不包含
     */
    @GetMapping
    @Operation(operationId = "holidayCalendarRange",
            summary = "读取节假日日历范围",
            description = "左闭右开 [from,to)，最多 366 天；缺失可信覆盖的日期返回 UNKNOWN。"
                    + "仅在主源真实降级到备选源时附加后端检修 diagnostics；前端不消费。")
    public HolidayCalendarRangeResponse range(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Parameter(description = "起始日期 YYYY-MM-DD，包含", required = true)
            @RequestParam(value = "from", required = false) String from,
            @Parameter(description = "结束日期 YYYY-MM-DD，不包含", required = true)
            @RequestParam(value = "to", required = false) String to) {
        // 认证先于参数校验：未认证请求不回显参数细节。
        permissions.currentActor(token);

        LocalDate start = parseDate(from, "from");
        LocalDate end = parseDate(to, "to");
        if (!start.isBefore(end)) {
            throw ApiException.validation("to", "结束日期必须晚于开始日期");
        }
        long days = ChronoUnit.DAYS.between(start, end);
        if (days > MAX_RANGE_DAYS) {
            throw ApiException.validation("to", "查询区间不能超过 " + MAX_RANGE_DAYS + " 天");
        }

        HolidayCalendarRangeResult result = calendar.rangeWithDiagnostics(start, end);
        List<HolidayCalendarDayView> data = result.days().stream()
                .map(HolidayCalendarDayView::from)
                .toList();
        HolidayCalendarDiagnosticsView diagnostics = result.degradation()
                .map(HolidayCalendarDiagnosticsView::from)
                .orElse(null);
        return HolidayCalendarRangeResponse.ok(data, diagnostics);
    }

    private static LocalDate parseDate(String value, String field) {
        if (value == null || value.isBlank()) {
            throw ApiException.validation(field, "日期不能为空");
        }
        try {
            return LocalDate.parse(value.trim(), DATE_FORMAT);
        } catch (DateTimeParseException ex) {
            throw ApiException.validation(field, "日期格式应为 YYYY-MM-DD");
        }
    }
}
