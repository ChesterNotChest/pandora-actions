package com.pandora.server.controller;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Web 层装配：把身份拦截器挂到业务接口上。
 *
 * <p>拦截范围是 {@code /api/**}，<b>没有放行名单</b>：本分支不含登录入口，
 * 每个业务接口都要先解析出身份。用「默认拦」而不是「逐个加拦截」—— 新增
 * 接口时忘了加拦截的后果是接口裸奔，忘了加放行的后果只是一次 401。
 *
 * <p>健康检查与接口文档不在 {@code /api} 下，天然不受影响。
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {

    /** 需要身份的业务接口前缀。 */
    private static final String API_PATTERN = "/api/**";

    private final AuthInterceptor authInterceptor;

    public WebConfig(AuthInterceptor authInterceptor) {
        this.authInterceptor = authInterceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(authInterceptor).addPathPatterns(API_PATTERN);
    }
}
