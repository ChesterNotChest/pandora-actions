package com.pandora.server.tests;

import com.pandora.server.services.AuditSnapshot;
import com.pandora.server.services.AuditSnapshotCodec;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 操作前/操作后 JSON 快照的安全边界与编码。
 *
 * <p>覆盖：保留标量业务字段、脱敏证件/手机号/邮箱、拦截密码/凭据/原始载荷键、
 * 单值与条目上限、整体字节上限，以及编码/解码的可逆性。旧的详情列表语义已由
 * before_json/after_json 取代。
 */
class AuditSnapshotTest {

    @Test
    void keepsScalarBusinessFieldsInInsertionOrder() {
        AuditSnapshot snapshot = AuditSnapshot.of("name", "任务")
                .put("status", "IN_PROGRESS")
                .put("assigneeCount", 3)
                .put("allDay", true);

        assertEquals(java.util.List.of("name", "status", "assigneeCount", "allDay"),
                snapshot.keys());
        assertEquals("任务", snapshot.values().get("name"));
        assertEquals(3, snapshot.values().get("assigneeCount"));
        assertEquals(true, snapshot.values().get("allDay"));
        assertFalse(snapshot.truncated());
    }

    @Test
    void masksFormattedPiiInValues() {
        AuditSnapshot snapshot = AuditSnapshot.of("contentSummary",
                        "联系 138-0013-8000 / +8613800138000；证件 110101 19900101 1234。保留摘要")
                .put("remark", "邮箱 someone@example.com 保留");

        String json = AuditSnapshotCodec.encode(snapshot).json();
        assertTrue(json.contains("[已脱敏]"));
        assertTrue(json.contains("保留摘要"));
        assertFalse(json.contains("138-0013-8000"));
        assertFalse(json.contains("+8613800138000"));
        assertFalse(json.contains("110101 19900101 1234"));
        assertFalse(json.contains("someone@example.com"));
    }

    @Test
    void dropsCredentialAndRawPayloadKeys() {
        AuditSnapshot snapshot = AuditSnapshot.of("password", "plain")
                .put("token", "abc")
                .put("idCard", "110101199001011234")
                .put("phone", "13800138000")
                .put("email", "a@b.com")
                .put("request", "raw")
                .put("before", "raw")
                .put("content", "full body")
                .put("name", "保留");

        assertEquals(Map.of("name", "保留"), snapshot.values());
        assertTrue(snapshot.truncated(), "被拦截的键必须显式标记截断");
    }

    @Test
    void ignoresNonScalarValues() {
        AuditSnapshot snapshot = AuditSnapshot.of("tags", java.util.List.of("a", "b"))
                .put("nested", Map.of("k", "v"))
                .put("name", "保留");

        assertEquals(Map.of("name", "保留"), snapshot.values());
        assertTrue(snapshot.truncated());
    }

    @Test
    void capsValueLengthAndMarksTruncated() {
        AuditSnapshot snapshot = AuditSnapshot.of("contentSummary", "长".repeat(300));
        String value = (String) snapshot.values().get("contentSummary");

        assertEquals(AuditSnapshot.MAX_VALUE_LENGTH,
                value.codePointCount(0, value.length()));
        assertTrue(value.endsWith("…"));
        assertTrue(snapshot.truncated());
    }

    @Test
    void capsEntryCount() {
        AuditSnapshot snapshot = AuditSnapshot.empty();
        for (int i = 0; i < AuditSnapshot.MAX_ENTRIES + 5; i++) {
            snapshot = snapshot.put("field" + i, "v" + i);
        }

        assertEquals(AuditSnapshot.MAX_ENTRIES, snapshot.values().size());
        assertTrue(snapshot.truncated());
    }

    @Test
    void skipsNullAndBlankWithoutMarkingTruncated() {
        AuditSnapshot snapshot = AuditSnapshot.of("completedTime", null)
                .put("birthday", "   ")
                .put("status", "ENABLED");

        assertEquals(Map.of("status", "ENABLED"), snapshot.values());
        assertFalse(snapshot.truncated(),
                "可空字段没有值不是截断，否则每条记录都会误报已截断");
    }

    @Test
    void codecRoundTripsObjectAndEmpty() {
        AuditSnapshot snapshot = AuditSnapshot.of("name", "任务").put("status", "CLOSED");
        AuditSnapshotCodec.Encoded encoded = AuditSnapshotCodec.encode(snapshot);

        assertFalse(encoded.truncated());
        assertEquals("{\"name\":\"任务\",\"status\":\"CLOSED\"}", encoded.json());
        assertEquals(Map.of("name", "任务", "status", "CLOSED"),
                AuditSnapshotCodec.decode(encoded.json()));
        assertEquals("{}", AuditSnapshotCodec.encodeEmpty().json());
        assertTrue(AuditSnapshotCodec.decode(null).isEmpty());
        assertTrue(AuditSnapshotCodec.decode("not-json").isEmpty());
    }

    @Test
    void codecCapsWholeJsonAtByteLimit() {
        AuditSnapshot snapshot = AuditSnapshot.empty();
        for (int i = 0; i < AuditSnapshot.MAX_ENTRIES; i++) {
            snapshot = snapshot.put("field" + i, "值".repeat(160));
        }
        AuditSnapshotCodec.Encoded encoded = AuditSnapshotCodec.encode(snapshot);

        assertNotNull(encoded.json());
        assertTrue(encoded.json().getBytes(java.nio.charset.StandardCharsets.UTF_8).length
                <= AuditSnapshot.MAX_BYTES);
        assertTrue(encoded.truncated());
    }

    @Test
    void emptyAfterMeansTriggerForSuccessOnly() {
        // 服务层使用空 after 表达触发式操作；失败记录同样为空但是 success=false。
        assertTrue(new com.pandora.server.requests.AuditLogItem(
                1L, java.time.Instant.EPOCH, 1L, "甲", "员工",
                com.pandora.server.schema.AuditAction.OWN_PASSWORD_CHANGE,
                com.pandora.server.schema.AuditTargetType.USER, 1L, null, null,
                true, null, null, Map.of(), null, false, false).isTrigger());
        assertFalse(new com.pandora.server.requests.AuditLogItem(
                2L, java.time.Instant.EPOCH, 1L, "甲", "员工",
                com.pandora.server.schema.AuditAction.OWN_PASSWORD_CHANGE,
                com.pandora.server.schema.AuditTargetType.USER, 1L, null, null,
                false, "INTERNAL_ERROR", "服务内部错误", Map.of(), null,
                false, false).isTrigger());
    }
}
