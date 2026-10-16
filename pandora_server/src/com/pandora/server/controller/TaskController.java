package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.PageResponse;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.TaskService;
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
 * <p>路径取 {@code /api/tasks}：资源名复数加 {@code /api} 前缀，与其他端点和静态资源
 * 分开命名空间。契约由本类派生并提交，两端客户端据此生成，不手写第二份。
 *
 * <p>见 openspec/specs/standard--backend-server-foundation/spec.md 与
 * openspec/specs/standard--backend-api-contract/spec.md。
 */
@RestController
@RequestMapping(TaskController.BASE_PATH)
public class TaskController {

    static final String BASE_PATH = "/api/tasks";

    /**
     * ⚠️ <b>临时的操作者来源</b>：{@code X-Actor-User-Id} 请求头。
     *
     * <p>正式的当前操作者身份属于 {@code backend--user} 的会话与凭据合同，那一模块
     * 尚未实现。此处先按请求头取操作者，使任务接口在没有身份模块时也能被调用与联调。
     *
     * <p><b>这个头可以伪造</b>：任何人写一个数字就能自称他人。因此本变更的全部提交
     * 只落在 {@code feat-task}，在替换为 {@code backend--user} 的会话身份之前
     * 不得进入 master。该缺口登记在根目录 {@code QUESTIONS.md}。
     */
    public static final String ACTOR_HEADER = "X-Actor-User-Id";

    private final TaskService taskService;

    public TaskController(TaskService taskService) {
        this.taskService = taskService;
    }

    @PostMapping
    public ApiResponse<TaskSubmissionResponse> create(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @Valid @RequestBody TaskCreateRequest request) {
        return ApiResponse.ok(taskService.create(actorId(actor), request));
    }

    /**
     * 集合读取。
     *
     * @param status 该调用场景已确认的状态边界；不传表示不限状态。
     *               待审核与已驳回不会因为排序需要被自动纳入。
     */
    @GetMapping
    public ApiResponse<PageResponse<TaskSummaryResponse>> list(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @RequestParam(required = false) List<TaskStatus> status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(taskService.list(actorId(actor), status, page, size));
    }

    /** 完成率。路径写在 {@code {taskId}} 之前不影响匹配：字面量优先于路径变量。 */
    @GetMapping("/completion-rate")
    public ApiResponse<CompletionRateResponse> completionRate(
            @RequestParam(required = false) String month) {
        return ApiResponse.ok(taskService.completionRate(parseMonth(month)));
    }

    @GetMapping("/{taskId}")
    public ApiResponse<TaskDetailResponse> detail(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @PathVariable long taskId) {
        return ApiResponse.ok(taskService.detail(actorId(actor), taskId));
    }

    @PutMapping("/{taskId}")
    public ApiResponse<TaskDetailResponse> edit(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.edit(actorId(actor), taskId, request));
    }

    @PostMapping("/{taskId}/review")
    public ApiResponse<TaskDetailResponse> review(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @PathVariable long taskId,
            @Valid @RequestBody TaskReviewRequest request) {
        return ApiResponse.ok(taskService.review(actorId(actor), taskId, request.decision()));
    }

    @PostMapping("/{taskId}/resubmit")
    public ApiResponse<TaskSubmissionResponse> resubmit(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @PathVariable long taskId,
            @Valid @RequestBody TaskEditRequest request) {
        return ApiResponse.ok(taskService.resubmit(actorId(actor), taskId, request));
    }

    @PostMapping("/{taskId}/terminate")
    public ApiResponse<TaskDetailResponse> terminate(
            @RequestHeader(name = ACTOR_HEADER, required = false) String actor,
            @PathVariable long taskId) {
        return ApiResponse.ok(taskService.terminate(actorId(actor), taskId));
    }

    /**
     * 从请求头取操作者标识。
     *
     * <p>缺失与格式不符都归入「未认证」：两者都是「没能确定你是谁」，
     * 与「你已认证但无权」区分开 —— 客户端据此决定是去登录还是提示无权限。
     */
    private static long actorId(String headerValue) {
        if (headerValue == null || headerValue.isBlank()) {
            throw ApiException.unauthenticated();
        }
        try {
            return Long.parseLong(headerValue.trim());
        } catch (NumberFormatException ex) {
            throw ApiException.unauthenticated();
        }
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
}
