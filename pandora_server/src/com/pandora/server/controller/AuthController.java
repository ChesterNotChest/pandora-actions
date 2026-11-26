package com.pandora.server.controller;


import com.pandora.server.services.UserModule.CurrentActorPort;
import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.services.AuthService;
import com.pandora.server.controller.ClientAddress;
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
 * <p>员工端与管理端登录入口分开，是为了签发不同的通道会话并保持凭据隔离；
 * 两者共用同一套凭据、账号状态与失败频控校验，管理端不再按职位准入。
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
     * 管理端登录：凭据与账号状态通过后即签发管理端会话。
     *
     * <p>任何有效职位都取得 {@code adminAdmission=GRANTED}；未知账号、错误密码
     * 与停用账号仍返回统一 401，不泄露账号存在性或停用原因。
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
     * 校验员工端访问会话。访问凭据无效、过期、已撤销或账号已停用一律 401；
     * 过期后的延续由 {@code /api/auth/refresh} 使用长期刷新凭据完成。
     */
    @GetMapping("/api/auth/me")
    @Operation(operationId = "authMe", summary = "校验当前员工端会话")
    public ApiResponse<AuthDtos.SessionInfo> me(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ApiResponse.ok(authService.currentSession(authorization, false));
    }

    /**
     * 刷新员工端访问凭据：请求头携带长期刷新凭据，换取新的访问凭据。
     *
     * <p>刷新凭据已随退出、改密、重置、停用等撤销时一律 401；刷新不会让旧
     * 访问凭据重新可用。
     */
    @PostMapping("/api/auth/refresh")
    @Operation(operationId = "authRefresh", summary = "刷新员工端访问凭据")
    public ApiResponse<AuthDtos.LoginResult> refresh(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ApiResponse.ok(authService.refresh(authorization));
    }

    /**
     * 校验管理端会话：只校验通道与会话，不按当前职位复核。
     */
    @GetMapping("/api/admin/auth/me")
    @Operation(operationId = "adminAuthMe", summary = "校验当前管理端会话")
    public ApiResponse<AuthDtos.SessionInfo> adminMe(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        return ApiResponse.ok(authService.currentSession(authorization, true));
    }

    /**
     * 退出当前会话：服务端撤销凭据。员工端长期刷新凭据与其全部访问记录
     * 一并撤销；重复退出仍为 200，但不恢复凭据。
     */
    @PostMapping("/api/auth/logout")
    @Operation(operationId = "authLogout", summary = "退出当前会话")
    public ApiResponse<Void> logout(
            @RequestHeader(value = "Authorization", required = false) String authorization) {
        authService.logout(authorization);
        return ApiResponse.ok();
    }
}
