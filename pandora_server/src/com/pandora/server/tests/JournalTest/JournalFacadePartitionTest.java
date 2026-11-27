package com.pandora.server.tests.JournalTest;
import com.pandora.server.services.JournalModule.JournalReader;
import com.pandora.server.services.JournalWriteService;


import com.pandora.server.services.AIReportModule.JournalReportPort;
import com.pandora.server.requests.JournalSaveResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** Tests the real facade contract; does not claim to validate persistence behind its writer. */
public class JournalFacadePartitionTest {
    private static final UserFact ACTOR = new UserFact(7L, Role.EMPLOYEE);
    private static final LocalDate DAY = LocalDate.of(2026, 11, 17);
    private static final JournalView SAVED = new JournalView(77L, "committed", 7L, DAY);
    private static final JournalSaveResult.GenerationResult ACCEPTED =
            new JournalSaveResult.GenerationResult(true, "IN_PROGRESS", null, null);
    private final JournalWriter writer = mock(JournalWriter.class);
    private final JournalReportPort reports = mock(JournalReportPort.class);
    private final JournalService service = new JournalService(new JournalWriteService(writer), mock(JournalReader.class), reports);

    @Test void saveNormal() {
        when(writer.save(ACTOR, 7L, DAY, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(ACCEPTED);
        JournalSaveResult result = service.save(ACTOR, 7L, DAY, "committed");
        assertTrue(result.saved());
        assertSame(SAVED, result.journal());
        assertEquals(ACCEPTED, result.generation());
        var order = inOrder(writer, reports);
        order.verify(writer).save(ACTOR, 7L, DAY, "committed");
        order.verify(reports).submit(SAVED);
    }

    @Test void saveNullGenerationBoundary() {
        when(writer.save(ACTOR, 7L, DAY, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(null);
        assertCommittedWithFailedGeneration(service.save(ACTOR, 7L, DAY, "committed"));
    }

    @Test void saveWriteFailureRejected() {
        BusinessException rejected = BusinessException.invalid("content", "content required");
        when(writer.save(ACTOR, 7L, DAY, null)).thenThrow(rejected);
        assertSame(rejected, assertThrows(BusinessException.class,
                () -> service.save(ACTOR, 7L, DAY, null)));
        verifyNoInteractions(reports);
    }

    @Test void saveSubmitFailureContained() {
        when(writer.save(ACTOR, 7L, DAY, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenThrow(new IllegalStateException("queue unavailable"));
        assertCommittedWithFailedGeneration(service.save(ACTOR, 7L, DAY, "committed"));
        verify(writer, times(1)).save(ACTOR, 7L, DAY, "committed");
    }

    @Test void saveTagsNormal() {
        List<Long> tags = List.of(11L);
        when(writer.save(ACTOR, 7L, DAY, "committed", tags)).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(ACCEPTED);
        JournalSaveResult result = service.save(ACTOR, 7L, DAY, "committed", tags);
        assertTrue(result.saved());
        assertSame(SAVED, result.journal());
        assertEquals(ACCEPTED, result.generation());
        var order = inOrder(writer, reports);
        order.verify(writer).save(ACTOR, 7L, DAY, "committed", tags);
        order.verify(reports).submit(SAVED);
    }

    @Test void saveTagsEmptyBoundary() {
        when(writer.save(ACTOR, 7L, DAY, "committed", List.of())).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(ACCEPTED);
        JournalSaveResult result = service.save(ACTOR, 7L, DAY, "committed", List.of());
        assertTrue(result.saved());
        assertEquals(ACCEPTED, result.generation());
        verify(writer).save(ACTOR, 7L, DAY, "committed", List.of());
        verify(writer, never()).save(ACTOR, 7L, DAY, "committed");
    }

    @Test void saveTagsWriteFailureRejected() {
        BusinessException rejected = BusinessException.invalid("content", "content required");
        when(writer.save(ACTOR, 7L, DAY, null, List.of())).thenThrow(rejected);
        assertSame(rejected, assertThrows(BusinessException.class,
                () -> service.save(ACTOR, 7L, DAY, null, List.of())));
        verifyNoInteractions(reports);
    }

    @Test void saveTagsSubmitFailureContained() {
        when(writer.save(ACTOR, 7L, DAY, "committed", List.of())).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenThrow(new IllegalStateException("queue unavailable"));
        assertCommittedWithFailedGeneration(service.save(ACTOR, 7L, DAY, "committed", List.of()));
        verify(writer, times(1)).save(ACTOR, 7L, DAY, "committed", List.of());
    }

    @Test void saveTagsNullGenerationBoundary() {
        when(writer.save(ACTOR, 7L, DAY, "committed", List.of())).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(null);
        assertCommittedWithFailedGeneration(service.save(ACTOR, 7L, DAY, "committed", List.of()));
    }

    @Test void rewriteNormal() {
        when(writer.rewrite(ACTOR, 77L, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(ACCEPTED);
        JournalSaveResult result = service.rewrite(ACTOR, 77L, "committed");
        assertTrue(result.saved());
        assertSame(SAVED, result.journal());
        assertEquals(ACCEPTED, result.generation());
        var order = inOrder(writer, reports);
        order.verify(writer).rewrite(ACTOR, 77L, "committed");
        order.verify(reports).submit(SAVED);
    }

    @Test void rewriteNullGenerationBoundary() {
        when(writer.rewrite(ACTOR, 77L, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenReturn(null);
        assertCommittedWithFailedGeneration(service.rewrite(ACTOR, 77L, "committed"));
    }

    @Test void rewriteWriteFailureRejected() {
        BusinessException rejected = BusinessException.invalid("content", "content required");
        when(writer.rewrite(ACTOR, 77L, null)).thenThrow(rejected);
        assertSame(rejected, assertThrows(BusinessException.class,
                () -> service.rewrite(ACTOR, 77L, null)));
        verifyNoInteractions(reports);
    }

    @Test void rewriteSubmitFailureContained() {
        when(writer.rewrite(ACTOR, 77L, "committed")).thenReturn(SAVED);
        when(reports.submit(SAVED)).thenThrow(new IllegalStateException("queue unavailable"));
        assertCommittedWithFailedGeneration(service.rewrite(ACTOR, 77L, "committed"));
        verify(writer, times(1)).rewrite(ACTOR, 77L, "committed");
    }

    private static void assertCommittedWithFailedGeneration(JournalSaveResult result) {
        assertTrue(result.saved());
        assertSame(SAVED, result.journal());
        assertFalse(result.generation().accepted());
        assertEquals("FAILED", result.generation().state());
        assertEquals("INTERNAL_ERROR", result.generation().code());
        assertNull(result.generation().report());
    }
}
