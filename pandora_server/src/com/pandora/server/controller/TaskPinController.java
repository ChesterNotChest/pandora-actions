package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.TaskPinRequest;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskPinService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/tasks")
public class TaskPinController {
    private final TaskPinService pins;
    private final PermissionService permissions;
    public TaskPinController(TaskPinService pins, PermissionService permissions) {
        this.pins = pins; this.permissions = permissions;
    }
    @PutMapping("/{taskId}/pin")
    public ApiResponse<Boolean> setPin(
            @RequestHeader(name = "Authorization", required = false) String token,
            @PathVariable long taskId, @Valid @RequestBody TaskPinRequest request) {
        long actorId = permissions.currentActor(token).id();
        return ApiResponse.ok(pins.setPinned(actorId, taskId, request.pinned()));
    }
}
