package com.pandora.server.tests.shared;

import com.pandora.server.tests.*;

import com.pandora.server.requests.ApiResponse;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * 统一响应体的结构约定。
 *
 * <p>不依赖 Spring 上下文，也不依赖数据库。
 */
class ApiResponseTest {

    @Test
    @DisplayName("成功响应：data 有值，error 为 null")
    void okCarriesDataAndNoError() {
        ApiResponse<String> res = ApiResponse.ok("payload");

        assertThat(res.success()).isTrue();
        assertThat(res.data()).isEqualTo("payload");
        assertThat(res.error()).isNull();
    }

    @Test
    @DisplayName("失败响应：data 为 null，error 有值且 fields 不为 null")
    void failCarriesErrorAndNoData() {
        ApiResponse<String> res = ApiResponse.fail("NOT_FOUND", "请求的资源不存在");

        assertThat(res.success()).isFalse();
        assertThat(res.data()).isNull();
        assertThat(res.error()).isNotNull();
        assertThat(res.error().code()).isEqualTo("NOT_FOUND");
        // fields 契约上永不为 null —— 客户端不必做空判断
        assertThat(res.error().fields()).isNotNull().isEmpty();
    }

    @Test
    @DisplayName("字段级校验失败：fields 携带具体字段名")
    void failCanCarryFieldErrors() {
        ApiResponse<Void> res = ApiResponse.fail(
                "VALIDATION_FAILED", "请求参数校验失败", Map.of("name", "不能为空"));

        assertThat(res.error().fields()).containsEntry("name", "不能为空");
    }

    @Test
    @DisplayName("成功与失败同构：字段集合一致")
    void successAndFailureAreIsomorphic() {
        ApiResponse<String> ok = ApiResponse.ok("x");
        ApiResponse<String> fail = ApiResponse.fail("E", "m");

        // 客户端可以用同一套逻辑解析两种响应
        assertThat(ok.getClass()).isEqualTo(fail.getClass());
    }
}
