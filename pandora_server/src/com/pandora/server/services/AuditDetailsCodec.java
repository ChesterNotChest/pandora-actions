package com.pandora.server.services;

import com.pandora.server.requests.AuditDetail;
import tools.jackson.databind.json.JsonMapper;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * 审计详情的持久化编码。
 *
 * <p>数据库只保存一个受限 JSON 数组。编码时再次执行整体体积校验：超过 4KB 就按
 * 条目顺序丢弃尾部并标记截断，保证“详情超限”有明确提示而不是静默丢失。解码失败
 * 只影响旧行/损坏行的详情展示，不改变查询结果与统计。
 */
public final class AuditDetailsCodec {

    public static final int MAX_BYTES = 4096;

    private static final JsonMapper JSON = JsonMapper.builder().build();

    private AuditDetailsCodec() {
    }

    public record Encoded(String json, boolean truncated) {
    }

    /**
     * 把详情编码为不超过 4KB 的 JSON 数组。
     *
     * <p>正常情况下详情条目上限 12、单值上限 120，已经远小于 4KB；这里的体积
     * 兜底用于多字节字符等边界，防止总字节数越界。
     */
    public static Encoded encode(AuditDetails details) {
        AuditDetails source = details == null ? AuditDetails.empty() : details;
        List<AuditDetail> entries = new ArrayList<>(source.entries());
        boolean truncated = source.truncated();
        while (true) {
            String json = write(entries);
            if (json.getBytes(StandardCharsets.UTF_8).length <= MAX_BYTES) {
                return new Encoded(json, truncated);
            }
            if (entries.isEmpty()) {
                return new Encoded("[]", true);
            }
            entries.remove(entries.size() - 1);
            truncated = true;
        }
    }

    /** 解码已保存的详情；空值或损坏值按空列表处理，不伪造详情。 */
    public static List<AuditDetail> decode(String json) {
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            AuditDetail[] parsed = JSON.readValue(json, AuditDetail[].class);
            return parsed == null ? List.of() : List.of(parsed);
        } catch (RuntimeException ex) {
            return List.of();
        }
    }

    private static String write(List<AuditDetail> entries) {
        try {
            return JSON.writeValueAsString(entries.toArray(AuditDetail[]::new));
        } catch (RuntimeException ex) {
            return "[]";
        }
    }
}
