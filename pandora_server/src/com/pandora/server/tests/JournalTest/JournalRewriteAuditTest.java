package com.pandora.server.tests.JournalTest;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;



import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.AuditTargetType;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDate;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

public class JournalRewriteAuditTest {
    private final JournalRepository journals = mock(JournalRepository.class);
    private final UserFactsPort users = mock(UserFactsPort.class);
    private final JournalAccess access = mock(JournalAccess.class);
    private final BusinessDate dates = mock(BusinessDate.class);
    private final AdminAuditRecorder audit = mock(AdminAuditRecorder.class);
    private final PermissionEvaluator.UserFact actor =
            new PermissionEvaluator.UserFact(1L, Role.EMPLOYEE);
    private final JournalWriter writer = new JournalWriter(
            journals, users, access, dates, ignored -> { }, null, null, audit);

    @Test void missingInitialLookupRecordsExactlyOneUpdateFailure() {
        when(journals.find(77L)).thenReturn(Optional.empty());

        BusinessException error = assertThrows(BusinessException.class,
                () -> writer.rewrite(actor, 77L, "请求正文"));

        assertEquals(404, error.status());
        assertFailure(error);
        verify(journals).find(77L);
        verifyNoMoreInteractions(journals);
        verifyNoInteractions(users, access, dates);
    }

    @Test void initialLookupErrorIsPreservedAndAuditedExactlyOnce() {
        RuntimeException original = new IllegalStateException("数据库内部诊断");
        when(journals.find(77L)).thenThrow(original);

        assertSame(original, assertThrows(RuntimeException.class,
                () -> writer.rewrite(actor, 77L, "请求正文")));

        assertFailure(original);
        verify(journals).find(77L);
        verifyNoMoreInteractions(journals);
        verifyNoInteractions(users, access, dates);
    }

    @Test void downstreamFailureIsNotAuditedTwiceByLookupBoundary() {
        LocalDate today = LocalDate.of(2026, 10, 26);
        Journal existing = new Journal("已有正文", 1L, today);
        ReflectionTestUtils.setField(existing, "id", 77L);
        when(journals.find(77L)).thenReturn(Optional.of(existing));
        when(users.find(1L)).thenReturn(Optional.of(actor));
        BusinessException original = BusinessException.forbidden();
        doThrow(original).when(access).require(eq(actor), eq(actor), any());

        assertSame(original, assertThrows(BusinessException.class,
                () -> writer.rewrite(actor, 77L, "请求正文")));

        assertFailure(original);
        verify(journals).find(77L);
        verifyNoMoreInteractions(journals);
    }

    private void assertFailure(RuntimeException original) {
        ArgumentCaptor<AuditEvent> intent = ArgumentCaptor.forClass(AuditEvent.class);
        verify(audit, times(1)).failure(intent.capture(), same(original));
        AuditEvent event = intent.getValue();
        assertEquals(actor.id(), event.actorId());
        assertEquals(AuditAction.JOURNAL_UPDATE, event.action());
        assertEquals(AuditTargetType.JOURNAL, event.targetType());
        assertEquals(77L, event.targetId());
        verifyNoMoreInteractions(audit);
    }
}
