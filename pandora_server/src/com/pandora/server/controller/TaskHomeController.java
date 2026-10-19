package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.TaskHomeView;
import com.pandora.server.requests.TaskHomeWrite;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskHomeService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.RequestParam;

/** 公司十大任务独立配置接口。 */
@RestController
@RequestMapping("/api/tasks/company-top")
public class TaskHomeController {
    private final PermissionService permissions;
    private final TaskHomeService taskHomeService;

    public TaskHomeController(PermissionService permissions, TaskHomeService taskHomeService) {
        this.permissions = permissions;
        this.taskHomeService = taskHomeService;
    }

    /** 管理视图：返回全部槽位条目及逐条显示开关。 */
    @GetMapping
    public ApiResponse<TaskHomeView> read(
            @RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(taskHomeService.read(permissions.currentActor(token)));
    }

    /** 员工主页视图：只返回显示开关开启且任务仍有效的条目。 */
    @GetMapping("/displayed")
    public ApiResponse<TaskHomeView> displayed(
            @RequestHeader(value = "Authorization", required = false) String token) {
        return ApiResponse.ok(taskHomeService.displayed(permissions.currentActor(token)));
    }

    @PutMapping
    public ApiResponse<TaskHomeView> configure(
            @RequestHeader(value = "Authorization", required = false) String token,
            @Valid @RequestBody TaskHomeWrite request) {
        return ApiResponse.ok(taskHomeService.configure(
                permissions.currentActor(token), request));
    }

    @GetMapping("/candidates")
    public ApiResponse<PageResult<TaskSummaryResponse>> candidates(
            @RequestHeader(value = "Authorization", required = false) String token,
            @RequestParam(required = false) String keyword,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return ApiResponse.ok(taskHomeService.candidates(
                permissions.currentActor(token), keyword, page, size));
    }
}
