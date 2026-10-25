package com.pandora.server.tests;

import com.pandora.server.requests.AuditDetail;
import com.pandora.server.services.AuditDetails;
import com.pandora.server.services.AuditDetailsCodec;
import org.junit.jupiter.api.Test;

import java.time.Duration;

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

    @Test void redactsFormattedPiiBeforeSummaryTruncation() {
        AuditDetails formatted = AuditDetails.of("contentSummary",
                "联系 138-0013-8000 / +8613800138000；证件 110101 19900101 1234。"
                        + "保留摘要 user@example.com");
        String summary = (String) formatted.entries().get(0).value();
        assertTrue(summary.contains("[已脱敏]"));
        assertTrue(summary.contains("保留摘要"));
        assertFalse(summary.contains("138-0013-8000"));
        assertFalse(summary.contains("+8613800138000"));
        assertFalse(summary.contains("110101 19900101 1234"));
        assertFalse(summary.contains("13800138000"));
        assertFalse(summary.contains("user@example.com"));

        AuditDetails longTld = AuditDetails.of("contentSummary",
                "user@example." + "a".repeat(30));
        assertEquals("[已脱敏]", longTld.entries().get(0).value());

        String prefix = "前".repeat(70);
        AuditDetails boundary = AuditDetails.of("contentSummary",
                prefix + " 联系 138-0013-8000 尾部");
        String cut = (String) boundary.entries().get(0).value();
        assertEquals(80, cut.codePointCount(0, cut.length()));
        assertTrue(cut.startsWith(prefix));
        assertTrue(cut.contains("[已脱敏]"));
        assertFalse(cut.contains("138"));
        assertTrue(boundary.truncated());
        assertTrue(boundary.entries().get(0).truncated());
    }

    @Test void longTextRedactionStaysLinearAndPiiStillMasked() {
        String annotationLike = "a".repeat(1_000_001);
        String withoutAt = "x".repeat(2_000_000);
        String atAndDot = "a".repeat(1_000_000) + "@" + "b".repeat(1_000_000)
                + "." + "c".repeat(1_000);
        String repeatedAAt = "a@".repeat(500_000);
        String repeatedAtA = "@a".repeat(500_000);
        String formattedPii = "前".repeat(70)
                + " 联系 138-0013-8000 / +8613800138000；证件 110101 19900101 1234 尾部";

        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("name", annotationLike);
            assertEquals(120, ((String) details.entries().get(0).value())
                    .codePointCount(0, ((String) details.entries().get(0).value()).length()));
        });
        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("name", withoutAt);
            assertEquals(120, ((String) details.entries().get(0).value())
                    .codePointCount(0, ((String) details.entries().get(0).value()).length()));
        });
        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("name", atAndDot);
            assertEquals(120, ((String) details.entries().get(0).value())
                    .codePointCount(0, ((String) details.entries().get(0).value()).length()));
        });
        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("name", repeatedAAt);
            assertEquals(120, ((String) details.entries().get(0).value())
                    .codePointCount(0, ((String) details.entries().get(0).value()).length()));
        });
        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("name", repeatedAtA);
            assertEquals(120, ((String) details.entries().get(0).value())
                    .codePointCount(0, ((String) details.entries().get(0).value()).length()));
        });
        assertTimeoutPreemptively(Duration.ofSeconds(5), () -> {
            AuditDetails details = AuditDetails.of("contentSummary", formattedPii);
            String summary = (String) details.entries().get(0).value();
            assertEquals(80, summary.codePointCount(0, summary.length()));
            assertTrue(summary.contains("[已脱敏]"));
            assertFalse(summary.contains("138-0013-8000"));
            assertFalse(summary.contains("+8613800138000"));
            assertFalse(summary.contains("110101 19900101 1234"));
            assertTrue(details.truncated());
        });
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
