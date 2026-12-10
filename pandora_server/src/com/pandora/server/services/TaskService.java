package com.pandora.server.services;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;

import com.pandora.server.services.NotificationModule.OrganizationFactCorrection;

import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.requests.*;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.TaskStatus;
import java.time.Instant;
import java.time.YearMonth;
import java.util.Collection;
import java.util.List;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import static com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS;

@Service
public class TaskService {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.TaskModule.TaskHandoverOperations handover;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder handoverAudit;
    private final TaskOperations operations;
    @org.springframework.beans.factory.annotation.Autowired
    private ConditionalReadRevisions revisions;
    private void invalidateTaskReads() {
        // Directly constructed unit-test facades have no Spring transaction or injected collaborators.
        if (revisions != null) revisions.mark(TASKS);
    }
    public TaskService(TaskOperations operations) { this.operations = operations; }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse create(long actorId, TaskCreateRequest request) {
        invalidateTaskReads();
        return operations.create(actorId,request);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,associatedOnly,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,associatedOnly,associatedUserId,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,associatedOnly,associatedUserId,mineOnly,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                boolean personalOrder,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,associatedOnly,associatedUserId,mineOnly,personalOrder,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                boolean personalOrder,
                                                Long creatorFilter,
                                                Long responsibleFilter,
                                                int page,
                                                int size) {
        return operations.list(actorId,statuses,keyword,rangeStart,rangeEnd,associatedOnly,associatedUserId,mineOnly,personalOrder,creatorFilter,responsibleFilter,page,size);
    }
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> archived(long actorId,
                                                    Collection<TaskStatus> statuses,
                                                    String keyword,
                                                    Instant rangeStart,
                                                    Instant rangeEnd,
                                                    Integer departmentId,
                                                    Long creatorFilter,
                                                    Long responsibleFilter,
                                                    int page,
                                                    int size) {
        return operations.archived(actorId,statuses,keyword,rangeStart,rangeEnd,departmentId,creatorFilter,responsibleFilter,page,size);
    }
    @Transactional(readOnly = true)
    public TaskDetailResponse detail(long actorId, long taskId) {
        return operations.detail(actorId,taskId);
    }
    @Transactional(readOnly = true)
    public TaskDetailResponse archivedDetail(long actorId, long taskId) {
        return operations.archivedDetail(actorId,taskId);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        invalidateTaskReads();
        return operations.replaceAssignees(actorId,taskId,userIds);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision) {
        invalidateTaskReads();
        return operations.review(actorId,taskId,decision);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision,
                                     Long requestNotificationId) {
        invalidateTaskReads();
        return operations.review(actorId,taskId,decision,requestNotificationId);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse edit(long actorId, long taskId, TaskEditRequest request) {
        invalidateTaskReads();
        return operations.edit(actorId,taskId,request);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse resubmit(long actorId, long taskId, TaskEditRequest request) {
        invalidateTaskReads();
        return operations.resubmit(actorId,taskId,request);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse terminate(long actorId, long taskId) {
        invalidateTaskReads();
        return operations.terminate(actorId,taskId);
    }
    @Transactional(readOnly = true)
    public CompletionRateResponse completionRate(YearMonth month) {
        return operations.completionRate(month);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse requestHandover(long actor, long taskId, long target, String key) {
        invalidateTaskReads();
        var action = com.pandora.server.schema.AuditAction.TASK_HANDOVER_REQUEST;
        var snapshot = com.pandora.server.services.AdminAuditLogModule.AuditSnapshot.of("targetResponsibleUserId", target);
        try {
            handover.submit(actor, taskId, target, key);
            var request = handover.auditByRetry(actor, key);
            if (request != null) snapshot = snapshot.put("handoverId", request.getId()).put("originalResponsibleUserId", request.getApplicantId());
            handoverAudit.record(actor, action, taskId, snapshot);
            return operations.handoverCommandResult(actor, taskId);
        } catch (RuntimeException ex) {
            handoverAudit.failure(com.pandora.server.services.AdminAuditLogModule.AuditEvent.failure(actor, action, taskId, snapshot), ex);
            throw ex;
        }
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse reviewHandover(long actor, long taskId, long requestId, boolean accept, Long notificationId) {
        invalidateTaskReads();
        var action = com.pandora.server.schema.AuditAction.TASK_HANDOVER_REVIEW;
        var snapshot = com.pandora.server.services.AdminAuditLogModule.AuditSnapshot.of("handoverRequestId", requestId).put("decision", accept ? "ACCEPT" : "REJECT");
        try {
            var request = handover.auditById(taskId, requestId);
            if (request != null) snapshot = snapshot.put("originalResponsibleUserId", request.getApplicantId()).put("targetResponsibleUserId", request.getTargetResponsibleUserId());
            handover.review(actor, taskId, requestId, accept, notificationId);
            handoverAudit.record(actor, action, taskId, snapshot);
            return operations.handoverCommandResult(actor, taskId);
        } catch (RuntimeException ex) {
            handoverAudit.failure(com.pandora.server.services.AdminAuditLogModule.AuditEvent.failure(actor, action, taskId, snapshot), ex);
            throw ex;
        }
    }
}
