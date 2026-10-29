package com.pandora.server.tests;

import com.pandora.server.services.AuditDetailPolicy;
import com.pandora.server.services.AuditDetails;
import com.pandora.server.schema.AuditAction;
import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.*;

/**
 * 逐动作正向白名单：正常有用字段保留，未知键不静默落表，失败路径只收紧不抛错。
 */
class AuditDetailPolicyTest {

    @Test void knownUsefulKeysAndBaselineAreAllowed() {
        AuditDetails details = AuditDetails.of("title", "任务")
                .add("status", "IN_PROGRESS")
                .add("dueDate", "2026-10-31T00:00:00Z")
                .add("assigneeCount", 2)
                .add("targetType", "TASK");
        assertEquals(details, AuditDetailPolicy.enforce(
                AuditAction.TASK_UPDATE, details, true));
        assertTrue(AuditDetailPolicy.allowedKeys(AuditAction.TASK_UPDATE)
                .containsAll(java.util.Set.of("title", "status", "dueDate", "assigneeCount",
                        "targetType", "relatedType")));
        assertTrue(AuditDetailPolicy.allowedKeys(AuditAction.USER_DISABLE)
                .contains("changedFields"));
        assertTrue(AuditDetailPolicy.allowedKeys(AuditAction.TASK_CREATE)
                .contains("initialTagCount"));
        assertFalse(AuditDetailPolicy.allowedKeys(AuditAction.TASK_UPDATE)
                .contains("initialTagCount"));
    }

    @Test void successRejectsUnknownOrFlaggedStandaloneKeys() {
        assertThrows(IllegalStateException.class, () -> AuditDetailPolicy.enforce(
                AuditAction.TASK_REVIEW, AuditDetails.of("decision", "ACCEPT"), true));
        assertThrows(IllegalStateException.class, () -> AuditDetailPolicy.enforce(
                AuditAction.USER_CREATE, AuditDetails.of("position", "管理员"), true));
        assertThrows(IllegalStateException.class, () -> AuditDetailPolicy.enforce(
                AuditAction.TAG_TARGET_ADD, AuditDetails.of("add", true), true));
    }

    @Test void failureDropsUnknownKeysAndMarksTruncated() {
        AuditDetails details = AuditDetails.of("title", "任务")
                .add("decision", "ACCEPT")
                .add("targetType", "TASK");
        AuditDetails enforced = AuditDetailPolicy.enforce(
                AuditAction.TASK_REVIEW, details, false);
        assertTrue(enforced.entries().stream().anyMatch(entry -> entry.key().equals("title")));
        assertTrue(enforced.entries().stream().anyMatch(entry -> entry.key().equals("targetType")));
        assertTrue(enforced.entries().stream().noneMatch(entry -> entry.key().equals("decision")));
        assertTrue(enforced.truncated());
    }

    @Test void summaryKeyUsesEightyLimit() {
        AuditDetails exactly80 = AuditDetails.of("contentSummary", "日".repeat(80));
        assertEquals(80, ((String) exactly80.entries().get(0).value())
                .codePointCount(0, ((String) exactly80.entries().get(0).value()).length()));
        assertFalse(exactly80.entries().get(0).truncated());
        assertFalse(exactly80.truncated());

        AuditDetails eightyOne = AuditDetails.of("contentSummary", "日".repeat(81));
        assertEquals(80, ((String) eightyOne.entries().get(0).value())
                .codePointCount(0, ((String) eightyOne.entries().get(0).value()).length()));
        assertTrue(eightyOne.entries().get(0).truncated());
        assertTrue(eightyOne.truncated());
    }
}
