package com.pandora.server.tests;

import com.pandora.server.controller.AuthInterceptor;
import com.pandora.server.controller.WebConfig;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.ComponentScan;
import org.springframework.context.annotation.FilterType;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 全局异常处理的对外契约。
 *
 * <p>只加载 Web 层（{@code @WebMvcTest}），因此<b>不需要数据库</b>。
 *
 * <p>注意 Spring Boot 4 的模块化调整：{@code @WebMvcTest} 已从
 * {@code org.springframework.boot.test.autoconfigure.web.servlet} 迁至
 * {@code org.springframework.boot.webmvc.test.autoconfigure}，
 * 而 {@code MockMvc} 本身仍在 {@code org.springframework.test.web.servlet}。
 *
 * <p><b>为什么要排除身份拦截器</b>：{@code @WebMvcTest} 的切片会把
 * {@code HandlerInterceptor} 与 {@code WebMvcConfigurer} 一并纳入 ——
 * 这两类在 Boot 里属于「Web 层」。而本项目的身份拦截器依赖认证服务，
 * 认证服务又依赖仓储，于是这个专门用来测「没有数据库也能跑」的切片
 * 会被一根依赖链拖垮。排除的是<b>装配</b>，不是断言：被测的异常映射
 * 与拦截器无关。
 */
@WebMvcTest(controllers = ExceptionProbeController.class,
        excludeFilters = @ComponentScan.Filter(
                type = FilterType.ASSIGNABLE_TYPE,
                classes = {AuthInterceptor.class, WebConfig.class}))
class GlobalExceptionHandlerTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    @DisplayName("未预期异常：返回统一结构，且不泄露内部信息")
    void unexpectedExceptionIsWrappedAndSanitized() throws Exception {
        mockMvc.perform(get("/test/boom"))
                .andExpect(status().isInternalServerError())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.code").value("INTERNAL_ERROR"))
                // 关键不变量：响应体不得包含异常信息或异常类名
                .andExpect(content().string(not(containsString(
                        ExceptionProbeController.INTERNAL_SECRET))))
                .andExpect(content().string(not(containsString("IllegalStateException"))));
    }

    @Test
    @DisplayName("失败响应与成功响应同构：data 为 null，error.fields 非 null")
    void failureResponseIsIsomorphicWithSuccess() throws Exception {
        mockMvc.perform(get("/test/boom"))
                .andExpect(jsonPath("$.data").isEmpty())
                // fields 契约上永不为 null —— 客户端不必做空判断
                .andExpect(jsonPath("$.error.fields").exists());
    }

    @Test
    @DisplayName("中文以 UTF-8 正确编码，不出现乱码")
    void chineseIsEncodedAsUtf8() throws Exception {
        // 若响应字符集不是 UTF-8，下面这行会因解码后字符串不匹配而失败。
        // 这是中文项目里最容易无声出错的地方之一。
        mockMvc.perform(get("/test/boom"))
                .andExpect(jsonPath("$.error.message").value("服务内部错误"));
    }

    @Test
    @DisplayName("正常端点不受异常处理影响")
    void healthyEndpointIsUnaffected() throws Exception {
        mockMvc.perform(get("/test/ok"))
                .andExpect(status().isOk())
                .andExpect(content().string("ok"));
    }
}
