package com.pandora.server.requests;

import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonParser;
import tools.jackson.core.JsonToken;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.ValueDeserializer;

import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import com.pandora.server.controller.GlobalExceptionHandler;

/**
 * 生日的 JSON 形状：缺省或 {@code null} 表示「保持原值」，其余只接受 ISO-8601 日期。
 *
 * <p>空串/纯空白被<b>拒绝</b>，而不是读成 {@code null}：生日不支持用空串清空，
 * 静默当成 {@code null} 会让调用方以为清空成功，实际保留旧值。拒绝走
 * {@code GlobalExceptionHandler} 的既有映射，落成 HTTP 400 与
 * {@code VALIDATION_FAILED}。
 */
public final class StrictBirthdayDeserializer extends ValueDeserializer<LocalDate> {

    @Override
    public LocalDate deserialize(JsonParser parser, DeserializationContext context)
            throws JacksonException {
        if (parser.currentToken() == JsonToken.VALUE_NULL) {
            return null;
        }
        String text = parser.getString();
        if (text == null || text.isBlank()) {
            return (LocalDate) context.handleWeirdStringValue(
                    LocalDate.class,
                    String.valueOf(text),
                    "生日不能是空字符串：不支持清空，省略该字段或传 null 表示保持原值");
        }
        try {
            return LocalDate.parse(text.trim());
        } catch (DateTimeParseException ex) {
            return (LocalDate) context.handleWeirdStringValue(
                    LocalDate.class, text, "生日格式应为 yyyy-MM-dd");
        }
    }
}
