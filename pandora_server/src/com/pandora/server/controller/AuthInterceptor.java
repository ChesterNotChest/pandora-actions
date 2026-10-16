package com.pandora.server.controller;

import com.pandora.server.services.ApiException;
import com.pandora.server.services.AuthService;
import com.pandora.server.services.PermissionService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * 身份拦截：把凭据换成服务端的当前用户。
 *
 * <h2>授权在服务端发生</h2>
 *
 * <p>拦截器只做「你是谁」。<b>能做什么一律在各 Service 里按权限矩阵当场判定</b>，
 * 不看客户端声明、也不看前端的按钮状态 —— 客户端声称自己是管理员没有任何用，
 * 职位一律取自已认证的用户记录。
 *
 * <h2>管理端准入每次都重算</h2>
 *
 * <p>规格要求管理端的职位准入「每次认证请求时使用用户当前职位重新校验」，
 * 不能只信登录那一刻写进会话的旧职位：一个人上午是团队长、下午调成员工，
 * 手里那张上午签发的管理端令牌不该还能继续用。
 */
@Component
public class AuthInterceptor implements HandlerInterceptor {

    /** 请求属性名：由本拦截器放入，控制器用 {@code @RequestAttribute} 取。 */
    public static final String AUTHENTICATED_USER = "pandora.authenticatedUser";

    private static final String BEARER_PREFIX = "Bearer ";

    private final AuthService authService;
    private final PermissionService permissionService;

    public AuthInterceptor(AuthService authService, PermissionService permissionService) {
        this.authService = authService;
        this.permissionService = permissionService;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        AuthService.AuthenticatedUser authenticated =
                authService.requireAuthenticated(bearerToken(request));

        if (authenticated.fromAdminConsole()
                && !permissionService.mayEnterAdminConsole(authenticated.user())) {
            // 凭据有效但职位已不在准入名单里：准入拒绝，不是凭据失败。
            throw ApiException.forbidden("没有进入管理端的权限");
        }

        request.setAttribute(AUTHENTICATED_USER, authenticated);
        return true;
    }

    /** 从 Authorization 头里取令牌；没有就是未认证。 */
    private static String bearerToken(HttpServletRequest request) {
        String header = request.getHeader("Authorization");
        if (header == null || !header.startsWith(BEARER_PREFIX)) {
            return null;
        }
        return header.substring(BEARER_PREFIX.length()).trim();
    }
}
