package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskHistoryService;
import org.springframework.web.bind.annotation.*;
import com.pandora.server.requests.TaskHistoryDtos;

@RestController
@RequestMapping("/api/admin/task-history")
public class TaskHistoryController {
    private final TaskHistoryService history;
    private final PermissionService permissions;
    public TaskHistoryController(TaskHistoryService history,PermissionService permissions) { this.history=history; this.permissions=permissions; }
    @GetMapping
    public ApiResponse<PageResult<TaskHistoryTask>> tasks(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam(required=false) String keyword,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(history.tasks(permissions.currentActor(token),keyword,page,size));
    }
    @GetMapping("/archive")
    public ApiResponse<PageResult<TaskHistoryTask>> archivedTasks(@RequestHeader(value="Authorization",required=false) String token,
            @RequestParam(required=false) String keyword,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(history.archivedTasks(permissions.currentActor(token),keyword,page,size));
    }
    @GetMapping("/{taskId}/versions")
    public ApiResponse<PageResult<TaskHistoryVersion>> versions(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable long taskId,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(history.versions(permissions.currentActor(token),taskId,page,size));
    }
    @GetMapping("/archive/{taskId}/versions")
    public ApiResponse<PageResult<TaskHistoryVersion>> archivedVersions(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable long taskId,@RequestParam(defaultValue="0") int page,@RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(history.archivedVersions(permissions.currentActor(token),taskId,page,size));
    }
    @GetMapping("/archive/{taskId}/versions/{versionId}")
    public ApiResponse<TaskHistoryDetail> archivedDetail(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable long taskId,@PathVariable long versionId) {
        return ApiResponse.ok(history.archivedDetail(permissions.currentActor(token),taskId,versionId));
    }
    @GetMapping("/{taskId}/versions/{versionId}")
    public ApiResponse<TaskHistoryDetail> detail(@RequestHeader(value="Authorization",required=false) String token,@PathVariable long taskId,@PathVariable long versionId) {
        return ApiResponse.ok(history.detail(permissions.currentActor(token),taskId,versionId));
    }
    @PostMapping("/{taskId}/restore")
    public ApiResponse<TaskHistoryDetail> restore(@RequestHeader(value="Authorization",required=false) String token,
            @PathVariable long taskId,@RequestBody TaskHistoryRestoreRequest request) {
        return ApiResponse.ok(history.restore(permissions.currentActor(token),taskId,request));
    }
}
