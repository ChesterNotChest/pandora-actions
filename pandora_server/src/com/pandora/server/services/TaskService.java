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

@Service
public class TaskService {
    private final TaskOperations operations;
    public TaskService(TaskOperations operations) { this.operations = operations; }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse create(long actorId, TaskCreateRequest request) {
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
        return operations.replaceAssignees(actorId,taskId,userIds);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision) {
        return operations.review(actorId,taskId,decision);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision,
                                     Long requestNotificationId) {
        return operations.review(actorId,taskId,decision,requestNotificationId);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse edit(long actorId, long taskId, TaskEditRequest request) {
        return operations.edit(actorId,taskId,request);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskSubmissionResponse resubmit(long actorId, long taskId, TaskEditRequest request) {
        return operations.resubmit(actorId,taskId,request);
    }
    @Transactional(isolation = Isolation.READ_COMMITTED)
    public TaskDetailResponse terminate(long actorId, long taskId) {
        return operations.terminate(actorId,taskId);
    }
    @Transactional(readOnly = true)
    public CompletionRateResponse completionRate(YearMonth month) {
        return operations.completionRate(month);
    }
}
