package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.Instant;
import java.util.List;

/**
 * 管理员任务归档只读接口。
 *
 * <p>归档任务仍由任务所属部门被逻辑删除派生，不新增删除/归档字段或写动作。这里只
 * 暴露 {@link TaskService#archived} 与 {@link TaskService#archivedDetail} 的读取入口：
 * 控制器从共享认证边界取操作者，服务层在读取任何仓储前核验当前真实 active ADMIN，
 * 因此 FOUNDER、普通员工和自报身份头都不能调用。
 */
@RestController
@RequestMapping(AdminTaskArchiveController.BASE_PATH)
public class AdminTaskArchiveController {

    static final String BASE_PATH = "/api/admin/tasks/archive";

    public static final String AUTHORIZATION_HEADER = "Authorization";

    private final TaskService tasks;
    private final PermissionService permissions;

    public AdminTaskArchiveController(TaskService tasks, PermissionService permissions) {
        this.tasks = tasks;
        this.permissions = permissions;
    }

    @GetMapping
    public ApiResponse<PageResult<TaskSummaryResponse>> list(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @RequestParam(required = false) List<TaskStatus> status,
            @RequestParam(required = false) String keyword,
            @RequestParam(required = false) String rangeStart,
            @RequestParam(required = false) String rangeEnd,
            @RequestParam(required = false) Integer departmentId,
            @RequestParam(required = false) Long creatorId,
            @RequestParam(required = false) Long responsibleUserId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        long actorId = permissions.currentActor(token).id();
        Instant start = parseDateTime(rangeStart, "rangeStart");
        Instant end = parseDateTime(rangeEnd, "rangeEnd");
        return ApiResponse.ok(tasks.archived(actorId, status, keyword, start, end,
                departmentId, creatorId, responsibleUserId, page, size));
    }

    @GetMapping("/{taskId}")
    public ApiResponse<TaskDetailResponse> detail(
            @RequestHeader(name = AUTHORIZATION_HEADER, required = false) String token,
            @PathVariable long taskId) {
        return ApiResponse.ok(tasks.archivedDetail(permissions.currentActor(token).id(), taskId));
    }

    private static Instant parseDateTime(String value, String field) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return BusinessTime.parseApiInstant(value, field);
    }
}
