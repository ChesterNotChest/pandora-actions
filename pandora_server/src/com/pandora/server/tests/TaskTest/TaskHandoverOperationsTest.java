package com.pandora.server.tests.TaskTest;

import com.pandora.server.repositories.TaskRepository.*;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.repositories.shared.PersistenceContextRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.*;
import com.pandora.server.services.TaskModule.*;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.NotificationModule.*;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessTime;
import org.junit.jupiter.api.*;
import org.springframework.test.util.ReflectionTestUtils;
import java.time.Instant;
import java.util.Optional;
import static org.mockito.Mockito.*;
import static org.junit.jupiter.api.Assertions.*;

class TaskHandoverOperationsTest {
    TaskRepository tasks=mock(TaskRepository.class);
    TaskHandoverRepository requests=mock(TaskHandoverRepository.class);
    TaskPermission permission=mock(TaskPermission.class);
    TaskOrganizationFacts facts=mock(TaskOrganizationFacts.class);
    OrganizationHierarchy hierarchy=mock(OrganizationHierarchy.class);
    TaskWriteDepartmentLock lock=mock(TaskWriteDepartmentLock.class);
    OrganizationWriteGuardRepository guard=mock(OrganizationWriteGuardRepository.class);
    UserLifecycleLockPort users=mock(UserLifecycleLockPort.class);
    TaskVersionRecorder versions=mock(TaskVersionRecorder.class);
    NotificationOperations notifications=mock(NotificationOperations.class);
    BusinessTime time=mock(BusinessTime.class);
    OrganizationFactCorrection correction=mock(OrganizationFactCorrection.class);
    PersistenceContextRepository persistence=mock(PersistenceContextRepository.class);
    Task task=mock(Task.class);
    TaskHandoverOperations service;
    TaskHandoverRequest request;
    @BeforeEach void setup() {
        service=new TaskHandoverOperations(tasks,requests,permission,facts,hierarchy,lock,guard,users,versions,notifications,time);
        ReflectionTestUtils.setField(service,"factCorrection",correction);
        ReflectionTestUtils.setField(service,"persistence",persistence);
        when(guard.lock()).thenReturn(1);
        when(tasks.findAccessSnapshotById(1L)).thenReturn(Optional.of(new TaskAccessSnapshot(1,10,5,10,TaskStatus.IN_PROGRESS)));
        when(tasks.findByIdForUpdate(1L)).thenReturn(Optional.of(task));
        when(task.getId()).thenReturn(1L); when(task.getResponsibleUserId()).thenReturn(10L);
        when(task.getDepartmentId()).thenReturn(5); when(task.getStatus()).thenReturn(TaskStatus.IN_PROGRESS);
        when(permission.canView(anyLong(),eq(task))).thenReturn(true);
        when(permission.isCurrentResponsible(10L,task)).thenReturn(true);
        when(permission.currentReviewer(task)).thenReturn(Optional.of(20L));
        when(time.now()).thenReturn(Instant.parse("2026-01-01T00:00:00Z"));
        when(facts.findPerson(30L)).thenReturn(Optional.of(new TaskOrganizationFacts.Person(30, Role.EMPLOYEE, true, 5, null)));
        when(hierarchy.belongsToDepartmentOrAbove(any(),eq(5))).thenReturn(true);
        request=new TaskHandoverRequest(1,10,30,"key",time.now());
        ReflectionTestUtils.setField(request,"id",2L);
        when(requests.findByTaskIdAndId(1L,2L)).thenReturn(Optional.of(request));
        when(requests.lockByTaskIdAndId(1L,2L)).thenReturn(Optional.of(request));
    }
    @Test void pendingReviewBlocksNewRequestOnly() {
        when(task.getStatus()).thenReturn(TaskStatus.PENDING_REVIEW);
        assertThrows(RuntimeException.class, () -> service.submit(10, 1, 30, "new"));
        verify(requests, never()).save(any());
        verifyNoInteractions(notifications, versions);

        when(tasks.updateResponsibleIfCurrent(1L, 10L, 30L)).thenReturn(1);
        service.review(20, 1, 2, true, null);
        assertEquals(TaskHandoverRequest.Status.APPROVED, request.getStatus());
        verify(tasks).updateResponsibleIfCurrent(1L, 10L, 30L);
    }

    @Test void pendingSubmissionDoesNotTransfer() {
        when(requests.save(any())).thenReturn(request);
        Notification event=mock(Notification.class); when(event.getId()).thenReturn(3L);
        when(notifications.requestHandover(task,10,2,30)).thenReturn(event);
        service.submit(10,1,30,"key");
        assertEquals(TaskHandoverRequest.Status.PENDING,request.getStatus());
        verify(tasks,never()).updateResponsibleIfCurrent(anyLong(),anyLong(),anyLong());
    }
    @Test void rejectionLeavesTaskAndVersionUnchanged() {
        service.review(20,1,2,false,null);
        assertEquals(TaskHandoverRequest.Status.REJECTED,request.getStatus());
        verify(tasks,never()).updateResponsibleIfCurrent(anyLong(),anyLong(),anyLong());
        verifyNoInteractions(versions);
    }
    @Test void approvalTransfersOnceAndReplayIsIdempotent() {
        when(tasks.updateResponsibleIfCurrent(1L,10L,30L)).thenReturn(1);
        service.review(20,1,2,true,null); service.review(20,1,2,true,null);
        assertEquals(TaskHandoverRequest.Status.APPROVED,request.getStatus());
        verify(tasks,times(1)).updateResponsibleIfCurrent(1L,10L,30L);
        verify(versions,times(1)).record(20,AuditAction.TASK_HANDOVER_REVIEW,1,null);
        assertThrows(RuntimeException.class,()->service.review(20,1,2,false,null));
    }
    @Test void nonReviewerCannotDecide() {
        assertThrows(RuntimeException.class,()->service.review(99,1,2,true,null));
        assertEquals(TaskHandoverRequest.Status.PENDING,request.getStatus());
    }
    @Test void selfReviewApprovesWithoutPendingNotification() {
        when(permission.currentReviewer(task)).thenReturn(Optional.of(10L));
        when(requests.save(any())).thenReturn(request);
        when(tasks.updateResponsibleIfCurrent(1L,10L,30L)).thenReturn(1);
        service.submit(10,1,30,"key");
        assertEquals(TaskHandoverRequest.Status.APPROVED,request.getStatus());
        assertEquals(10L,request.getReviewerId());
        verify(tasks).updateResponsibleIfCurrent(1L,10L,30L);
        verify(versions).record(10,AuditAction.TASK_HANDOVER_REVIEW,1,null);
        verifyNoInteractions(notifications);
    }
    @Test void retryReturnsOriginalRequestAndRejectsDifferentPayload() {
        when(requests.findByApplicantIdAndIdempotencyKey(10L,"key")).thenReturn(Optional.of(request));
        service.submit(10,1,30,"key");
        verify(requests,never()).save(any());
        verify(notifications,never()).requestHandover(any(),anyLong(),anyLong(),anyLong());
        assertThrows(RuntimeException.class,()->service.submit(10,1,31,"key"));
    }}


