package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.schema.GoalState;
import com.pandora.server.services.*;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/goals")
public class GoalController {
    private final PermissionService permissions;
    private final GoalService goals;
    public GoalController(PermissionService permissions, GoalService goals) { this.permissions = permissions; this.goals = goals; }
    @GetMapping
    public ApiResponse<PageResult<GoalView>> page(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam(required=false) GoalState state, @RequestParam(defaultValue="0") int page,
            @RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(goals.page(permissions.currentActor(token), state, page, size));
    }
    @GetMapping("/count")
    public ApiResponse<Long> count(@RequestHeader(value="Authorization", required=false) String token) {
        return ApiResponse.ok(goals.count(permissions.currentActor(token)));
    }
    @GetMapping("/{id}")
    public ApiResponse<GoalView> get(@RequestHeader(value="Authorization", required=false) String token, @PathVariable long id) {
        return ApiResponse.ok(goals.get(permissions.currentActor(token), id));
    }
    @PostMapping
    public ApiResponse<GoalView> create(@RequestHeader(value="Authorization", required=false) String token,
                                        @Valid @RequestBody GoalWrite request) {
        return ApiResponse.ok(goals.create(permissions.currentActor(token), request.content()));
    }
    @PutMapping("/{id}")
    public ApiResponse<GoalView> edit(@RequestHeader(value="Authorization", required=false) String token,
                                     @PathVariable long id, @Valid @RequestBody GoalWrite request) {
        return ApiResponse.ok(goals.edit(permissions.currentActor(token), id, request.content()));
    }
    @PostMapping("/{id}/archive")
    public ApiResponse<GoalView> archive(@RequestHeader(value="Authorization", required=false) String token,
                                         @PathVariable long id, @RequestParam long revision) {
        return ApiResponse.ok(goals.archive(permissions.currentActor(token), id, revision));
    }
    @DeleteMapping("/{id}")
    public ApiResponse<Void> disable(@RequestHeader(value="Authorization", required=false) String token,
                                     @PathVariable long id, @RequestParam long revision) {
        goals.disable(permissions.currentActor(token), id, revision); return ApiResponse.ok(null);
    }
    @GetMapping("/home")
    public ApiResponse<GoalHomeView> home(@RequestHeader(value="Authorization", required=false) String token) {
        return ApiResponse.ok(goals.home(permissions.currentActor(token)));
    }
    @PutMapping("/home")
    public ApiResponse<GoalHomeView> configure(@RequestHeader(value="Authorization", required=false) String token,
                                              @Valid @RequestBody GoalHomeWrite request) {
        return ApiResponse.ok(goals.configure(permissions.currentActor(token), request.revision(), request.goalIds()));
    }
}
