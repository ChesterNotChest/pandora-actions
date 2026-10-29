package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.PersonalTopTaskResponse;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskAssigneesRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 任务—用户关系接口：关联人、本人关联任务与个人十大任务名单。
 *
 * <p>本类<b>只做请求接入与响应组装</b>：不判资源权限、不判状态前提、不开事务。
 * 那三件事都在 {@link TaskUserService} 与 {@link TaskService} 上。
 *
 * <p>操作者身份取自共享认证边界 {@link PermissionService#currentActor(String)}，
 * 不接受客户端自报用户标识。集合读取的路径都带 {@code /assigned} 这一段，
 * 与任务自身的 {@code /api/tasks/{taskId}} 分开。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 与
 * openspec/specs/backend--task/spec.md。
 */
@RestController
@RequestMapping(TaskUserController.BASE_PATH)
public class TaskUserController {

    static final String BASE_PATH = "/api/tasks";

    private static final String AUTHORIZATION_HEADER = "Authorization";

    private final TaskUserService taskUserService;
    private final TaskService taskService;
    private final PermissionService permissions;
    private final RelationReadGate relationReadGate;

    public TaskUserController(TaskUserService taskUserService,
                              TaskService taskService,
                              PermissionService permissions,
                              RelationReadGate relationReadGate) {
        this.taskUserService = taskUserService;
        this.taskService = taskService;
        this.permissions = permissions;
        this.relationReadGate = relationReadGate;
    }

    /**
     * 主页「个人关联任务」自动展示的前十条。
     *
     * <p>不提供分页参数：这个场景的条数上限由规格固定为十条，多给一个 {@code size}
     * 只会让「十条」变成可由调用方放宽的上限。
     */
    @GetMapping("/assigned/home")
    public ApiResponse<List<TaskSummaryResponse>> home(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskUserService.homeTopTen(actorId));
    }

    /**
     * 首页「公司十大任务」：本人有效关联且可查看、状态为进行中、截止时间为业务时区
     * （默认 +08:00）业务日今天或未来，按截止时间升序、任务 id 升序，最多十条。
     *
     * <p>不接收 {@code userId} 或分页参数：身份只取自共享认证边界，条数上限由场景固定。
     * 状态与日期过滤在仓储查询内先于 limit 完成，不会先取十条再筛掉非进行中任务。
     */
    @GetMapping("/assigned/upcoming-home")
    public ApiResponse<List<TaskSummaryResponse>> upcomingHome(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskUserService.upcomingHome(actorId));
    }

    /** 个人十大任务的候选：本人全部有效关联且可查看的任务，分页。 */
    @GetMapping("/assigned/candidates")
    public ApiResponse<PageResult<TaskSummaryResponse>> candidates(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskUserService.candidateTasks(actorId, page, size));
    }

    /** 本人已保存的个人十大任务名单，按展示顺序。 */
    @GetMapping("/assigned/personal-top")
    public ApiResponse<List<PersonalTopTaskResponse>> personalTop(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskUserService.personalTop(actorId));
    }

    /** 整次替换本人名单。请求体是目标状态，未列出的条目被取消展示。 */
    @PutMapping("/assigned/personal-top")
    public ApiResponse<List<PersonalTopTaskResponse>> replacePersonalTop(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @Valid @RequestBody PersonalTopTasksRequest request) {
        return ApiResponse.ok(taskUserService.replacePersonalTop(
                actorId(token), request.entries()));
    }

    /**
     * 读取本任务自身的关联人。
     *
     * <p>挂在本控制器而不是 {@code TaskController}：关联人属于任务—用户关系模块，
     * 让任务控制器再持有一个关系服务，会把两模块的边界搅在一起。
     */
    @GetMapping("/{taskId}/assignees")
    public ApiResponse<List<Long>> assignees(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        long actorId = actorId(token);
        relationReadGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(taskUserService.listAssigneeIds(actorId, taskId));
    }

    /**
     * 整组替换任务的关联人。
     *
     * <p>走任务侧入口而不是直接调关系服务：关联人变化属于 {@code backend--task}
     * 的关键内容变更，需要由任务模块重新执行提交判定。返回任务详情，使调用方
     * 能看到重新判定后的真实状态，而不是只拿到关联人列表再去猜。
     */
    @PutMapping("/{taskId}/assignees")
    public ApiResponse<TaskDetailResponse> replaceAssignees(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId,
            @Valid @RequestBody TaskAssigneesRequest request) {
        return ApiResponse.ok(taskService.replaceAssignees(
                actorId(token), taskId, request.userIds()));
    }

    private long actorId(String token) {
        return permissions.currentActor(token).id();
    }
}
