package com.pandora.server.services.HolidayCalendarModule;


import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.time.LocalDate;
import java.time.format.DateTimeParseException;
import java.util.HexFormat;
import java.util.Iterator;
import java.util.Set;
import java.util.regex.Pattern;

/** 两个第三方年度 JSON 适配器共享的严格字段读取与摘要工具。 */
final class HolidaySourceSupport {

    private static final JsonMapper MAPPER = JsonMapper.builder().build();
    private static final Pattern ISO_DATE = Pattern.compile("\\d{4}-\\d{2}-\\d{2}");

    private HolidaySourceSupport() {
    }

    static JsonNode parseObject(byte[] body, String label) {
        if (body == null || body.length == 0) {
            throw new HolidayCalendarDataException(label + " 响应为空");
        }
        try {
            JsonNode root = MAPPER.readTree(body);
            if (root == null || !root.isObject()) {
                throw new HolidayCalendarDataException(label + " 不是 JSON object");
            }
            return root;
        } catch (HolidayCalendarDataException ex) {
            throw ex;
        } catch (RuntimeException ex) {
            throw new HolidayCalendarDataException(label + " JSON 无法解析", ex);
        }
    }

    static void rejectUnknownFields(JsonNode node, Set<String> allowed, String path) {
        Iterator<String> names = node.propertyNames().iterator();
        while (names.hasNext()) {
            String name = names.next();
            if (!allowed.contains(name)) {
                throw new HolidayCalendarDataException(path + " 含未知字段: " + name);
            }
        }
    }

    static String requiredText(JsonNode node, String field, String path) {
        JsonNode value = node.get(field);
        if (value == null || !value.isString() || value.asText().isBlank()) {
            throw new HolidayCalendarDataException(path + "." + field + " 必须是非空字符串");
        }
        return value.asText().strip();
    }

    static long requiredLong(JsonNode node, String field, String path) {
        JsonNode value = node.get(field);
        if (value == null || !value.isIntegralNumber()) {
            throw new HolidayCalendarDataException(path + "." + field + " 必须是整数");
        }
        return value.asLong();
    }

    static boolean requiredBoolean(JsonNode node, String field, String path) {
        JsonNode value = node.get(field);
        if (value == null || !value.isBoolean()) {
            throw new HolidayCalendarDataException(path + "." + field + " 必须是 boolean");
        }
        return value.booleanValue();
    }

    static LocalDate requiredDate(JsonNode node, String field, String path) {
        String raw = requiredText(node, field, path);
        if (!ISO_DATE.matcher(raw).matches()) {
            throw new HolidayCalendarDataException(path + "." + field + " 必须为 YYYY-MM-DD: " + raw);
        }
        try {
            return LocalDate.parse(raw);
        } catch (DateTimeParseException ex) {
            throw new HolidayCalendarDataException(path + "." + field + " 不是合法日期: " + raw, ex);
        }
    }

    static String sha256(byte[] bytes) {
        try {
            return HexFormat.of().formatHex(
                    MessageDigest.getInstance("SHA-256").digest(bytes));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("JDK 缺少 SHA-256", ex);
        }
    }

    static String sha256(String text) {
        return sha256(text.getBytes(StandardCharsets.UTF_8));
    }
}
