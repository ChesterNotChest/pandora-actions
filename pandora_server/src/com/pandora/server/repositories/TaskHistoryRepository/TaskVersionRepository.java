package com.pandora.server.repositories.TaskHistoryRepository;

import com.pandora.server.schema.TaskVersion;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.requests.TaskHistoryDtos.TaskHistoryTag;
import org.springframework.jdbc.core.JdbcTemplate;
import java.util.Map;
import java.util.HashMap;
import java.util.Collection;
import java.util.Collections;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import com.pandora.server.requests.TaskHistoryDtos;

/**
 * task_version 的窄仓储：只追加、只读、最近版本可锁；不暴露更新/保存/删除。
 */
@Repository
public class TaskVersionRepository {

    private final EntityManager em;

    private final JdbcTemplate jdbc;

    public TaskVersionRepository(EntityManager em, JdbcTemplate jdbc) {
        this.em = em;
        this.jdbc = jdbc;
    }

    public List<Long> snapshotAssigneeIds(long taskId, boolean lock) {
        var query = em.createQuery("select tu from TaskUser tu where tu.taskId=:taskId and tu.disabled=false order by tu.userId", TaskUser.class)
                .setParameter("taskId", taskId);
        if (lock) query.setLockMode(LockModeType.PESSIMISTIC_WRITE);
        return query.getResultList().stream().map(TaskUser::getUserId).toList();
    }

    public List<Long> snapshotTagIds(long taskId, boolean lock) {
        var query = em.createQuery("select r from TagTarget r where r.targetType=:type "
                + "and r.targetId=:id and r.disabled=false order by r.selectionOrder,r.id", TagTarget.class)
                .setParameter("type", TargetType.TASK).setParameter("id", taskId);
        if (lock) query.setLockMode(LockModeType.PESSIMISTIC_WRITE);
        return query.getResultList().stream().map(TagTarget::getTagId).toList();
    }

    public Map<Long, String> snapshotPersonNames(Collection<Long> ids) {
        Map<Long, String> names = new HashMap<>();
        if (!ids.isEmpty()) jdbc.query("select user_id,real_name from app_user where user_id in (" + placeholders(ids.size()) + ")",
                (org.springframework.jdbc.core.RowCallbackHandler) rs -> names.put(rs.getLong(1), rs.getString(2)), ids.toArray());
        return names;
    }

    public Map<Long, TaskHistoryTag> snapshotTags(Collection<Long> ids) {
        Map<Long, TaskHistoryTag> tags = new HashMap<>();
        if (!ids.isEmpty()) {
            for (var tag : jdbc.query("select tag_id,content,color_tag_HEX from tag where disabled=false and tag_id in (" + placeholders(ids.size()) + ")",
                    (rs, n) -> new TaskHistoryTag(rs.getLong(1), rs.getString(2), rs.getString(3)), ids.toArray())) {
                tags.put(tag.id(), tag);
            }
        }
        return tags;
    }

    public boolean enabledHistoricalPersonExists(long id) {
        Integer count = jdbc.queryForObject("select count(*) from app_user where user_id=? and status='ENABLED'", Integer.class, id);
        return count != null && count != 0;
    }

    private static String placeholders(int size) { return String.join(",", Collections.nCopies(size, "?")); }


    public TaskVersion append(TaskVersion version) {
        em.persist(version);
        em.flush();
        return version;
    }

    public Optional<TaskVersion> findByIdAndTaskId(long versionId, long taskId) {
        return em.createQuery("select v from TaskVersion v where v.id=:versionId and v.taskId=:taskId",
                        TaskVersion.class)
                .setParameter("versionId", versionId)
                .setParameter("taskId", taskId)
                .getResultStream()
                .findFirst();
    }

    /**
     * 版本页读取；offset 使用 long，避免大页码乘积在 JPA int 分页边界截断。
     * MySQL/SQLite 均支持参数化 LIMIT/OFFSET。
     */
    public List<TaskVersion> findPage(long taskId, long offset, int limit) {
        if (offset < 0) {
            throw new IllegalArgumentException("offset must be non-negative");
        }
        return em.createNativeQuery("select * from task_version where task_id=? "
                        + "order by version_no desc limit ? offset ?", TaskVersion.class)
                .setParameter(1, taskId)
                .setParameter(2, limit)
                .setParameter(3, offset)
                .getResultList();
    }

    public long countByTaskId(long taskId) {
        return em.createQuery("select count(v) from TaskVersion v where v.taskId=:taskId", Long.class)
                .setParameter("taskId", taskId)
                .getSingleResult();
    }

    public Optional<TaskVersion> findLatest(long taskId) {
        return em.createQuery("select v from TaskVersion v where v.taskId=:taskId "
                        + "order by v.versionNo desc", TaskVersion.class)
                .setParameter("taskId", taskId)
                .setMaxResults(1)
                .getResultStream()
                .findFirst();
    }

    public Optional<TaskVersion> findLatestForUpdate(long taskId) {
        return em.createQuery("select v from TaskVersion v where v.taskId=:taskId "
                        + "order by v.versionNo desc", TaskVersion.class)
                .setParameter("taskId", taskId)
                .setMaxResults(1)
                .setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultStream()
                .findFirst();
    }
}
