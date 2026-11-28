package com.pandora.server.services.AIReportModule;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.ErrorCode;

import com.pandora.server.services.*;


import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.services.TaskModule.TaskOperations;
import org.springframework.stereotype.Component;
import tools.jackson.core.JacksonException;
import tools.jackson.core.StreamReadFeature;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Base64;
import java.util.Collections;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 报告输入的日志上下文组装器。
 *
 * <p>只读取已保存的原文：有效 v2 尾注拆出正文与引用任务标识，引用任务再经
 * {@link TaskOperations#detail(long, long)} 按报告持有者的当前权限读取。普通原文、
 * v1 与任何损坏的尾注都整体保留为 {@code raw}，不修改存储、也不查询任务。
 *
 * <p>v2 合同以现有前端 {@code JournalContentCodec} 为唯一规范：末尾
 * {@code <!-- pandora-journal:v2 body=N refs=BASE64URL hash=SHA256 -->}；
 * 非空正文与尾注之间恰好两个 LF，空正文从 marker 开始；N 为 UTF-16 长度，
 * hash 为仅正文 UTF-8 SHA-256 的小写十六进制；refs 为无填充 base64url JSON 数组。
 * 快照字段不采信，引用任务只输出名称、状态、ISO UTC 起止时间。
 *
 * <p>统计只用于安全日志：{@code served} 即返回任务数，{@code unavailable} 是
 * 403/404，{@code invalidOrDuplicate} 是非法或重复标识，{@code truncated} 是
 * 超过前 20 个唯一合法标识的部分。它们不进入模型消息。
 */
@Component
public class ReportJournalContext {

    private static final String MARKER = "<!-- pandora-journal:v2";

    private static final int MAX_REFERENCES = 20;

    private static final Pattern FOOTER = Pattern.compile(
            "^body=(\\d+) refs=([A-Za-z0-9_-]*) hash=([0-9a-f]{64})$");

    /** 正整数字符串使用规范十进制，避免 "+1"、"01" 等非前端写法。 */
    private static final Pattern POSITIVE_DECIMAL = Pattern.compile("^[1-9][0-9]*$");

    private static final JsonMapper JSON = JsonMapper.builder()
            .enable(StreamReadFeature.STRICT_DUPLICATE_DETECTION)
            .enable(DeserializationFeature.FAIL_ON_TRAILING_TOKENS)
            .build();

    private final TaskOperations tasks;

    public ReportJournalContext(TaskOperations tasks) {
        this.tasks = tasks;
    }

    public Context build(long holderId, String raw) {
        Decoded decoded = decode(raw);
        if (decoded == null) {
            return new Context(raw == null ? "" : raw, List.of(), "raw", 0, 0, 0);
        }

        List<Long> selectable = new ArrayList<>(MAX_REFERENCES);
        Set<Long> seen = new HashSet<>();
        int invalidOrDuplicate = 0;
        int truncated = 0;
        for (Long taskId : decoded.taskIds()) {
            if (taskId == null) {
                invalidOrDuplicate++;
                continue;
            }
            if (!seen.add(taskId)) {
                invalidOrDuplicate++;
                continue;
            }
            if (selectable.size() >= MAX_REFERENCES) {
                truncated++;
                continue;
            }
            selectable.add(taskId);
        }

        List<Map<String, Object>> referencedTasks = new ArrayList<>(selectable.size());
        int unavailable = 0;
        for (long taskId : selectable) {
            try {
                referencedTasks.add(snapshot(tasks.detail(holderId, taskId)));
            } catch (ApiException ex) {
                if (ex.getCode() == ErrorCode.FORBIDDEN || ex.getCode() == ErrorCode.NOT_FOUND) {
                    unavailable++;
                } else {
                    throw ex;
                }
            } catch (BusinessException ex) {
                if ("FORBIDDEN".equals(ex.code()) || "NOT_FOUND".equals(ex.code())) {
                    unavailable++;
                } else {
                    throw ex;
                }
            }
        }

        return new Context(
                decoded.body(),
                List.copyOf(referencedTasks),
                "v2",
                unavailable,
                invalidOrDuplicate,
                truncated);
    }

    /**
     * 严格解码 v2 尾注；任何长度/hash/base64/JSON/形状问题都返回 null，由调用方保留整条原文。
     */
    private static Decoded decode(String raw) {
        if (raw == null) {
            return null;
        }
        int markerIndex = raw.lastIndexOf(MARKER);
        if (markerIndex < 0 || !raw.endsWith(" -->")) {
            return null;
        }

        final int bodyEnd;
        if (markerIndex == 0) {
            bodyEnd = 0;
        } else if (markerIndex >= 2
                && raw.charAt(markerIndex - 2) == '\n'
                && raw.charAt(markerIndex - 1) == '\n') {
            bodyEnd = markerIndex - 2;
            // 空正文必须从 marker 开始；前置两个 LF 是前端编码器不会产生的多余分隔。
            if (bodyEnd == 0) {
                return null;
            }
        } else {
            return null;
        }

        int metadataStart = markerIndex + MARKER.length();
        if (metadataStart >= raw.length() || raw.charAt(metadataStart) != ' ') {
            return null;
        }
        String metadataAndSuffix = raw.substring(metadataStart + 1);
        if (!metadataAndSuffix.endsWith(" -->")) {
            return null;
        }
        String metadata = metadataAndSuffix.substring(
                0, metadataAndSuffix.length() - " -->".length());
        Matcher matcher = FOOTER.matcher(metadata);
        if (!matcher.matches()) {
            return null;
        }

        final int declaredLength;
        try {
            declaredLength = Integer.parseInt(matcher.group(1));
        } catch (NumberFormatException ex) {
            return null;
        }
        if (declaredLength != bodyEnd) {
            return null;
        }
        String body = raw.substring(0, bodyEnd);
        if (body.length() != declaredLength) {
            return null;
        }
        if (!sha256(body).equals(matcher.group(3))) {
            return null;
        }

        List<Long> taskIds = decodeReferences(matcher.group(2));
        if (taskIds == null) {
            return null;
        }
        return new Decoded(body, taskIds);
    }

    /**
     * 解码 refs；返回 null 表示整个尾注损坏，返回列表中的 null 表示单个非法任务标识。
     */
    private static List<Long> decodeReferences(String encoded) {
        if (encoded.isEmpty()) {
            return List.of();
        }
        final byte[] json;
        try {
            json = Base64.getUrlDecoder().decode(encoded);
        } catch (IllegalArgumentException ex) {
            return null;
        }

        final JsonNode root;
        try {
            root = JSON.readTree(json);
        } catch (JacksonException | IllegalArgumentException ex) {
            return null;
        }
        if (root == null || !root.isArray()) {
            return null;
        }

        List<Long> taskIds = new ArrayList<>();
        for (JsonNode item : root.values()) {
            taskIds.add(parseTaskId(item));
        }
        return taskIds;
    }

    /** 每项只认 taskId；title/status/startDate/endDate 是客户端快照，全部忽略。 */
    private static Long parseTaskId(JsonNode item) {
        if (item == null || !item.isObject()) {
            return null;
        }
        JsonNode id = item.get("taskId");
        if (id == null) {
            return null;
        }
        if (id.isIntegralNumber()) {
            if (!id.canConvertToLong()) {
                return null;
            }
            long value = id.longValue();
            return value > 0 ? value : null;
        }
        if (!id.isString()) {
            return null;
        }
        String text = id.asString();
        if (!POSITIVE_DECIMAL.matcher(text).matches()) {
            return null;
        }
        try {
            long value = Long.parseLong(text);
            return value > 0 ? value : null;
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    private static Map<String, Object> snapshot(TaskDetailResponse task) {
        Map<String, Object> allowed = new LinkedHashMap<>();
        allowed.put("name", task.name());
        allowed.put("status", task.status() == null ? null : task.status().name());
        allowed.put("startTime", task.startTime() == null ? null : task.startTime().toString());
        allowed.put("endTime", task.endTime() == null ? null : task.endTime().toString());
        return Collections.unmodifiableMap(allowed);
    }

    private static String sha256(String body) {
        try {
            byte[] hashed = MessageDigest.getInstance("SHA-256")
                    .digest(body.getBytes(StandardCharsets.UTF_8));
            StringBuilder hex = new StringBuilder(hashed.length * 2);
            for (byte value : hashed) {
                hex.append(Character.forDigit((value >> 4) & 0xF, 16))
                        .append(Character.forDigit(value & 0xF, 16));
            }
            return hex.toString();
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 不可用", ex);
        }
    }

    private record Decoded(String body, List<Long> taskIds) {
    }

    public record Context(
            String body,
            List<Map<String, Object>> referencedTasks,
            String format,
            int unavailable,
            int invalidOrDuplicate,
            int truncated
    ) {

        public Context {
            body = body == null ? "" : body;
            referencedTasks = referencedTasks == null ? List.of() : List.copyOf(referencedTasks);
            format = format == null ? "raw" : format;
        }

        /** 只把正文和当前引用任务交给模型；计数只属于安全日志。 */
        public Map<String, Object> modelData() {
            Map<String, Object> data = new LinkedHashMap<>();
            data.put("body", body);
            data.put("referencedTasks", referencedTasks);
            return Collections.unmodifiableMap(data);
        }
    }
}
