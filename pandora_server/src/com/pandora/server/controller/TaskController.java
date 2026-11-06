package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.TaskService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.time.format.DateTimeParseException;
import java.util.List;

/**
 * 任务接口。
 *
 * <p>本类<b>只做请求接入与响应组装</b>：不判资源权限、不判状态前提、不开事务。
 * 那三件事都在 {@link TaskService} 上 —— 控制器里出现权限分支，权限就会随接口数量
 * 各自实现一遍。
 *
 * <p>操作者身份取自共享认证边界：{@link PermissionService#currentActor(String)}
 * 经 {@code CurrentActorPort} 与 {@code UserFactsPort} 解析 {@code Authorization}
 * 凭据。控制器<b>不接受</b>任何客户端自报的用户标识；认证未接线时统一返回 401，
 * 不会把请求当成某个默认用户。
 *
 * <p>路径取 {@code /api/tasks}：资源名复数加 {@code /api} 前缀，与其他端点和静态资源
 * 分开命名空间。契约由本类派生并提交，两端客户端据此生成，不手写第二份。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md、
 * openspec/specs/backend--user/spec.md 与
 * openspec/specs/standard--backend-api-contract/spec.md。
 */
@RestController
@RequestMapping(TaskController.BASE_PATH)
public class TaskController {

    static final String BASE_PATH = "/api/tasks";

    /** 共享认证凭据头；身份由服务端解析，不接收客户端自报的用户或角色。 */
    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final TaskService taskService;
    private final PermissionService permissions;
    private final RelationReadGate relationReadGate;

    public TaskController(TaskService taskService,
                          PermissionService permissions,
                          RelationReadGate relationReadGate) {
        this.taskService = taskService;
        this.permissions = permissions;
        this.relationReadGate = relationReadGate;
    }

    @PostMapping
    public ApiResponse<TaskSubmissionResponse> create(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Valid @RequestBody TaskCreateRequest request) {
        // 创建任务必须有至少一个关联人：在 HTTP 边界拒绝，避免产生无责任人任务。
        // 放在请求体校验之后、服务层之前，错误结构与其它字段校验一致。
        if (request.assigneeUserIds() == null || request.assigneeUserIds().isEmpty()) {
            throw ApiException.validation("assigneeUserIds", "请至少选择一个关联人");
        }
        return ApiResponse.ok(taskService.create(actorId(token), request));
    }

    /**
     * 集合读取。
     *
     * @param status     该调用场景已确认的状态边界；不传表示不限状态。
     *                   待审核与已驳回不会因为排序需要被自动纳入
     * @param keyword    可选关键词；trim 后为空不搜索，匹配任务名称/详情及有效关联人姓名/账号
     * @param rangeStart 可选日期交集起点，ISO 本地日期时间；须与 rangeEnd 成对
     * @param rangeEnd   可选日期交集终点，ISO 本地日期时间；须与 rangeStart 成对
     * @param associatedOnly 可选；为 true 时只返回我是有效关联人（包括本人创建）的任务
     * @param associatedUserId 可选；只返回该用户有效关联且查看者本来可见的任务，
     *                         与 associatedOnly 互斥
     * @param mineOnly   可选；为 true 时只返回我创建或我有效关联的任务（任务列表默认口径），
     *                   仍在既有权限范围内收窄
     * @param eventType  可选事件类型；{@code PERSONAL} 只看我创建，{@code COMPANY} 只看
     *                   他人创建给我的任务。它是相对查看者的派生条件，不是存储列
     */
    @GetMapping
    public ApiResponse<PageResult<TaskSummaryResponse>> list(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam(required = false) List<TaskStatus> status,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String rangeStart,
            @RequestParam(required = false) String rangeEnd,
            @RequestParam(defaultValue = "false") boolean associatedOnly,
            @RequestParam(required = false) Long associatedUserId,
            @RequestParam(defaultValue = "false") boolean mineOnly,
            @RequestParam(required = false) TaskSource eventType,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        Instant start = parseDateTime(rangeStart, "rangeStart");
        Instant end = parseDateTime(rangeEnd, "rangeEnd");
        return ApiResponse.ok(taskService.list(
                actorId, status, keyword, start, end, associatedOnly, associatedUserId,
                mineOnly, eventType, page, size));
    }

    /**
     * 完成率。
     *
     * <p>聚合本身不带查看者收窄；入口仍要求已认证，匿名请求不返回统计结果。
     * 路径写在 {@code {taskId}} 之前不影响匹配：字面量优先于路径变量。
     */
    @GetMapping("/completion-rate")
    public ApiResponse<CompletionRateResponse> completionRate(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam(required = false) String month) {
        permissions.currentActor(token);
        return ApiResponse.ok(taskService.completionRate(parseMonth(month)));
    }

    @GetMapping("/{taskId}")
    public ApiResponse<TaskDetailResponse> detail(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskService.detail(actorId, taskId));
    }

    @DeleteMapping("/{taskId}")
    public ApiResponse<Void> disable(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        taskService.disable(actorId(token), taskId);
        return ApiResponse.ok();
    }

    @PutMapping("/{taskId}")
    public ApiResponse<TaskSubmissionResponse> edit(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.edit(actorId(token), taskId, request));
    }

    @io.swagger.v3.oas.annotations.Operation(summary = "审核任务或关闭申请",
            description = "PENDING_REVIEW 接受进入 IN_PROGRESS，驳回进入 REJECTED；TO_BE_CLOSED 接受进入 CLOSED 并记录完成时间，驳回恢复 IN_PROGRESS。")
    @PostMapping("/{taskId}/review")
    public ApiResponse<TaskDetailResponse> review(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskReviewRequest request) {
        return ApiResponse.ok(taskService.review(actorId(token), taskId, request.decision(), request.requestNotificationId()));
    }

    @PostMapping("/{taskId}/resubmit")
    public ApiResponse<TaskSubmissionResponse> resubmit(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.resubmit(actorId(token), taskId, request));
    }

    @io.swagger.v3.oas.annotations.Operation(summary = "申请关闭任务",
            description = "仅创建者可将 IN_PROGRESS 转为 TO_BE_CLOSED，不记录完成时间；由严格上级通过 review 审核。")
    @PostMapping("/{taskId}/terminate")
    public ApiResponse<TaskDetailResponse> terminate(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        return ApiResponse.ok(taskService.terminate(actorId(token), taskId));
    }

    /**
     * 从共享认证边界取当前操作者。
     *
     * <p>凭据缺失、无效或用户已离职都由 {@link PermissionService} 映射为
     * {@code UNAUTHENTICATED}；本类不做请求头数字解析。
     */
    private long actorId(String token) {
        return permissions.currentActor(token).id();
    }

    private static YearMonth parseMonth(String month) {
        if (month == null || month.isBlank()) {
            return null;
        }
        try {
            return YearMonth.parse(month);
        } catch (DateTimeParseException ex) {
            throw ApiException.validation("month", "月份格式应为 YYYY-MM");
        }
    }

    /**
     * 任务筛选的日期参数与任务 startTime/endTime 使用同一带偏移 ISO 时刻形状。
     * 空白按未提供处理；成对与先后顺序由服务层统一校验。
     */
    private static Instant parseDateTime(String value, String field) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return BusinessTime.parseApiInstant(value, field);
    }
}
