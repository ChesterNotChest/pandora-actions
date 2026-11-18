package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.TaskPinRequest;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationReadGate;
import com.pandora.server.services.TaskPinService;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/tasks")
public class TaskPinController {
    private final TaskPinService pins;
    private final PermissionService permissions;
    private final RelationReadGate readGate;
    public TaskPinController(TaskPinService pins, PermissionService permissions, RelationReadGate readGate) {
        this.pins = pins; this.permissions = permissions; this.readGate = readGate;
    }
    @PutMapping("/{taskId}/pin")
    public ApiResponse<Boolean> setPin(
            @RequestHeader(name = "Authorization", required = false) String token,
            @PathVariable long taskId, @Valid @RequestBody TaskPinRequest request) {
        long actorId = permissions.currentActor(token).id();
        readGate.reconcileBeforeRead(actorId);
        return ApiResponse.ok(pins.setPinned(actorId, taskId, request.pinned()));
    }
}
