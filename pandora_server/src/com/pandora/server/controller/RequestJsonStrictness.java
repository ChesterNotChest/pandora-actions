package com.pandora.server.controller;

import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/**
 * 请求体的严格形状：未知字段一律拒绝，不静默丢弃。
 *
 * <p>Jackson 3 默认忽略未知属性。忽略会让「多传了身份/职位字段」看起来像
 * 保存成功、实际没写；契约要求明确失败，因此打开
 * {@code FAIL_ON_UNKNOWN_PROPERTIES}。拒绝由 {@code GlobalExceptionHandler}
 * 统一落成 HTTP 400 与 {@code VALIDATION_FAILED}，与日期非法等读取期错误
 * 同一形状。
 *
 * <p>严格性只作用于反序列化（请求体），不影响响应输出。
 */
@Configuration
public class RequestJsonStrictness {

    @Bean
    public JsonMapperBuilderCustomizer strictRequestJsonCustomizer() {
        return RequestJsonStrictness::apply;
    }

    /** 供测试复用同一份配置，避免测试与生产各配一套。 */
    static void apply(JsonMapper.Builder builder) {
        builder.enable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES);
    }
}
