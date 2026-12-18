package com.pandora.server.services.TaskHistoryModule;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewReopener;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;


import com.pandora.server.services.*;
import com.pandora.server.services.TaskModule.TaskOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;

import com.pandora.server.services.TaskHistoryModule.TaskVersionRecorder;

import com.pandora.server.services.TaskHistoryModule.TaskRestoreContext;





import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.schema.*;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.repositories.shared.PersistenceContextRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.*;
import com.pandora.server.requests.TaskHistoryDtos;
import com.pandora.server.schema.Tag;

@Component
public class TaskHistoryOperations {
    private final TaskUserRepository taskRelations;
    private final TaskVersionRecorder versions;
    private final TaskVersionRepository versionRows;
    private final TaskRepository tasks;
    private final TaskOperations taskService;
    private final TaskUserOperations people;
    private final TagService tagService;
    private final TagRepository tags;
    private final TaskReviewReopener review;
    private final AdminAuditRecorder audit;
    private final PersistenceContextRepository persistence;
    private final BusinessTime time;
    private final TaskPermission permission;
    private final TaskOrganizationFacts organization;
    private final TaskWriteDepartmentLock writeLock;
    public TaskHistoryOperations(TaskUserRepository taskRelations, TaskVersionRecorder versions,
            TaskVersionRepository versionRows, TaskRepository tasks,
            TaskOperations taskService, TaskUserOperations people, TagService tagService, TagRepository tags,
            TaskReviewReopener review, AdminAuditRecorder audit, PersistenceContextRepository persistence, BusinessTime time,
            TaskPermission permission, TaskOrganizationFacts organization,
            TaskWriteDepartmentLock writeLock) {
        this.taskRelations=taskRelations; this.versions=versions; this.versionRows=versionRows; this.tasks=tasks; this.taskService=taskService;
        this.people=people; this.tagService=tagService; this.tags=tags; this.review=review; this.audit=audit; this.persistence=persistence; this.time=time;
        this.permission=permission; this.organization=organization; this.writeLock=writeLock;
    }
    private void administrator(UserFact actor) {
        if (actor == null || actor.role() != Role.ADMIN) throw BusinessException.forbidden();
        var current = organization.findPerson(actor.id())
                .filter(TaskOrganizationFacts.Person::active).orElse(null);
        if (current == null || current.role() != Role.ADMIN) {
            throw BusinessException.forbidden();
        }
    }
    public PageResult<TaskHistoryTask> tasks(UserFact actor,String keyword,int page,int size) {
        administrator(actor); Paging.requireSafeOffset(page,size);
        String query=keyword==null?"":keyword.strip();
        if(query.length()>200) throw BusinessException.invalid("keyword","关键词不超过200字符");
        String normalized = query.isEmpty() ? null : query;
        var found = tasks.findHistoryTaskRows(normalized,
                org.springframework.data.domain.PageRequest.of(page, size));
        List<TaskHistoryTask> rows = found.getContent().stream()
                .map(row -> historyTask(row.id(), row.name(), row.status().name()))
                .toList();
        return PageResult.of(rows, page, size, found.getTotalElements());
    }
    private TaskHistoryTask historyTask(long id, String name, String status) {
        long count = versionRows.countByTaskId(id);
        TaskVersion latest = versionRows.findLatest(id).orElse(null);
        return new TaskHistoryTask(id, name, status, count,
                latest == null ? null : latest.getRecordedAt().toString(),
                latest == null ? null : latest.getActorName());
    }
    private static TaskHistoryVersion version(TaskVersion v) {
        return new TaskHistoryVersion(v.getId(), v.getTaskId(), v.getVersionNo(),
                v.getRecordedAt().toString(), v.getActorUserId(), v.getActorName(),
                v.getActionCode(), v.getSourceVersionId(), v.getChangeSummary());
    }
    public PageResult<TaskHistoryVersion> versions(UserFact actor,long taskId,int page,int size) {
        administrator(actor); Paging.requireValid(page,size);
        // 普通历史入口必须先走普通 Task getter；归档任务在这里就是不存在。
        tasks.findById(taskId).orElseThrow(BusinessException::notFound);
        versions.snapshot(taskId);
        long total=versionRows.countByTaskId(taskId);
        var rows=versionRows.findPage(taskId, (long)page*size, size).stream()
                .map(TaskHistoryOperations::version).toList();
        return PageResult.of(rows,page,size,total);
    }
    public TaskHistoryDetail detail(UserFact actor,long taskId,long versionId) {
        administrator(actor);
        Task currentTask = tasks.findById(taskId).orElseThrow(BusinessException::notFound);
        TaskVersion row=versionRows.findByIdAndTaskId(versionId, taskId)
                .orElseThrow(BusinessException::notFound);
        var current=versions.snapshot(taskId);
        TaskVersion latestRow=versionRows.findLatest(taskId).orElseThrow(BusinessException::notFound);
        long latest=latestRow.getId();
        boolean editable = currentTask.getStatus() != TaskStatus.CLOSED
                && currentTask.getStatus() != TaskStatus.TO_BE_CLOSED
                && permission.isCurrentResponsible(actor.id(), currentTask);
        return new TaskHistoryDetail(version(row),versions.decode(row.getSnapshotJson()),
                versions.token(current,latest),latest,latest!=versionId && editable);
    }

