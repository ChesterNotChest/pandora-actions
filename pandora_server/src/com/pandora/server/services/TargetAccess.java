package com.pandora.server.services;

import com.pandora.server.services.JournalModule.JournalAccess;

import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;

import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.schema.*;
import jakarta.persistence.*;
import org.springframework.stereotype.Component;

/** 附属评论/标记共享真实目标授权；写入在目标行锁内重新检查生命周期。 */
@Component
public class TargetAccess {
    private final EntityManager em;
    private final TaskRepository taskRepository;
    private final TaskPermission tasks;
    private final JournalAccess journals;
    private final UserFactsPort users;
    private final BusinessDate dates;
    private final TaskWriteDepartmentLock writeLock;
    public TargetAccess(EntityManager em, TaskRepository taskRepository, TaskPermission tasks,
                        JournalAccess journals, UserFactsPort users, BusinessDate dates,
                        TaskWriteDepartmentLock writeLock) {
        this.em = em;
        this.taskRepository = taskRepository;
        this.tasks = tasks;
        this.journals = journals;
        this.users = users;
        this.dates = dates;
        this.writeLock = writeLock;
    }
    public void require(PermissionEvaluator.UserFact actor, TargetType type, long id, boolean edit, boolean lock) {
        if (type == null || id <= 0) throw BusinessException.invalid("targetId", "请选择有效的任务或日志");
        if (type == TargetType.TASK) {
            com.pandora.server.requests.TaskAccessSnapshot task = taskSnapshot(id, lock);
            if (task == null) throw BusinessException.notFound();
            if (edit) {
                if (!tasks.isCurrentResponsible(actor.id(), task.departmentId(),
                        task.responsibleUserId())) {
                    throw BusinessException.forbidden();
                }
                if (task.status() == TaskStatus.CLOSED || task.status() == TaskStatus.TO_BE_CLOSED) {
                    throw BusinessException.conflict();
                }
            } else if (!tasks.canView(actor.id(), task.id(), task.departmentId(),
                    task.responsibleUserId())) {
                throw BusinessException.forbidden();
            }
        } else {
            Journal journal = load(Journal.class, id, lock);
            if (journal == null || journal.isDisabled()) throw BusinessException.notFound();
            journals.require(actor, users.find(journal.getCreatorId()).orElseThrow(BusinessException::notFound),
                    edit ? PermissionOperation.edit : PermissionOperation.view);
            if (edit && !JournalAccess.isEditable(journal.getCreatedAt(), dates.now())) {
                throw BusinessException.conflict();
            }
        }
    }
    /** Shared read projection for notification delivery/redaction; denial is data, not a thrown error. */
    public boolean canView(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        if (actor == null || type == null || id <= 0) return false;
        if (type == TargetType.TASK) {
            com.pandora.server.requests.TaskAccessSnapshot task = taskSnapshot(id, false);
            return task != null && tasks.canView(actor.id(), task.id(),
                    task.departmentId(), task.responsibleUserId());
        }
        Journal journal = load(Journal.class, id, false);
        return journal != null && !journal.isDisabled() && users.findFresh(journal.getCreatorId())
                .map(owner -> journals.can(actor, owner, PermissionOperation.view)).orElse(false);
    }
    public boolean canEdit(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        // View access is checked by the caller. Denial here is data, not an exception
        // escaping a transactional permission service and marking the read rollback-only.
        if (type == TargetType.TASK) {
            com.pandora.server.requests.TaskAccessSnapshot task = taskSnapshot(id, false);
            if (task == null) throw BusinessException.notFound();
            return task.status() != TaskStatus.CLOSED
                    && task.status() != TaskStatus.TO_BE_CLOSED
                    && tasks.isCurrentResponsible(actor.id(), task.departmentId(),
                            task.responsibleUserId());
        }
        Journal journal = load(Journal.class, id, false);
        if (journal == null || journal.isDisabled()) throw BusinessException.notFound();
        return JournalAccess.isEditable(journal.getCreatedAt(), dates.now()) && journals.can(actor,
                users.find(journal.getCreatorId()).orElseThrow(BusinessException::notFound),
                PermissionOperation.edit);
    }
    private com.pandora.server.requests.TaskAccessSnapshot taskSnapshot(long id, boolean lock) {
        if (!lock) return taskRepository.findAccessSnapshotById(id).orElse(null);
        writeLock.lockTaskForWrite(id);
        return taskRepository.findAccessSnapshotByIdForUpdate(id).orElse(null);
    }

    private <T> T load(Class<T> type, long id, boolean lock) {
        if (!lock) return em.find(type, id);
        // refresh 在已有锁时可能被 Hibernate 优化为普通快照读。
        // 脱离后重新执行锁定查询，避免复用此前缓存的实体状态。
        T result = locked(type, id);
        if (result != null) em.detach(result);
        return locked(type, id);
    }
    private <T> T locked(Class<T> type, long id) {
        return em.createQuery("select e from " + type.getSimpleName() + " e where e.id=:id", type)
                .setParameter("id", id).setLockMode(LockModeType.PESSIMISTIC_WRITE)
                .getResultStream().findFirst().orElse(null);
    }
}
