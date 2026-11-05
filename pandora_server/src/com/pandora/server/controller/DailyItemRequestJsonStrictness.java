package com.pandora.server.controller;

import com.pandora.server.requests.DailyItemCreateRequest;
import com.pandora.server.requests.DailyItemEditRequest;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonParser;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.ValueDeserializer;
import tools.jackson.databind.deser.DeserializationProblemHandler;
import tools.jackson.databind.json.JsonMapper;

import java.util.Set;

/**
 * 每日事项写入请求体的严格形状：未知字段一律拒绝，不静默丢弃。
 *
 * <p>请求里没有 owner。若允许 {@code owner_id}、{@code ownerId} 等字段被静默忽略，
 * 客户端会误以为归属已改变；因此在两个每日事项请求 DTO 上明确报错，
 * 由统一异常处理落成 400 {@code VALIDATION_FAILED}。
 *
 * <p>这不是全局严格化：其他模块的请求 DTO 仍走 Jackson 原有宽容处理。
 */
@Configuration
public class DailyItemRequestJsonStrictness {

    private static final Set<Class<?>> STRICT_TYPES = Set.of(
            DailyItemCreateRequest.class,
            DailyItemEditRequest.class);

    @Bean
    public JsonMapperBuilderCustomizer strictDailyItemRequestJsonCustomizer() {
        return DailyItemRequestJsonStrictness::configure;
    }

    /** 测试复用同一份配置，避免测试与生产各配一套。 */
    public static void configure(JsonMapper.Builder builder) {
        builder.addHandler(new DailyItemUnknownFieldHandler());
    }

    private static final class DailyItemUnknownFieldHandler extends DeserializationProblemHandler {

        @Override
        public boolean handleUnknownProperty(
                DeserializationContext context,
                JsonParser parser,
                ValueDeserializer<?> deserializer,
                Object beanOrClass,
                String propertyName) throws JacksonException {
            if (!isStrictTarget(beanOrClass)) {
                return false;
            }
            Class<?> type = beanOrClass instanceof Class<?> target
                    ? target
                    : beanOrClass.getClass();
            context.reportInputMismatch(type, "请求体包含未知字段：%s", propertyName);
            return true;
        }

        private static boolean isStrictTarget(Object beanOrClass) {
            if (beanOrClass instanceof Class<?> target) {
                return STRICT_TYPES.contains(target);
            }
            return STRICT_TYPES.contains(beanOrClass.getClass());
        }
    }
}