    /** 管理员归档任务历史列表；只通过归档投影确认范围，不进入普通详情/恢复。 */
    public PageResult<TaskHistoryTask> archivedTasks(UserFact actor,String keyword,int page,int size) {
        administrator(actor); Paging.requireSafeOffset(page,size);
        String query=keyword==null?"":keyword.strip();
        if(query.length()>200) throw BusinessException.invalid("keyword","关键词不超过200字符");
        String pattern="%"+query.replace("!","!!").replace("%","!%").replace("_","!_")+"%";
        var archived = tasks.findArchivedSnapshots(pattern, query,
                org.springframework.data.domain.PageRequest.of(page, size));
        List<TaskHistoryTask> rows = archived.getContent().stream()
                .map(task -> historyTask(task.id(), task.name(), task.status().name()))
                .toList();
        return PageResult.of(rows,page,size,archived.getTotalElements());
    }

    /** 管理员归档历史版本；先经归档投影确认任务确已归档且只读。 */
    public PageResult<TaskHistoryVersion> archivedVersions(UserFact actor,long taskId,int page,int size) {
        administrator(actor); Paging.requireValid(page,size);
        tasks.findArchivedSnapshotById(taskId).orElseThrow(BusinessException::notFound);
        long total=versionRows.countByTaskId(taskId);
        var rows=versionRows.findPage(taskId,(long)page*size,size).stream()
                .map(TaskHistoryOperations::version).toList();
        return PageResult.of(rows,page,size,total);
    }

