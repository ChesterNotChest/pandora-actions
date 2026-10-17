package com.pandora.server.controller;

import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.PrincipalResolver;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;

/**
 * 身份拦截：换身份 + 塞属性。
 *
 * <p>只做两件事 —— 问 {@link PrincipalResolver}「这是谁」，把结果塞进请求属性
 * 供控制器取用。解析不到就是未认证（401）。<b>能做什么不在这里判</b>，判定在
 * 各 Service 里经 {@code AccessPolicy} 发生。
 *
 * <p>本类不关心身份从哪来：请求头、令牌还是别的，由解析实现决定。认证模块
 * 就位后换掉解析实现即可，本类不用改。
 */
@Component
public class AuthInterceptor implements HandlerInterceptor {

    /** 请求属性名：由本拦截器放入，控制器用 {@code @RequestAttribute} 取。 */
    public static final String AUTHENTICATED_USER = "pandora.authenticatedUser";

    private final PrincipalResolver principalResolver;

    public AuthInterceptor(PrincipalResolver principalResolver) {
        this.principalResolver = principalResolver;
    }

    @Override
    public boolean preHandle(HttpServletRequest request, HttpServletResponse response, Object handler) {
        User actor = principalResolver.resolve(request).orElseThrow(ApiException::unauthenticated);
        request.setAttribute(AUTHENTICATED_USER, actor);
        return true;
    }
}
