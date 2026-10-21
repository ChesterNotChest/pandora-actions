package com.pandora.server.requests;

import tools.jackson.core.JacksonException;
import tools.jackson.core.JsonParser;
import tools.jackson.core.JsonToken;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.deser.std.StdDeserializer;

import java.math.BigDecimal;

/**
 * 局部严格的年龄 JSON 反序列化器。
 *
 * <p>只挂在三个用户请求 DTO 的 {@code age} 上，不改变全局 ObjectMapper。
 * JSON 浮点 token 不按 double 截断，而用 {@link BigDecimal#intValueExact()}：
 * {@code 1.0}、{@code 1e2} 这类精确整数值保留既有合法语义；{@code 1.5}、
 * {@code 1e-2}、{@code 1.0000000000000001} 无法精确转成整数，直接拒绝。
 * 数字字符串仍按既有 API 的整数转换语义接受；空字符串按既有可空 Integer 的
 * null 语义处理；null 仍交给可空合同。
 *
 * <p>0–150 的年龄业务范围仍由 UserService 校验，不在 JSON 层重复。
 */
public final class StrictAgeDeserializer extends StdDeserializer<Integer> {

    public StrictAgeDeserializer() {
        super(Integer.class);
    }

    @Override
    public Integer deserialize(JsonParser parser, DeserializationContext context)
            throws JacksonException {
        JsonToken token = parser.currentToken();
        if (token == JsonToken.VALUE_NULL) {
            return null;
        }
        if (token == JsonToken.VALUE_NUMBER_INT) {
            long value;
            try {
                value = parser.getLongValue();
            } catch (JacksonException tooLarge) {
                return context.reportInputMismatch(Integer.class, "年龄必须是整数");
            }
            if (value < Integer.MIN_VALUE || value > Integer.MAX_VALUE) {
                return context.reportInputMismatch(Integer.class, "年龄必须是整数");
            }
            return (int) value;
        }
        if (token == JsonToken.VALUE_NUMBER_FLOAT) {
            BigDecimal decimal;
            try {
                decimal = parser.getDecimalValue();
            } catch (JacksonException invalid) {
                return context.reportInputMismatch(Integer.class, "年龄必须是整数");
            }
            try {
                // 只接受数值上精确的整数；不使用 double，也不静默丢弃小数位。
                return decimal.intValueExact();
            } catch (ArithmeticException nonInteger) {
                return context.reportInputMismatch(Integer.class, "年龄必须是整数");
            }
        }
        if (token == JsonToken.VALUE_STRING) {
            String text = parser.getString().trim();
            if (text.isEmpty()) {
                // 保留原 Jackson 对可空 Integer 的空串 null 语义。
                return null;
            }
            try {
                return Integer.valueOf(text);
            } catch (NumberFormatException invalid) {
                return context.reportInputMismatch(Integer.class, "年龄必须是整数");
            }
        }
        return context.reportInputMismatch(Integer.class, "年龄必须是整数");
    }
}