    /** 管理员归档历史详情；canRestore 永远 false，不暴露普通恢复入口。 */
    public TaskHistoryDetail archivedDetail(UserFact actor,long taskId,long versionId) {
        administrator(actor);
        tasks.findArchivedSnapshotById(taskId).orElseThrow(BusinessException::notFound);
        TaskVersion row=versionRows.findByIdAndTaskId(versionId, taskId)
                .orElseThrow(BusinessException::notFound);
        TaskVersion latestRow=versionRows.findLatest(taskId).orElseThrow(BusinessException::notFound);
        long latest=latestRow.getId();
        var snapshot=versions.decode(row.getSnapshotJson());
        return new TaskHistoryDetail(version(row),snapshot,versions.token(snapshot,latest),latest,false);
    }
    public TaskHistoryDetail restore(UserFact actor,long taskId,TaskHistoryRestoreRequest request) {
        AuditEvent failure=AuditEvent.failure(actor.id(),AuditAction.TASK_RESTORE,taskId,AuditSnapshot.empty());
        try {
            administrator(actor);
            if(request==null || request.versionId()==null || request.versionId()<=0) throw BusinessException.invalid("versionId","请选择有效的任务版本");
            if(request.expectedToken()==null || !request.expectedToken().matches("[a-f0-9]{64}")) throw BusinessException.invalid("expectedToken","请刷新版本详情后重试");
            var initial = tasks.findAccessSnapshotById(taskId).orElseThrow(BusinessException::notFound);
            if (!permission.isCurrentResponsible(actor.id(), initial.departmentId(),
                    initial.responsibleUserId())) {
                throw BusinessException.forbidden();
            }
            if (initial.status() == TaskStatus.CLOSED
                    || initial.status() == TaskStatus.TO_BE_CLOSED) {
                throw BusinessException.conflict();
            }
            // 来源身份在任何写入前验证，不能借另一个任务的版本恢复。
            var source=detail(actor,taskId,request.versionId());
            var old=source.snapshot();
            var prepared = writeLock.prepareTaskWrite(taskId, () -> {
                Set<Long> affected = new TreeSet<>();
                affected.add(actor.id());
                if (request.restoreAssignees()) {
                    affected.addAll(taskRelations.findUserIdsByTaskId(taskId));
                    old.assignees().forEach(p -> affected.add(p.id()));
                }
                return affected;
            });
            var observed=versions.snapshot(taskId);
            Set<Long> userLocks=new TreeSet<>();
            // 关联替换还会触及历史已移除关系，必须覆盖该任务全部关系端点。
            if(request.restoreAssignees()) {
                userLocks.addAll(taskRelations.findUserIdsByTaskId(taskId));
                old.assignees().forEach(p->userLocks.add(p.id()));
            }
            Set<Long> tagLocks=new TreeSet<>();
            if(request.restoreTags()) {
                observed.tags().forEach(t->tagLocks.add(t.id()));
                old.tags().forEach(t->tagLocks.add(t.id()));
                tags.findEnabledByIdsForUpdate(tagLocks);
            }
            // 清掉锁前读到的 Task 持久化上下文快照，锁后必须从数据库重新校验状态/负责人。
            persistence.clear();
            if (!writeLock.tryLockTaskForWrite(taskId)) throw BusinessException.notFound();
            Task lockedTask = tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
            writeLock.requireCurrentLocked(prepared, lockedTask);
            if (!permission.isCurrentResponsible(actor.id(), lockedTask)) {
                throw BusinessException.forbidden();
            }
            if (lockedTask.getStatus() == TaskStatus.CLOSED
                    || lockedTask.getStatus() == TaskStatus.TO_BE_CLOSED) {
                throw BusinessException.conflict();
            }
            persistence.flush();
            var before=versions.lockedSnapshot(taskId);
            failure=failure.withBefore(safe(before));
            long latest=versionRows.findLatestForUpdate(taskId).orElseThrow(BusinessException::notFound).getId();
            if(!versions.token(before,latest).equals(request.expectedToken())) throw new BusinessException("STATE_CONFLICT",409,"任务、版本或关联关系已变化，请刷新版本详情后重试");
            if(Set.of("CLOSED","TO_BE_CLOSED").contains(before.status())) throw new BusinessException("STATE_CONFLICT",409,"已完成或待验收任务不能恢复历史版本");
            if(source.latestVersionId()==request.versionId()) throw new BusinessException("STATE_CONFLICT",409,"当前已是该版本，无需恢复");
            if(request.restoreAssignees()) {
                var nowIds=taskRelations.findUserIdsByTaskId(taskId);
                if(!userLocks.containsAll(nowIds)) throw BusinessException.conflict();
                List<String> invalid=new ArrayList<>();
                for(var person:old.assignees()) {
                    if(!versionRows.enabledHistoricalPersonExists(person.id())) invalid.add(label(person.name(),person.id()));
                }
                if(!invalid.isEmpty()) throw invalid("restoreAssignees","历史关联人已失效："+String.join("、",invalid)+"。请取消恢复关联人后重试。");
            }
            if(request.restoreTags()) {
                if(!tagLocks.containsAll(before.tags().stream().map(TaskHistoryTag::id).toList())) throw BusinessException.conflict();
                Set<Long> enabled=new HashSet<>(tags.findEnabledByIds(tagLocks).stream().map(Tag::getId).toList());
                List<String> invalid=old.tags().stream().filter(t->!enabled.contains(t.id())).map(t->label(t.name(),t.id())).toList();
                if(!invalid.isEmpty()) throw invalid("restoreTags","历史标签已失效："+String.join("、",invalid)+"。请取消恢复标签后重试。");
            }
            boolean changed=!Objects.equals(before.name(),old.name()) || !Objects.equals(before.detail(),old.detail())
                    || !Objects.equals(before.startTime(),old.startTime()) || !Objects.equals(before.endTime(),old.endTime()) || before.allDay()!=old.allDay()
                    || (request.restoreAssignees() && !ids(before.assignees()).equals(ids(old.assignees())))
                    || (request.restoreTags() && !tagIds(before.tags()).equals(tagIds(old.tags())));
            try(var ignored=TaskRestoreContext.open()) {
                taskService.edit(actor.id(),taskId,new TaskEditRequest(old.name(),old.detail(),OffsetDateTime.parse(old.startTime()),OffsetDateTime.parse(old.endTime()),old.allDay()));
                // 普通全天编辑保留当前隐藏时分；版本恢复需要还原版本内原始时刻。
                if(old.allDay()) {
                    if (!writeLock.tryLockTaskForWrite(taskId)) throw BusinessException.notFound();
                    Task task=tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
                    task.edit(old.name(),old.detail(),Instant.parse(old.startTime()),Instant.parse(old.endTime()),true);
                    task.applyEffectiveEndTime(time.effectiveEnd(Instant.parse(old.endTime()),true)); tasks.save(task); persistence.flush();
                }
                if(request.restoreAssignees()) taskService.replaceAssignees(actor.id(),taskId,old.assignees().stream().map(TaskHistoryPerson::id).toList());
                if(request.restoreTags()) {
                    List<Long> desired=tagIds(old.tags()), current=tagIds(before.tags());
                    if(!desired.equals(current)) {
                        // Reapply in historical selection order, including same-set reordering.
                        // Existing tag locks and TaskRestoreContext preserve atomicity and one audit/version.
                        for(long id:current) tagService.mark(actor,TargetType.TASK,taskId,id,false);
                        for(long id:desired) tagService.mark(actor,TargetType.TASK,taskId,id,true);
                    }
                }
                if(changed) review.afterRestore(taskId,actor.id());
                long created=versions.record(actor.id(),AuditAction.TASK_RESTORE,taskId,request.versionId());
                var after=versions.snapshot(taskId);
                audit.record(actor.id(),AuditAction.TASK_RESTORE,taskId,safe(before),safe(after)
                        .put("sourceVersionId",request.versionId()).put("newVersionId",created)
                        .put("restoreAssignees",request.restoreAssignees()).put("restoreTags",request.restoreTags()));
                return detail(actor,taskId,created);
            }
        } catch(RuntimeException ex) { audit.failure(failure,ex); throw ex; }
    }
    private static BusinessException invalid(String field,String text) { return new BusinessException("VALIDATION_FAILED",400,text,Map.of(field,text)); }
    private static String label(String name,long id) { return (name==null?"人员/标签":name)+" (#"+id+")"; }
    private static Set<Long> ids(List<TaskHistoryPerson> people) { return new TreeSet<>(people.stream().map(TaskHistoryPerson::id).toList()); }
    private static List<Long> tagIds(List<TaskHistoryTag> tags) { return tags.stream().map(TaskHistoryTag::id).toList(); }
    private static AuditSnapshot safe(TaskHistorySnapshot value) {
        return AuditSnapshot.of("name",value.name()).put("status",value.status()).put("startTime",value.startTime()).put("endTime",value.endTime())
                .put("allDay",value.allDay()).put("assigneeCount",value.assignees().size()).put("tagCount",value.tags().size());
    }
}
