package com.pandora.server.controller;

import com.pandora.server.schema.User;
import com.pandora.server.services.AuthService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

import java.nio.charset.StandardCharsets;

/**
 * 认证拦截器 —— 只负责「你是谁」，不负责「你能不能」。后者是
 * {@code PermissionService} 的事，两者是不同的两道关。
 *
 * <p>通过后把 {@link User} 放进请求属性 {@code currentUser}，控制器用
 * {@code @RequestAttribute("currentUser") User user} 取 —— 这样每个接口都
 * 显式地声明自己需要当前用户，而不是从某个静态上下文里悄悄拿。
 *
 * <p>被拦下的请求返回与业务接口<b>同构</b>的 {@link ApiResponse}，
 * 使客户端只需要一套解析逻辑。
 */
@Component
public class AuthInterceptor implements HandlerInterceptor {

    /** 请求属性名，同时是控制器侧的 {@code @RequestAttribute} 取值。 */
    public static final String CURRENT_USER = "currentUser";

    /**
     * 未登录的响应体。
     *
     * <p>写成一个常量而不是靠 Jackson 序列化 —— 形状是固定的，没有任何需要
     * 转义的用户输入。这样这个拦截器就不依赖 JSON 库，也就不会被
     * 「Boot 4 用的是 Jackson 3（{@code tools.jackson}）而不是 Jackson 2
     * （{@code com.fasterxml.jackson}）」这类版本迁移绊住。
     */
    private static final String UNAUTHORIZED_BODY =
            "{\"success\":false,\"data\":null,"
                    + "\"error\":{\"code\":\"UNAUTHORIZED\","
                    + "\"message\":\"未登录或登录已失效\",\"fields\":{}}}";

    private final AuthService authService;

    public AuthInterceptor(AuthService authService) {
        this.authService = authService;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler)
            throws Exception {
        String header = request.getHeader("Authorization");
        String token = null;
        if (header != null && header.startsWith("Bearer ")) {
            token = header.substring("Bearer ".length()).trim();
        }
        User user = authService.resolve(token).orElse(null);
        if (user == null) {
            writeUnauthorized(response);
            return false;
        }
        request.setAttribute(CURRENT_USER, user);
        return true;
    }

    private void writeUnauthorized(HttpServletResponse response) throws Exception {
        response.setStatus(HttpStatus.UNAUTHORIZED.value());
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        response.setCharacterEncoding(StandardCharsets.UTF_8.name());
        response.getWriter().write(UNAUTHORIZED_BODY);
    }
}
