package com.pandora.server.tests.shared;


import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import org.springframework.http.MediaType;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import com.pandora.server.services.PermissionService;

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
 * <p>身份不经过拦截器：控制器各自从 {@code Authorization} 取凭据并交给
 * {@code PermissionService}，因此这个切片里没有需要排除的 Web 组件。
 */
@WebMvcTest(controllers = ExceptionProbeController.class)
public class GlobalExceptionHandlerTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void malformedBodyDoesNotExposeParserDetails() throws Exception {
        mockMvc.perform(post("/test/body").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"count\":\"private-input\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.body").exists())
                .andExpect(content().string(not(containsString("private-input"))));
    }

    @Test
    void missingAndMalformedQueryParametersIdentifyTheirField() throws Exception {
        for (String url : new String[]{"/test/parameter", "/test/parameter?count=private-input"}) {
            mockMvc.perform(get(url)).andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.count").exists())
                    .andExpect(content().string(not(containsString("private-input"))));
        }
    }

    @Test
    void persistenceConflictIsSafeAndDistinctFromPermissionDenial() throws Exception {
        mockMvc.perform(get("/test/conflict")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.error.code").value("STATE_CONFLICT"))
                .andExpect(content().string(not(containsString(ExceptionProbeController.INTERNAL_SECRET))));
        mockMvc.perform(get("/test/forbidden")).andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"));
    }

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
    @DisplayName("不支持的请求媒体类型：统一 400 结构且不泄露内部信息")
    void unsupportedMediaTypeReturnsStructured400() throws Exception {
        mockMvc.perform(post("/test/body").contentType(MediaType.TEXT_PLAIN)
                        .content("plain-text-probe"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.success").value(false))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.contentType").exists())
                .andExpect(content().string(not(containsString("HttpMediaTypeNotSupportedException"))))
                .andExpect(content().string(not(containsString("Exception"))))
                .andExpect(content().string(not(containsString("SELECT"))))
                .andExpect(content().string(not(containsString("plain-text-probe"))));
    }

    @Test
    @DisplayName("正常端点不受异常处理影响")
    void healthyEndpointIsUnaffected() throws Exception {
        mockMvc.perform(get("/test/ok"))
                .andExpect(status().isOk())
                .andExpect(content().string("ok"));
    }
}
