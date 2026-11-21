package com.pandora.server.services;

import com.pandora.server.ports.AuditActorFactsPort;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.TaskHistoryDtos.*;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Task;
import jakarta.persistence.EntityManager;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;
import tools.jackson.databind.json.JsonMapper;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.util.*;

@Component
public class TaskVersionRecorder {
    private static final JsonMapper JSON = JsonMapper.builder().build();
    private final JdbcTemplate jdbc;
    private final EntityManager em;
    private final BusinessTime time;
    private final AuditActorFactsPort actors;
    private final TaskRepository tasks;
    public TaskVersionRecorder(JdbcTemplate jdbc, EntityManager em, BusinessTime time,
                               AuditActorFactsPort actors, TaskRepository tasks) {
        this.jdbc=jdbc; this.em=em; this.time=time; this.actors=actors; this.tasks=tasks;
    }
    static String instant(ResultSet rs, String column) throws SQLException {
        Timestamp value=rs.getTimestamp(column);
        return value==null ? null : value.toInstant().toString();
    }
    public TaskHistorySnapshot snapshot(long taskId) {
        Task task = tasks.findById(taskId).orElseThrow(BusinessException::notFound);
        return snapshot(task, false);
    }
    public TaskHistorySnapshot lockedSnapshot(long taskId) {
        Task task = tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
        return snapshot(task, true);
    }
    private TaskHistorySnapshot snapshot(Task task,boolean lock) {
        String locking=lock?" for update":"";
        // 关系使用当前读，不把锁前建立的 REPEATABLE READ 快照写成新版本；
        // 只锁任务/关系行，人员及标签显示名不加锁，避免倒置用户→标签→任务锁序。
        var personIds=jdbc.queryForList("select user_id from task_user where task_id=? and disabled=false order by user_id"+locking,Long.class,task.getId());
        Set<Long> namedIds=new HashSet<>(personIds); namedIds.add(task.getCreatorId());
        Map<Long,String> names=new HashMap<>();
        jdbc.query("select user_id,real_name from app_user where user_id in ("+placeholders(namedIds.size())+")",
                (org.springframework.jdbc.core.RowCallbackHandler)rs->names.put(rs.getLong(1),rs.getString(2)),namedIds.toArray());
        var people=personIds.stream().map(id->new TaskHistoryPerson(id,names.get(id))).toList();
        var tagIds=jdbc.queryForList("select tag_id from tag_target where target_type='TASK' and target_id=? and disabled=false order by selection_order,id"+locking,Long.class,task.getId());
        Map<Long,TaskHistoryTag> tagsById=new HashMap<>();
        if(!tagIds.isEmpty()) {
            for(var tag:jdbc.query("select tag_id,content,color_tag_HEX from tag where disabled=false and tag_id in ("+placeholders(tagIds.size())+")",
                    (rs,n) -> new TaskHistoryTag(rs.getLong(1),rs.getString(2),rs.getString(3)),tagIds.toArray())) {
                tagsById.put(tag.id(),tag);
            }
        }
        List<TaskHistoryTag> tags=tagIds.stream().filter(tagsById::containsKey).map(tagsById::get).toList();
        return new TaskHistorySnapshot(task.getName(),task.getDetail(),task.getStartTime().toString(),task.getEndTime().toString(),
                task.isAllDay(),task.getStatus().name(),task.getCompletedTime()==null?null:task.getCompletedTime().toString(),
                task.getCreatorId(),names.get(task.getCreatorId()),task.getCreatedTime().toString(),
                task.getDepartmentId(),task.getResponsibleUserId(),true,people,tags);
    }
    private static String placeholders(int size) { return String.join(",",Collections.nCopies(size,"?")); }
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
        em.flush();
        Task current = tasks.findByIdForUpdate(taskId).orElseThrow(BusinessException::notFound);
        var value=snapshot(current,true);
        String hash=token(value);
        var last=jdbc.queryForList("select id,version_no,content_hash,snapshot_json from task_version where task_id=? order by version_no desc limit 1 for update",taskId);
        long version=1;
        String summary=action==AuditAction.TASK_CREATE ? "创建任务" : "开始记录任务版本";
        if(!last.isEmpty()) {
            var row=last.get(0);
            if(sourceVersion==null && hash.equals(row.get("content_hash"))) return ((Number)row.get("id")).longValue();
            version=((Number)row.get("version_no")).longValue()+1;
            summary=changes(decode((String)row.get("snapshot_json")),value);
        }
        if(sourceVersion!=null) summary="恢复历史版本";
        var actor=actors.find(actorId).orElseThrow(() -> new IllegalStateException("版本操作者不存在"));
        jdbc.update("insert into task_version(task_id,version_no,recorded_at,actor_user_id,actor_name,action_code,source_version_id,change_summary,snapshot_json,content_hash) values(?,?,?,?,?,?,?,?,?,?)",
                taskId,version,Timestamp.from(time.now()),actorId,actor.name(),action.name(),sourceVersion,summary,encode(value),hash);
        return jdbc.queryForObject("select id from task_version where task_id=? and version_no=?",Long.class,taskId,version);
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
