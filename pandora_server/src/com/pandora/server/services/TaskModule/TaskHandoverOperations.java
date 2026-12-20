package com.pandora.server.services.TaskModule;

import com.pandora.server.repositories.TaskRepository.TaskHandoverRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import org.springframework.stereotype.Component;
import java.util.Objects;
import java.util.TreeSet;

/** Operations run inside TaskService's write transaction. */
@Component
public class TaskHandoverOperations {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection;
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.repositories.shared.PersistenceContextRepository persistence;
    private final TaskRepository tasks;
    private final TaskHandoverRepository handovers;
    private final TaskPermission permission;
    private final TaskOrganizationFacts facts;
    private final OrganizationHierarchy hierarchy;
    private final TaskWriteDepartmentLock departmentLock;
    private final OrganizationWriteGuardRepository guard;
    private final UserLifecycleLockPort userLocks;
    private final TaskVersionRecorder versions;
    private final NotificationOperations notifications;
    private final BusinessTime time;

    public TaskHandoverOperations(TaskRepository tasks, TaskHandoverRepository handovers, TaskPermission permission,
            TaskOrganizationFacts facts, OrganizationHierarchy hierarchy, TaskWriteDepartmentLock departmentLock,
            OrganizationWriteGuardRepository guard, UserLifecycleLockPort userLocks, TaskVersionRecorder versions,
            NotificationOperations notifications, BusinessTime time) {
        this.tasks=tasks; this.handovers=handovers; this.permission=permission; this.facts=facts; this.hierarchy=hierarchy;
        this.departmentLock=departmentLock; this.guard=guard; this.userLocks=userLocks; this.versions=versions;
        this.notifications=notifications; this.time=time;
    }
    public TaskHandoverRequest auditByRetry(long actor, String key) {
        return handovers.findByApplicantIdAndIdempotencyKey(actor, key).orElse(null);
    }
    public TaskHandoverRequest auditById(long taskId, long id) {
        return handovers.findByTaskIdAndId(taskId, id).orElse(null);
    }
    private Task lockTask(long id, long target, long actor) {
        var prepared = departmentLock.prepareTaskWrite(id, java.util.List.of(target, actor));
        departmentLock.lockTaskForWrite(id);
        Task task = tasks.findByIdForUpdate(id).orElseThrow(ApiException::taskNotFound);
        departmentLock.requireCurrentLocked(prepared, task);
        return task;
    }
    public void submit(long actor, long taskId, long target, String key) {
        if (key==null || key.isBlank() || key.length()>128) throw ApiException.validation("idempotencyKey", "请提供有效的重试标识");
        Task task=lockTask(taskId,target,actor);
        if (!permission.canView(actor,task)) throw ApiException.forbidden();
        var previous=handovers.findByApplicantIdAndIdempotencyKey(actor,key).orElse(null);
        if (previous!=null) {
            if (!Objects.equals(previous.getTaskId(),taskId) || !Objects.equals(previous.getTargetResponsibleUserId(),target))
                throw ApiException.stateConflict("重试标识已用于其他申请");
            return;
        }
        if (!permission.isCurrentResponsible(actor,task)) throw ApiException.forbidden();
        if (task.getStatus()==TaskStatus.CLOSED) throw ApiException.stateConflict("已完成任务不能交接");
        if (task.getStatus() == TaskStatus.PENDING_REVIEW)
            throw ApiException.stateConflict("待审核任务不能发起交接");
        if (target==actor || !eligibleTarget(target,task.getDepartmentId()))
            throw ApiException.validation("targetResponsibleUserId", "交接目标不符合资格");
        if (handovers.lockPendingByTaskId(taskId).isPresent()) throw ApiException.stateConflict("已有待审交接申请");
        var request=handovers.save(new TaskHandoverRequest(taskId,actor,target,key,time.now()));
        if (permission.currentReviewer(task).filter(id -> id==actor).isPresent()) {
            approve(task,request,actor);
        } else {
            request.setNotificationId(notifications.requestHandover(task,actor,request.getId(),target).getId());
        }
    }
    public void review(long actor, long taskId, long requestId, boolean accept, Long notificationId) {
        var snapshot=handovers.findByTaskIdAndId(taskId,requestId).orElseThrow(ApiException::taskNotFound);
        Task task=lockTask(taskId,snapshot.getTargetResponsibleUserId(),actor);
        var before=handovers.lockByTaskIdAndId(taskId,requestId).orElseThrow(ApiException::taskNotFound);
        persistence.refreshIfManaged(before);
        if (!permission.canView(actor,task)) throw ApiException.forbidden();
        notifications.requireHandoverSource(taskId,requestId,notificationId, before.getStatus()==TaskHandoverRequest.Status.PENDING);
        if (before.getStatus()!=TaskHandoverRequest.Status.PENDING) {
            if ((accept && before.getStatus()==TaskHandoverRequest.Status.APPROVED) || (!accept && before.getStatus()==TaskHandoverRequest.Status.REJECTED)) return;
            throw ApiException.stateConflict("申请已处理");
        }
        if (!permission.currentReviewer(task).filter(id -> id==actor).isPresent()) throw ApiException.forbidden();
        if (!Objects.equals(task.getResponsibleUserId(),before.getApplicantId()) || task.getStatus()==TaskStatus.CLOSED)
            throw ApiException.stateConflict("任务负责人或状态已变化");
        if (accept) approve(task,before,actor); else before.decide(TaskHandoverRequest.Status.REJECTED,actor,time.now());
        if (before.getNotificationId()!=null) notifications.resolveHandover(requestId,actor,accept);
    }
    private boolean eligibleTarget(long target, Integer departmentId) {
        return facts.findPerson(target).filter(TaskOrganizationFacts.Person::active)
                .filter(person -> java.util.Objects.equals(person.departmentId(), departmentId)).isPresent();
    }
    private void approve(Task task, TaskHandoverRequest request, long actor) {
        if (!eligibleTarget(request.getTargetResponsibleUserId(),task.getDepartmentId()))
            throw ApiException.stateConflict("交接目标已不符合资格");
        request.decide(TaskHandoverRequest.Status.APPROVED,actor,time.now());
        if (tasks.updateResponsibleIfCurrent(task.getId(),request.getApplicantId(),request.getTargetResponsibleUserId())!=1)
            throw ApiException.stateConflict("任务负责人已变化");
        versions.record(actor,AuditAction.TASK_HANDOVER_REVIEW,task.getId(),null);
        factCorrection.taskWritten(task.getId(), actor);
    }
}




