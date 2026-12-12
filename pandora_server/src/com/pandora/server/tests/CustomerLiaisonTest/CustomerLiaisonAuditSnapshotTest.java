package com.pandora.server.tests.CustomerLiaisonTest;

import com.pandora.server.schema.Liaison;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/** 审核审计白名单与创建快照免审查字段。 */
public class CustomerLiaisonAuditSnapshotTest {

    @Test
    @DisplayName("liaisonReviewSingleTerminalAudit")
    void liaisonReviewSingleTerminalAudit() {
        AuditSnapshot snapshot = AuditSnapshots.liaisonReview(31L, "ACCEPT", 13L);
        assertEquals(Set.of("liaisonId", "decision", "reviewerUserId"),
                snapshot.values().keySet());
        assertFalse(snapshot.toString().contains("正文"));
        assertTrue(snapshot.values().containsValue("ACCEPT"));
    }

    @Test
    @DisplayName("founderSelfReviewSingleCreateAudit")
    void founderSelfReviewSingleCreateAudit() {
        Instant at = Instant.parse("2026-12-13T01:00:00Z");
        Liaison liaison = Liaison.approvedByFounder(9L, 7L, at.minusSeconds(60), "正文", at);
        ReflectionTestUtils.setField(liaison, "id", 41L);
        AuditSnapshot snapshot = AuditSnapshots.liaison(liaison);
        assertEquals("APPROVED", snapshot.values().get("status"));
        assertEquals(7L, snapshot.values().get("reviewerUserId"));
        assertTrue(snapshot.values().containsKey("reviewedAt"));
        assertFalse(snapshot.values().containsKey("content"));
    }
}
