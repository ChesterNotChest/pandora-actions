package com.pandora.server.controller;

import com.pandora.server.requests.AIReportDtos;
import com.pandora.server.requests.ApiResponse;
import com.pandora.server.services.InsightService;
import com.pandora.server.services.PermissionService;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;

/**
 * AI 分析报告的读取。
 *
 * <p>这里<b>只有读取</b>，没有生成入口：报告的生成由系统在日志保存之后自动
 * 触发，用户无权直接增改 —— 矩阵里 {@code airp} 的 {@code edit} 对所有职位
 * 都是 {@code stp}。加一个「立即生成」按钮听着方便，但那正是规格要拦掉的
 * 东西。
 *
 * <p>三种结果各自成态：有报告（{@code AVAILABLE}）、确实没有（{@code ABSENT}，
 * 是成功的读取结果，不是 404）、没有权限（{@code FORBIDDEN}）。生成失败与否
 * 由随结果返回的最近一次尝试说明 —— 旧报告不会被说成本次生成的结果。
 */
@RestController
@RequestMapping("/api/ai/reports")
public class AIReportController {

    private final PermissionService permissions;
    private final InsightService insightService;

    public AIReportController(PermissionService permissions, InsightService insightService) {
        this.permissions = permissions;
        this.insightService = insightService;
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
}
