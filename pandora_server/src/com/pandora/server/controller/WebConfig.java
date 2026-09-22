package com.pandora.server.controller;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Web 层装配：把认证拦截器挂到业务接口上。
 *
 * <p><b>拦截范围是白名单式的</b> —— 只拦 {@code /api/**}，再从中放行少数几个
 * 不需要登录的路径。不用黑名单（列出「哪些要登录」）是因为那意味着每加一个
 * 接口都要记得去登记，漏登记的接口会默认可匿名访问。白名单的失效方向相反：
 * 漏登记的接口默认需要登录。
 *
 * <p>放行的路径及其理由：
 * <ul>
 *   <li>{@code /api/auth/login} —— 登录本身当然不能要求先登录</li>
 *   <li>{@code /actuator/**} —— 健康检查要能匿名探活，否则容器起不来</li>
 *   <li>{@code /v3/api-docs/**}、{@code /swagger-ui/**} —— 契约文档</li>
 *   <li>{@code /admins/**} —— 管理端<b>静态资源</b>。入口页与 JS 必须先能加载，
 *       登录界面才显示得出来；界面里的数据请求走 {@code /api/**}，照拦不误</li>
 *   <li>{@code /error} —— Spring 的错误转发路径</li>
 * </ul>
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {

    private final AuthInterceptor authInterceptor;

    public WebConfig(AuthInterceptor authInterceptor) {
        this.authInterceptor = authInterceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(authInterceptor)
                .addPathPatterns("/api/**")
                .excludePathPatterns(
                        "/api/auth/login",
                        "/actuator/**",
                        "/v3/api-docs/**",
                        "/swagger-ui/**",
                        "/swagger-ui.html",
                        "/admins",
                        "/admins/**",
                        "/error");
    }
}
