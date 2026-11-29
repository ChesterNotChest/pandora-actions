package com.pandora.server.tests.TaskTest;

import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskModule.TaskHandoverOperations;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.requests.TaskDetailResponse;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TaskHandoverCommandResultTest {
    @Test void successfulReviewReturnsCommandResultEvenIfActorLosesReadAccess() {
        var operations=mock(TaskOperations.class);
        var handover=mock(TaskHandoverOperations.class);
        var audit=mock(AdminAuditRecorder.class);
        var service=new TaskService(operations);
        ReflectionTestUtils.setField(service,"handover",handover);
        ReflectionTestUtils.setField(service,"handoverAudit",audit);
        var result=mock(TaskDetailResponse.class);
        when(operations.detail(20,1)).thenThrow(new IllegalStateException("access lost"));
        when(operations.handoverCommandResult(20,1)).thenReturn(result);
        assertSame(result,service.reviewHandover(20,1,2,true,null));
        verify(operations,never()).detail(20,1);
        verify(handover).review(20,1,2,true,null);
    }
    @Test void auditFailurePropagatesSoTransactionCanRollBack() {
        var operations=mock(TaskOperations.class);
        var handover=mock(TaskHandoverOperations.class);
        var audit=mock(AdminAuditRecorder.class);
        var service=new TaskService(operations);
        ReflectionTestUtils.setField(service,"handover",handover);
        ReflectionTestUtils.setField(service,"handoverAudit",audit);
        doThrow(new IllegalStateException("audit unavailable")).when(audit).record(
                anyLong(), any(), anyLong(), any(com.pandora.server.services.AdminAuditLogModule.AuditSnapshot.class));
        assertThrows(IllegalStateException.class, () -> service.reviewHandover(20,1,2,true,null));
        verify(audit).failure(any(), any());
        verify(operations,never()).handoverCommandResult(anyLong(),anyLong());
        }
    @Test void failedReviewAuditsKnownHandoverParties() {
        var operations=mock(TaskOperations.class);
        var handover=mock(TaskHandoverOperations.class);
        var audit=mock(AdminAuditRecorder.class);
        var service=new TaskService(operations);
        ReflectionTestUtils.setField(service,"handover",handover);
        ReflectionTestUtils.setField(service,"handoverAudit",audit);
        var request=new com.pandora.server.schema.TaskHandoverRequest(1,10,30,"key",java.time.Instant.EPOCH);
        when(handover.auditById(1,2)).thenReturn(request);
        doThrow(new IllegalStateException("rejected")).when(handover).review(20,1,2,true,null);
        assertThrows(IllegalStateException.class, () -> service.reviewHandover(20,1,2,true,null));
        var captured=org.mockito.ArgumentCaptor.forClass(com.pandora.server.services.AdminAuditLogModule.AuditEvent.class);
        verify(audit).failure(captured.capture(), any());
        assertEquals(10L,captured.getValue().before().values().get("originalResponsibleUserId"));
        assertEquals(30L,captured.getValue().before().values().get("targetResponsibleUserId"));
    }
}