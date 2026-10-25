package com.pandora.server.tests;

import com.pandora.server.requests.AuditDetail;
import com.pandora.server.services.AuditDetails;
import com.pandora.server.services.AuditDetailsCodec;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 审计详情的集中边界：条目数、单值长度、敏感键/值、整体体积与截断标记。
 */
class AuditDetailsTest {

    @Test void capsAndTruncationMarkers() {
        AuditDetails details = AuditDetails.of("title", "短标题");
        for (int i = 0; i < 20; i++) {
            details = details.add("field" + i, "value" + i);
        }
        assertTrue(details.entries().size() <= AuditDetails.MAX_ENTRIES);
        assertTrue(details.truncated());

        String longValue = "长".repeat(300);
        AuditDetails cut = AuditDetails.of("summary", longValue);
        AuditDetail entry = cut.entries().get(0);
        assertTrue(entry.truncated());
        assertEquals(AuditDetails.MAX_VALUE_LENGTH,
                ((String) entry.value()).codePointCount(0, ((String) entry.value()).length()));

        AuditDetails forbidden = AuditDetails.of("password", "secret-value")
                .add("token", "token-value")
                .add("idCard", "110101199001011234")
                .add("phone", "13800138000")
                .add("note", "联系 13800138000");
        assertEquals(1, forbidden.entries().size());
        assertTrue(forbidden.truncated());
        assertEquals("note", forbidden.entries().get(0).key());
        assertFalse(String.valueOf(forbidden.entries().get(0).value()).contains("13800138000"));

        AuditDetails nonScalar = AuditDetails.of("changedFields", java.util.List.of("email"));
        assertTrue(nonScalar.entries().isEmpty(), "对象/集合不得被 String.valueOf 落表");
        assertTrue(nonScalar.truncated());
    }

    @Test void encodedJsonStaysWithinBoundedSizeAndDropsTail() {
        AuditDetails details = AuditDetails.empty();
        for (int i = 0; i < 12; i++) {
            details = details.add("k" + i, "长".repeat(120));
        }
        AuditDetailsCodec.Encoded encoded = AuditDetailsCodec.encode(details);
        assertTrue(encoded.json().getBytes(java.nio.charset.StandardCharsets.UTF_8).length
                <= AuditDetailsCodec.MAX_BYTES);
        assertTrue(encoded.truncated());
        assertTrue(AuditDetailsCodec.decode(encoded.json()).size() < 12);
        assertEquals(java.util.List.of(), AuditDetailsCodec.decode("not-json"));
    }
}
