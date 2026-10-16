package com.pandora.server.controller;

import com.pandora.server.requests.*;
import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.*;

@RestController
public class AuthController {
    private final AuthService auth;
    public AuthController(AuthService auth) { this.auth = auth; }

    @PostMapping("/api/auth/login")
    public ApiResponse<LoginResult> login(@Valid @RequestBody LoginRequest request, HttpServletRequest http) {
        return ApiResponse.ok(auth.login(request.userId(), request.password(), http.getRemoteAddr(), false));
    }
    @PostMapping("/api/admin/auth/login")
    public ApiResponse<LoginResult> adminLogin(@Valid @RequestBody LoginRequest request, HttpServletRequest http) {
        return ApiResponse.ok(auth.login(request.userId(), request.password(), http.getRemoteAddr(), true));
    }
    @GetMapping("/api/auth/me")
    public ApiResponse<CurrentUser> me(@RequestHeader(value = "Authorization", required = false) String authorization) {
        return current(auth.authenticate(authorization, false));
    }
    @GetMapping("/api/admin/auth/me")
    public ApiResponse<CurrentUser> adminMe(@RequestHeader(value = "Authorization", required = false) String authorization) {
        return current(auth.authenticate(authorization, true));
    }
    @PostMapping("/api/auth/logout")
    public ApiResponse<Void> logout(@RequestHeader(value = "Authorization", required = false) String authorization) {
        auth.logout(authorization); return ApiResponse.ok(null);
    }
    private ApiResponse<CurrentUser> current(User user) {
        return ApiResponse.ok(new CurrentUser(user.getId(), user.getName(), user.getRole()));
    }
}
