package com.pandora.server.tests;

import com.pandora.server.services.AuthService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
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
 */
@WebMvcTest(controllers = ExceptionProbeController.class)
class GlobalExceptionHandlerTest {

    /**
     * 认证拦截器与 {@code WebConfig} 都是 {@code @Component}/{@code @Configuration}，
     * 属 {@code @WebMvcTest} 的纳入范围，会随切片一起实例化；而它们依赖的
     * {@link AuthService} 是 {@code @Service}，<b>不在</b>切片内 —— 缺了它，
     * 上下文起不来，本测试的五个用例会一起报 ApplicationContext 加载失败。
     *
     * <p>补一个替身即可。本测试只关心异常处理的对外形状，与认证无关：
     * 拦截器只挂 {@code /api/**}，探针路径 {@code /test/**} 不在其中，
     * 因此这个替身不会被真正调用。
     */
    @MockitoBean
    private AuthService authService;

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
    @DisplayName("入参取值非法：返回 400，而不是兜底的 500")
    void illegalArgumentIsBadRequest() throws Exception {
        mockMvc.perform(get("/test/bad-input"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.code").value("BAD_REQUEST"))
                // 消息回显的是「哪个取值不在集合内」，客户端据此能指出送错的字段值
                .andExpect(jsonPath("$.error.message").value("职称网格中没有该名称: 中级工程师"))
                .andExpect(jsonPath("$.error.fields").exists());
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
