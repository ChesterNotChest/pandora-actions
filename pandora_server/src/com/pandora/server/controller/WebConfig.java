package com.pandora.server.controller;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.servlet.config.annotation.InterceptorRegistry;
import org.springframework.web.servlet.config.annotation.WebMvcConfigurer;

/**
 * Web 层装配：把身份拦截器挂到业务接口上。
 *
 * <p>拦截范围是 {@code /api/**}，<b>只放开两个登录入口</b>。用「默认拦、显式放」
 * 而不是「默认放、逐个加拦截」：新增接口时忘了加拦截的后果是接口裸奔，
 * 而忘了加放行的后果只是一次 401 —— 后者的代价小得多，也一定会被测到。
 *
 * <p>健康检查与接口文档不在 {@code /api} 下，天然不受影响。
 */
@Configuration
public class WebConfig implements WebMvcConfigurer {

    /** 需要认证的业务接口前缀。 */
    private static final String API_PATTERN = "/api/**";

    /** 无需认证的入口：登录本身。 */
    private static final String[] PUBLIC_PATHS = {
            "/api/auth/login",
            "/api/auth/admin/login"
    };

    private final AuthInterceptor authInterceptor;

    public WebConfig(AuthInterceptor authInterceptor) {
        this.authInterceptor = authInterceptor;
    }

    @Override
    public void addInterceptors(InterceptorRegistry registry) {
        registry.addInterceptor(authInterceptor)
                .addPathPatterns(API_PATTERN)
                .excludePathPatterns(PUBLIC_PATHS);
    }
}
