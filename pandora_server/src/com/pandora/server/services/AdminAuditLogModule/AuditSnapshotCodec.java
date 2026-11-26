package com.pandora.server.services.AdminAuditLogModule;

import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * 系统日志 before_json / after_json 的持久化编码。
 *
 * <p>数据库保存一个 JSON 对象（不是数组，也不是字符串中的 JSON）。编码时再次执行
 * 整体字节上限：超过 8KB 就按字段顺序丢弃尾部并标记截断，保证“快照超限”有明确
 * 提示而不是静默丢失。解码失败只影响旧行/损坏行的展示，不改变查询结果与统计。
 */
public final class AuditSnapshotCodec {

    private static final JsonMapper JSON = JsonMapper.builder().build();

    private AuditSnapshotCodec() {
    }

    public record Encoded(String json, boolean truncated) {
    }

    /** 空对象；用于创建操作的 before 与触发式操作的 after。 */
    public static String emptyJson() {
        return "{}";
    }

    /**
     * 把快照编码为不超过 8KB 的 JSON 对象。
     *
     * <p>正常情况下字段上限 24、单值上限 200，已远小于 8KB；这里的体积兜底用于
     * 多字节字符等边界，防止总字节数越界。
     */
    public static Encoded encode(AuditSnapshot snapshot) {
        AuditSnapshot source = snapshot == null ? AuditSnapshot.empty() : snapshot;
        LinkedHashMap<String, Object> values = new LinkedHashMap<>(source.values());
        boolean truncated = source.truncated();
        while (true) {
            String json = write(values);
            if (json.getBytes(StandardCharsets.UTF_8).length <= AuditSnapshot.MAX_BYTES) {
                return new Encoded(json, truncated);
            }
            if (values.isEmpty()) {
                return new Encoded(emptyJson(), true);
            }
            String last = null;
            for (String key : values.keySet()) {
                last = key;
            }
            values.remove(last);
            truncated = true;
        }
    }

    /** 编码空快照。 */
    public static Encoded encodeEmpty() {
        return new Encoded(emptyJson(), false);
    }

    /** 解码已保存的快照；空值或损坏值按空对象处理，不伪造内容。 */
    public static Map<String, Object> decode(String json) {
        if (json == null || json.isBlank()) {
            return Collections.emptyMap();
        }
        try {
            @SuppressWarnings("unchecked")
            Map<String, Object> parsed = JSON.readValue(json, Map.class);
            return parsed == null ? Collections.emptyMap() : parsed;
        } catch (RuntimeException ex) {
            return Collections.emptyMap();
        }
    }

    private static String write(Map<String, Object> values) {
        try {
            return JSON.writeValueAsString(values);
        } catch (RuntimeException ex) {
            return emptyJson();
        }
    }
}
