package com.pandora.server.controller;

import com.pandora.server.services.shared.BusinessTime;
import org.springframework.boot.jackson.autoconfigure.JsonMapperBuilderCustomizer;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonGenerator;
import tools.jackson.core.JsonParser;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.SerializationContext;
import tools.jackson.databind.ValueDeserializer;
import tools.jackson.databind.ValueSerializer;
import tools.jackson.databind.module.SimpleModule;

import java.time.Instant;
import java.time.OffsetDateTime;

/**
 * API 时刻的 JSON 形状。
 *
 * <p>输入只接受带 {@code Z} 或 {@code ±HH:MM} 的 ISO-8601，且小数位最多 3 位；
 * 输出固定为 {@code yyyy-MM-dd'T'HH:mm:ss.SSSZ}。这样 {@code .123000} 不会被
 * 静默吞成毫秒，客户端也不会看到 0/6/9 位等不一致的小数位。
 */
@Configuration
public class ApiTimeJsonConfig {

    @Bean
    public JsonMapperBuilderCustomizer apiTimeJsonCustomizer() {
        SimpleModule module = new SimpleModule("pandora-api-time");
        module.addSerializer(Instant.class, new FixedMillisInstantSerializer());
        module.addDeserializer(OffsetDateTime.class, new StrictOffsetDateTimeDeserializer());
        module.addDeserializer(Instant.class, new StrictInstantDeserializer());
        return builder -> builder.addModule(module);
    }

    static final class FixedMillisInstantSerializer extends ValueSerializer<Instant> {
        @Override
        public void serialize(Instant value, JsonGenerator generator, SerializationContext context)
                throws JacksonException {
            generator.writeString(BusinessTime.formatInstant(value));
        }
    }

    static final class StrictOffsetDateTimeDeserializer extends ValueDeserializer<OffsetDateTime> {
        @Override
        public OffsetDateTime deserialize(JsonParser parser, DeserializationContext context)
                throws JacksonException {
            String text = parser.getString();
            try {
                return BusinessTime.parseApiOffsetDateTime(text);
            } catch (IllegalArgumentException ex) {
                return (OffsetDateTime) context.handleWeirdStringValue(
                        OffsetDateTime.class, text, ex.getMessage());
            }
        }
    }

    /** Instant 输入与 OffsetDateTime 同一规则：必须带偏移且最多 3 位小数。 */
    static final class StrictInstantDeserializer extends ValueDeserializer<Instant> {
        @Override
        public Instant deserialize(JsonParser parser, DeserializationContext context)
                throws JacksonException {
            String text = parser.getString();
            try {
                return BusinessTime.parseApiOffsetDateTime(text).toInstant();
            } catch (IllegalArgumentException ex) {
                return (Instant) context.handleWeirdStringValue(
                        Instant.class, text, ex.getMessage());
            }
        }
    }
}
