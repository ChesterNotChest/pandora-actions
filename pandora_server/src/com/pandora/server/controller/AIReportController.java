package com.pandora.server.controller;

import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.InsightRetryService;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.PermissionService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

/**
 * AI 分析报告的读取与受限重试。
 *
 * <p>这里没有通用手动生成或首次生成入口：首次报告仍由日志保存成功后的系统
 * 自动流程产生。唯一的主动入口是 {@code POST /api/ai/reports/retry}，只允许
 * 本人在业务时区（默认 +08:00）今天、最近一次真实失败后重试；不接受持有者、日期或报告内容，
 * 目标由已认证身份与服务端业务日期推导。加一个「立即生成」或「任意选择目标」
 * 的按钮仍不在规格内。
 *
 * <p>读取的三种结果各自成态：有报告（{@code AVAILABLE}）、确实没有（{@code ABSENT}，
 * 是成功的读取结果，不是 404）、没有权限（{@code FORBIDDEN}）。生成失败与否
 * 由随结果返回的最近一次尝试说明 —— 旧报告不会被说成本次生成的结果。
 * {@code canRetry} 是服务端按最新状态派生的只读布尔，客户端不能提交。
 */
@RestController
@RequestMapping("/api/ai/reports")
public class AIReportController {

    private final PermissionService permissions;
    private final InsightService insightService;
    private final InsightRetryService insightRetryService;

    public AIReportController(PermissionService permissions,
                              InsightService insightService,
                              InsightRetryService insightRetryService) {
        this.permissions = permissions;
        this.insightService = insightService;
        this.insightRetryService = insightRetryService;
    }

    /**
     * 读取某人在某日的报告。
     *
     * @param token    认证模块签发的凭据
     * @param holderId 被分析用户；缺省为当前登录者本人
     * @param date     报告日期；缺省为服务端当天
     */
    @GetMapping
    public ApiResponse<AIReportDtos.ReportReadResult> read(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(required = false) Long holderId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return ApiResponse.ok(insightService.read(permissions.currentActor(token), holderId, date));
    }

    /**
     * 对当前登录者今天的最近一次真实失败发起受限重试。
     *
     * <p>没有请求体、路径参数、查询参数或请求头可供选择持有者与日期；目标
     * 只能是已认证本人与业务时区（默认 +08:00）今天。重复点击或重试进行中返回
     * {@code STATE_CONFLICT}，不会启动第二个任务。
     *
     * @param token 认证模块签发的凭据
     * @return 入队后的读取快照；成功入队时 {@code lastAttempt=IN_PROGRESS}
     */
    @PostMapping("/retry")
    public ApiResponse<AIReportDtos.ReportReadResult> retry(
            @RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(insightRetryService.retry(permissions.currentActor(token)));
    }
}
