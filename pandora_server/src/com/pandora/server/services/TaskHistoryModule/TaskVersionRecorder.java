package com.pandora.server.services.TaskHistoryModule;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.shared.BusinessTime;


import com.pandora.server.services.*;
import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskHistoryRepository.TaskVersionRepository;
import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskVersion;
import com.pandora.server.repositories.shared.PersistenceContextRepository;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.*;
import com.pandora.server.requests.TaskHistoryDtos;

@Component
public class TaskVersionRecorder {
    private static final JsonMapper JSON = JsonMapper.builder().build();
    private final PersistenceContextRepository persistence;
    private final BusinessTime time;
    private final AuditActorFactsPort actors;
    private final TaskRepository tasks;
    private final TaskVersionRepository versions;
    private final TaskWriteDepartmentLock writeLock;
    public TaskVersionRecorder(PersistenceContextRepository persistence, BusinessTime time,
                               AuditActorFactsPort actors, TaskRepository tasks,
                               TaskVersionRepository versions, TaskWriteDepartmentLock writeLock) {
        this.persistence=persistence; this.time=time; this.actors=actors; this.tasks=tasks;
        this.versions=versions; this.writeLock=writeLock;
    }
    public TaskHistorySnapshot snapshot(long taskId) {
        Task task = tasks.findById(taskId).orElseThrow(BusinessException::notFound);
        return snapshot(task, false);
    }
    public TaskHistorySnapshot lockedSnapshot(long taskId) {
        if (!writeLock.tryLockTaskForWrite(taskId)) throw BusinessException.notFound();
        Task task = tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
        return snapshot(task, true);
    }
    private TaskHistorySnapshot snapshot(Task task,boolean lock) {
        // 关系使用当前读并加行锁，不把锁前建立的 REPEATABLE READ 快照写成新版本；
        // 锁由 JPA 按方言生成，避免把 MySQL 的 FOR UPDATE 方言硬编码进 SQL。
        // 只锁任务/关系行，人员及标签显示名不加锁，避免倒置用户→标签→任务锁序。
        var personIds = versions.snapshotAssigneeIds(task.getId(), lock);
        Set<Long> namedIds = new HashSet<>(personIds); namedIds.add(task.getCreatorId());
        Map<Long,String> names = versions.snapshotPersonNames(namedIds);
        var people = personIds.stream().map(id -> new TaskHistoryPerson(id, names.get(id))).toList();
        var tagIds = versions.snapshotTagIds(task.getId(), lock);
        Map<Long,TaskHistoryTag> tagsById = versions.snapshotTags(tagIds);
        List<TaskHistoryTag> tags=tagIds.stream().filter(tagsById::containsKey).map(tagsById::get).toList();
        return new TaskHistorySnapshot(task.getName(),task.getDetail(),task.getStartTime().toString(),task.getEndTime().toString(),
                task.isAllDay(),task.getStatus().name(),task.getCompletedTime()==null?null:task.getCompletedTime().toString(),
                task.getCreatorId(),names.get(task.getCreatorId()),task.getCreatedTime().toString(),
                task.getDepartmentId(),task.getResponsibleUserId(),true,people,tags);
    }
    public String encode(TaskHistorySnapshot snapshot) { return JSON.writeValueAsString(snapshot); }
    public TaskHistorySnapshot decode(String text) { return JSON.readValue(text,TaskHistorySnapshot.class); }
    public String token(TaskHistorySnapshot snapshot) {
        return hash(encode(snapshot));
    }
    public String token(TaskHistorySnapshot snapshot,long latestVersion) {
        return hash(encode(snapshot)+"#"+latestVersion);
    }
    private String hash(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch(java.security.NoSuchAlgorithmException e) { throw new IllegalStateException(e); }
    }
    /** 调用者处于业务写事务，flush 后在任务行锁内决定版本，绝不参与失败事务。 */
    public long record(long actorId, AuditAction action, long taskId, Long sourceVersion) {
        persistence.flush();
        if (!writeLock.tryLockTaskForWrite(taskId)) throw BusinessException.notFound();
        Task current = tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
        var value=snapshot(current,true);
        String hash=token(value);
        TaskVersion last=versions.findLatestForUpdate(taskId).orElse(null);
        long version=1;
        String summary=action==AuditAction.TASK_CREATE ? "创建任务" : "开始记录任务版本";
        if(last!=null) {
            if(sourceVersion==null && hash.equals(last.getContentHash())) return last.getId();
            version=last.getVersionNo()+1;
            summary=changes(decode(last.getSnapshotJson()),value);
        }
        if(sourceVersion!=null) summary="恢复历史版本";
        var actor=actors.find(actorId).orElseThrow(() -> new IllegalStateException("版本操作者不存在"));
        TaskVersion saved=versions.append(new TaskVersion(taskId,version,time.now(),actorId,
                actor.name(),action.name(),sourceVersion,summary,encode(value),hash));
        return saved.getId();
    }
    private static String changes(TaskHistorySnapshot a,TaskHistorySnapshot b) {
        List<String> fields=new ArrayList<>();
        if(!Objects.equals(a.name(),b.name())) fields.add("名称");
        if(!Objects.equals(a.detail(),b.detail())) fields.add("详情");
        if(!Objects.equals(a.startTime(),b.startTime()) || !Objects.equals(a.endTime(),b.endTime()) || a.allDay()!=b.allDay()) fields.add("时间");
        if(!Objects.equals(a.status(),b.status())) fields.add("状态");
        if(!Objects.equals(a.departmentId(),b.departmentId())) fields.add("所属部门");
        if(!Objects.equals(a.responsibleUserId(),b.responsibleUserId())) fields.add("负责人");
        if(!a.assignees().equals(b.assignees())) fields.add("关联人");
        if(!a.tags().equals(b.tags())) fields.add("标签");
        return fields.isEmpty()?"更新任务快照":"修改"+String.join("、",fields);
    }
}
