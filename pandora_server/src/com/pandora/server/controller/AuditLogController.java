package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.AuditStatsResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.services.AuditLogService;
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

    public AuditLogController(AuditLogService auditLogs, PermissionService permissions) {
        this.auditLogs = auditLogs;
        this.permissions = permissions;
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
