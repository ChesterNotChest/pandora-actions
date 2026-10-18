package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.ClientAddress;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

/**
 * 登录、当前会话校验与退出。
 *
 * <p>员工端与管理端登录入口分开，是因为准入规则不同：员工端只看凭据，
 * 管理端在凭据通过后再查当前职位。合用一个入口就无法在服务端区分
 * 「凭据错了」与「职位不够」，而这两种结果必须如实分开返回。
 *
 * <p>登录与退出不在任何过滤链中；身份由本模块签发，其余接口经共享
 * {@code CurrentActorPort} 取可信身份。
 */
@RestController
@Tag(name = "认证")
public class AuthController {

    private final AuthService authService;
    private final ClientAddress clientAddress;

    public AuthController(AuthService authService, ClientAddress clientAddress) {
        this.authService = authService;
        this.clientAddress = clientAddress;
    }

    /**
     * 员工端登录。账号不存在、口令错误、账号停用返回同一个 401。
     */
    @PostMapping("/api/auth/login")
    @Operation(operationId = "authLogin", summary = "员工端登录")
    public ApiResponse<AuthDtos.LoginResult> login(
            @RequestBody AuthDtos.LoginRequest request,
            HttpServletRequest http) {
        return ApiResponse.ok(authService.login(
                request.username(), request.password(), clientAddress.of(http)));
    }

    /**
     * 管理端登录：凭据通过后校验当前职位准入。
     *
     * <p>员工以正确凭据调用返回带 {@code adminAdmission=DENIED} 标记的 403，
     * 不是 401，也不是管理端成功结果。
     */
    @PostMapping("/api/admin/auth/login")
    @Operation(operationId = "adminAuthLogin", summary = "管理端登录")
    public ApiResponse<AuthDtos.LoginResult> adminLogin(
            @RequestBody AuthDtos.LoginRequest request,
            HttpServletRequest http) {
        return ApiResponse.ok(authService.loginAdminConsole(
                request.username(), request.password(), clientAddress.of(http)));
    }

    /**
     * 校验员工端会话。凭据无效、过期、已撤销或账号已停用一律 401。
     */
    @GetMapping("/api/auth/me")
    @Operation(operationId = "authMe", summary = "校验当前员工端会话")
    public ApiResponse<AuthDtos.SessionInfo> me(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ApiResponse.ok(authService.currentSession(authorization, false));
    }

    /**
     * 校验管理端会话。每次请求都按用户<b>当前</b>职位重新核验准入。
     */
    @GetMapping("/api/admin/auth/me")
    @Operation(operationId = "adminAuthMe", summary = "校验当前管理端会话")
    public ApiResponse<AuthDtos.SessionInfo> adminMe(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ApiResponse.ok(authService.currentSession(authorization, true));
    }

    /**
     * 退出当前会话：服务端撤销凭据。重复退出仍为 200，但不恢复凭据。
     */
    @PostMapping("/api/auth/logout")
    @Operation(operationId = "authLogout", summary = "退出当前会话")
    public ApiResponse<Void> logout(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        authService.logout(authorization);
        return ApiResponse.ok();
    }
}
