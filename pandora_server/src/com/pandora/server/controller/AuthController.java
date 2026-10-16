package com.pandora.server.controller;

import com.pandora.server.requests.ApiResponse;
import com.pandora.server.requests.AuthDtos;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.ClientAddress;
import jakarta.servlet.http.HttpServletRequest;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * 登录与退出。
 *
 * <p>两个登录入口分开，是因为它们的准入规则不同：员工端只看凭据，
 * 管理端在凭据之后再查一次职位准入。<b>合用一个入口就没法在服务端区分</b>
 * 「凭据错了」和「职位不够」，而这两种结果恰好都必须如实分开返回。
 *
 * <p>两个入口都不在拦截范围内（见 {@code WebConfig}）；退出需要凭据。
 */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    /**
     * 员工端登录。
     *
     * @param request 登录请求
     * @param http    取来源标识用
     */
    @PostMapping("/login")
    public ApiResponse<AuthDtos.LoginResult> login(@RequestBody AuthDtos.LoginRequest request,
                                                   HttpServletRequest http) {
        return ApiResponse.ok(authService.login(
                request.username(), request.password(), ClientAddress.of(http)));
    }

    /**
     * 管理端登录：先验凭据，再查职位准入。
     *
     * @param request 登录请求
     * @param http    取来源标识用
     */
    @PostMapping("/admin/login")
    public ApiResponse<AuthDtos.LoginResult> adminLogin(@RequestBody AuthDtos.LoginRequest request,
                                                        HttpServletRequest http) {
        return ApiResponse.ok(authService.loginAdminConsole(
                request.username(), request.password(), ClientAddress.of(http)));
    }

    /**
     * 退出当前会话。
     *
     * <p>撤销发生在服务端：调用之后这枚凭据在服务端已经作废，客户端删不删
     * 本地的副本都不影响这一点。
     *
     * @param http 取凭据与来源
     */
    @PostMapping("/logout")
    public ApiResponse<Void> logout(HttpServletRequest http) {
        authService.logout(currentToken(http), ClientAddress.of(http));
        return ApiResponse.ok();
    }

    /** 从 Authorization 头里取令牌。 */
    static String currentToken(HttpServletRequest request) {
        String header = request.getHeader("Authorization");
        if (header == null || !header.startsWith("Bearer ")) {
            return null;
        }
        return header.substring("Bearer ".length()).trim();
    }
}
