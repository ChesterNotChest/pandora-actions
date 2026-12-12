package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskService;
import io.swagger.v3.oas.annotations.Parameter;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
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
 * 任务接口。只做请求接入与响应组装；权限、状态机与事务都在服务层。
 *
 * <p>任务没有独立 DELETE：逻辑删除等同经验收进入已完成，已完成是生命周期终点。
 * 列表的创建人/负责人筛选只收窄可见集合，不授予任何权限。
 */
@RestController
@RequestMapping(TaskController.BASE_PATH)
public class TaskController {

    static final String BASE_PATH = "/api/tasks";

    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final TaskService taskService;
    private final PermissionService permissions;

    public TaskController(TaskService taskService, PermissionService permissions) {
        this.taskService = taskService;
        this.permissions = permissions;
    }

    @PostMapping
    public ApiResponse<TaskSubmissionResponse> create(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Valid @RequestBody TaskCreateRequest request) {
        return ApiResponse.ok(taskService.create(actorId(token), request));
    }

    @io.swagger.v3.oas.annotations.responses.ApiResponses({
            @io.swagger.v3.oas.annotations.responses.ApiResponse(responseCode = "200", description = "OK",
                    headers = @io.swagger.v3.oas.annotations.headers.Header(name = "ETag", description = "当前任务分页表示的强 ETag", schema = @io.swagger.v3.oas.annotations.media.Schema(type = "string"))),
            @io.swagger.v3.oas.annotations.responses.ApiResponse(responseCode = "304", description = "Not Modified，If-None-Match 匹配且无正文",
                    content = @io.swagger.v3.oas.annotations.media.Content,
                    headers = @io.swagger.v3.oas.annotations.headers.Header(name = "ETag", description = "当前任务分页表示的强 ETag", schema = @io.swagger.v3.oas.annotations.media.Schema(type = "string")))
    })
    @GetMapping
    public ApiResponse<PageResult<TaskSummaryResponse>> list(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestHeader(value = "If-None-Match", required = false) String ifNoneMatch,
            @RequestParam(required = false) List<TaskStatus> status,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String rangeStart,
            @RequestParam(required = false) String rangeEnd,
            @RequestParam(defaultValue = "false") boolean associatedOnly,
            @RequestParam(required = false) Long associatedUserId,
            @RequestParam(defaultValue = "false") boolean mineOnly,
            @RequestParam(defaultValue = "false") boolean personalOrder,
            @RequestParam(required = false) Long creatorId,
            @RequestParam(required = false) Long responsibleUserId,
            @Parameter(hidden = true) @RequestParam(required = false) String eventType,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        if (eventType != null) {
            throw ApiException.validation("eventType", "eventType 不属于任务列表筛选契约");
        }
        long actorId = actorId(token);
        Instant start = parseDateTime(rangeStart, "rangeStart");
        Instant end = parseDateTime(rangeEnd, "rangeEnd");
        return ApiResponse.ok(taskService.list(actorId, status, keyword, start, end,
                associatedOnly, associatedUserId, mineOnly, personalOrder,
                creatorId, responsibleUserId, page, size));
    }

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
        return ApiResponse.ok(taskService.detail(actorId(token), taskId));
    }

    @PutMapping("/{taskId}")
    public ApiResponse<TaskSubmissionResponse> edit(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.edit(actorId(token), taskId, request));
    }

    @io.swagger.v3.oas.annotations.Operation(summary = "审核任务或关闭申请",
            description = "PENDING_REVIEW 接受进入 IN_PROGRESS，驳回进入 REJECTED；TO_BE_CLOSED 接受进入 CLOSED 并记录完成时间，驳回恢复 IN_PROGRESS。仅当前唯一审核人可执行。")
    @PostMapping("/{taskId}/review")
    public ApiResponse<TaskDetailResponse> review(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskReviewRequest request) {
        return ApiResponse.ok(taskService.review(actorId(token), taskId,
                request.decision(), request.requestNotificationId()));
    }

    @PostMapping("/{taskId}/resubmit")
    public ApiResponse<TaskSubmissionResponse> resubmit(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.resubmit(actorId(token), taskId, request));
    }

    @io.swagger.v3.oas.annotations.Operation(summary = "申请验收任务",
            description = "仅当前负责人可将 IN_PROGRESS 转为 TO_BE_CLOSED；实际操作者就是当前审核人时直接完成。")
    @PostMapping("/{taskId}/terminate")
    public ApiResponse<TaskDetailResponse> terminate(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        return ApiResponse.ok(taskService.terminate(actorId(token), taskId));
    }

    public record HandoverSubmission(@jakarta.validation.constraints.NotNull Long targetResponsibleUserId,
                                     @jakarta.validation.constraints.NotBlank String idempotencyKey) {}
    public record HandoverReview(@jakarta.validation.constraints.NotNull TaskReviewRequest.ReviewDecision decision,
                                 Long requestNotificationId) {}
    @PostMapping("/{taskId}/handover-requests")
    public ApiResponse<TaskDetailResponse> requestHandover(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId, @Valid @RequestBody HandoverSubmission request) {
        return ApiResponse.ok(taskService.requestHandover(actorId(token), taskId, request.targetResponsibleUserId(), request.idempotencyKey()));
    }
    @PostMapping("/{taskId}/handover-requests/{requestId}/review")
    public ApiResponse<TaskDetailResponse> reviewHandover(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId, @PathVariable long requestId, @Valid @RequestBody HandoverReview request) {
        return ApiResponse.ok(taskService.reviewHandover(actorId(token), taskId, requestId,
                request.decision() == TaskReviewRequest.ReviewDecision.ACCEPT, request.requestNotificationId()));
    }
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

    private static Instant parseDateTime(String value, String field) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return BusinessTime.parseApiInstant(value, field);
    }
}
