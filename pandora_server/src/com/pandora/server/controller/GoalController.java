package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.schema.GoalState;
import com.pandora.server.services.*;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/goals")
public class GoalController {
    private final AuthService auth;
    private final GoalService goals;
    public GoalController(AuthService auth, GoalService goals) { this.auth = auth; this.goals = goals; }
    @GetMapping
    public ApiResponse<PageResult<GoalView>> page(@RequestHeader(value="Authorization", required=false) String token,
            @RequestParam(required=false) GoalState state, @RequestParam(defaultValue="0") int page,
            @RequestParam(defaultValue="20") int size) {
        return ApiResponse.ok(goals.page(auth.authenticate(token, false), state, page, size));
    }
    @GetMapping("/count")
    public ApiResponse<Long> count(@RequestHeader(value="Authorization", required=false) String token) {
        return ApiResponse.ok(goals.count(auth.authenticate(token, false)));
    }
    @GetMapping("/{id}")
    public ApiResponse<GoalView> get(@RequestHeader(value="Authorization", required=false) String token, @PathVariable long id) {
        return ApiResponse.ok(goals.get(auth.authenticate(token, false), id));
    }
    @PostMapping
    public ApiResponse<GoalView> create(@RequestHeader(value="Authorization", required=false) String token,
                                        @Valid @RequestBody GoalWrite request) {
        return ApiResponse.ok(goals.create(auth.authenticate(token, false), request.content()));
    }
    @PutMapping("/{id}")
    public ApiResponse<GoalView> edit(@RequestHeader(value="Authorization", required=false) String token,
                                     @PathVariable long id, @Valid @RequestBody GoalWrite request) {
        return ApiResponse.ok(goals.edit(auth.authenticate(token, false), id, request.content()));
    }
    @PostMapping("/{id}/archive")
    public ApiResponse<GoalView> archive(@RequestHeader(value="Authorization", required=false) String token,
                                         @PathVariable long id, @RequestParam long revision) {
        return ApiResponse.ok(goals.archive(auth.authenticate(token, false), id, revision));
    }
    @DeleteMapping("/{id}")
    public ApiResponse<Void> disable(@RequestHeader(value="Authorization", required=false) String token,
                                     @PathVariable long id, @RequestParam long revision) {
        goals.disable(auth.authenticate(token, false), id, revision); return ApiResponse.ok(null);
    }
    @GetMapping("/home")
    public ApiResponse<GoalHomeView> home(@RequestHeader(value="Authorization", required=false) String token) {
        return ApiResponse.ok(goals.home(auth.authenticate(token, false)));
    }
    @PutMapping("/home")
    public ApiResponse<GoalHomeView> configure(@RequestHeader(value="Authorization", required=false) String token,
                                              @Valid @RequestBody GoalHomeWrite request) {
        return ApiResponse.ok(goals.configure(auth.authenticate(token, false), request.revision(), request.goalIds()));
    }
}
