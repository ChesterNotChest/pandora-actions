package com.pandora.server.repositories;

import com.pandora.server.schema.TaskVersion;
import jakarta.persistence.EntityManager;
import jakarta.persistence.LockModeType;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

/**
 * task_version 的窄仓储：只追加、只读、最近版本可锁；不暴露更新/保存/删除。
 */
@Repository
public class TaskVersionRepository {

    private final EntityManager em;

    public TaskVersionRepository(EntityManager em) {
        this.em = em;
    }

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
