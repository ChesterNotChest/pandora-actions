package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.AuditStatsResponse;
import com.pandora.server.requests.AuthMetricsResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.UserModule.AuthMetrics;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.PermissionService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.media.Schema;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.List;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/**
 * 系统日志只读接口。
 *
 * <p>仅管理员按 {@code mng:view:audt} 读取；本控制器没有新增、修改、删除、恢复、
 * 清空或导出动作。返回字段是服务端安全白名单，不含正文、密码、token、身份证号、
 * 电话号码或原始载荷。
 */
@RestController
@RequestMapping("/api/audit-logs")
@Tag(name = "系统日志", description = "已提交业务写操作的技术审计，只读、仅管理员")
public class AuditLogController {

    private final AuditLogService auditLogs;
    private final PermissionService permissions;
    private final AuthMetrics authMetrics;

    public AuditLogController(AuditLogService auditLogs, PermissionService permissions,
                              AuthMetrics authMetrics) {
        this.auditLogs = auditLogs;
        this.permissions = permissions;
        this.authMetrics = authMetrics;
    }

    /**
     * 读取系统日志。
     *
     * @param start        业务日期起点；与 end 成对，缺省为最近七个业务日
     * @param end          业务日期终点；与 start 成对
     * @param actorKeyword 操作者姓名快照的字面不区分大小写子串
     * @param action       固定动作码
     * @param targetType   目标类型
     * @param success      结果筛选；缺省返回全部
     * @param page         页码，从 0 起
     * @param size         每页条数，1–100
     */
    @GetMapping
    @Operation(summary = "读取系统日志", operationId = "auditLogList")
    public ApiResponse<PageResult<AuditLogItem>> list(
            @RequestHeader(value = "Authorization", required = false) String token,
            @Parameter(description = "业务日期起点 YYYY-MM-DD；与 end 成对")
            @RequestParam(required = false) String start,
            @Parameter(description = "业务日期终点 YYYY-MM-DD；与 start 成对")
            @RequestParam(required = false) String end,
            @Parameter(description = "操作者姓名快照关键词")
            @RequestParam(required = false) String actorKeyword,
            @Parameter(description = "固定动作码")
            @RequestParam(required = false) String action,
            @Parameter(description = "目标类型")
            @RequestParam(required = false) String targetType,
            @Parameter(description = "结果筛选；true 只看成功，false 只看失败，缺省全部")
            @RequestParam(required = false) Boolean success,
            @Parameter(description = "页码从 0 起，默认 0",
                    schema = @Schema(type = "integer", format = "int32", minimum = "0", defaultValue = "0"))
            @RequestParam(defaultValue = "0") int page,
            @Parameter(description = "每页条数，默认 20，范围 1–100",
                    schema = @Schema(type = "integer", format = "int32", minimum = "1",
                            maximum = "100", defaultValue = "20"))
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(auditLogs.page(permissions.currentActor(token),
                start, end, actorKeyword, action, targetType, success, page, size));
    }

    /**
     * 按时间与来源读取认证/防护计数。
     *
     * <p>先做审计查看授权，再解析时间参数，避免无权限者通过字段错误探测。
     * {@code from}/{@code to} 在 OpenAPI 中仍是必填（{@link Parameter#required()}），
     * 绑定层故意设为可选，使缺失参数也先经过权限判定；随后仍由解析器报字段错误。
     * 时间窗口为 {@code [from,to)}；日志中的 {@code sourceKey} 可直接用于筛选，
     * {@code sourceDisplay} 仅供人读，可能截断或转义，不可当作完整来源。
     */
    @GetMapping("/auth-metrics")
    @Operation(summary = "按时间与来源读取认证防护计数", operationId = "auditLogAuthMetrics")
    public ApiResponse<AuthMetricsResponse> authMetrics(
            @RequestHeader(value = "Authorization", required = false) String token,
            @Parameter(description = "起始时刻，带 Z/偏移的 ISO-8601；包含", required = true)
            @RequestParam(required = false) String from,
            @Parameter(description = "结束时刻，带 Z/偏移的 ISO-8601；不包含", required = true)
            @RequestParam(required = false) String to,
            @Parameter(description = "原始来源精确过滤；与 sourceKey 互斥，缺省汇总全部")
            @RequestParam(required = false) String source,
            @Parameter(description = "日志中的稳定来源键 h:<sha256>；与 source 互斥")
            @RequestParam(required = false) String sourceKey) {
        var actor = permissions.currentActor(token);
        permissions.require(actor, PermissionOperation.view, PermissionResource.audt,
                new ResourceFacts(null, List.of()));
        Instant fromInstant = BusinessTime.parseApiInstant(from, "from");
        Instant toInstant = BusinessTime.parseApiInstant(to, "to");
        return ApiResponse.ok(authMetrics.query(fromInstant, toInstant, source, sourceKey));
    }

    /**
     * 最近 52 周操作结果统计。
     *
     * <p>只按管理员权限与固定业务窗口返回聚合计数；不接受列表筛选、页码或页大小。
     */
    @GetMapping("/stats")
    @Operation(summary = "最近52周操作结果统计", operationId = "auditLogStats")
    public ApiResponse<AuditStatsResponse> stats(
            @RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(auditLogs.stats(permissions.currentActor(token)));
    }
}
