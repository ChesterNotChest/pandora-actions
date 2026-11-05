package com.pandora.server.services;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.schema.*;
import jakarta.persistence.*;
import org.springframework.stereotype.Component;

/** 附属评论/标记共享真实目标授权；写入在目标行锁内重新检查生命周期。 */
@Component
public class TargetAccess {
    private final EntityManager em;
    private final TaskPermission tasks;
    private final JournalAccess journals;
    private final UserFactsPort users;
    private final BusinessDate dates;
    public TargetAccess(EntityManager em, TaskPermission tasks, JournalAccess journals,
                        UserFactsPort users, BusinessDate dates) {
        this.em = em; this.tasks = tasks; this.journals = journals; this.users = users; this.dates = dates;
    }
    public void require(PermissionEvaluator.UserFact actor, TargetType type, long id, boolean edit, boolean lock) {
        if (type == null || id <= 0) throw BusinessException.invalid("targetId", "请选择有效的任务或日志");
        if (type == TargetType.TASK) {
            Task task = load(Task.class, id, lock);
            if (task == null || task.isDisabled()) throw BusinessException.notFound();
            boolean allowed = edit ? tasks.canEdit(actor.id(), id, task.getCreatorId())
                    : tasks.canView(actor.id(), id, task.getCreatorId());
            if (!allowed) throw BusinessException.forbidden();
            if (edit && (task.getStatus() == TaskStatus.CLOSED || task.getStatus() == TaskStatus.TO_BE_CLOSED)) throw BusinessException.conflict();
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
            Task task = load(Task.class, id, false);
            return task != null && !task.isDisabled()
                    && tasks.canView(actor.id(), id, task.getCreatorId());
        }
        Journal journal = load(Journal.class, id, false);
        return journal != null && !journal.isDisabled() && users.findFresh(journal.getCreatorId())
                .map(owner -> journals.can(actor, owner, PermissionOperation.view)).orElse(false);
    }
    public boolean canEdit(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        // View access is checked by the caller. Denial here is data, not an exception
        // escaping a transactional permission service and marking the read rollback-only.
        if (type == TargetType.TASK) {
            Task task = load(Task.class, id, false);
            if (task == null || task.isDisabled()) throw BusinessException.notFound();
            return task.getStatus() != TaskStatus.CLOSED
                    && task.getStatus() != TaskStatus.TO_BE_CLOSED
                    && tasks.canEdit(actor.id(), id, task.getCreatorId());
        }
        Journal journal = load(Journal.class, id, false);
        if (journal == null || journal.isDisabled()) throw BusinessException.notFound();
        return JournalAccess.isEditable(journal.getCreatedAt(), dates.now()) && journals.can(actor,
                users.find(journal.getCreatorId()).orElseThrow(BusinessException::notFound),
                PermissionOperation.edit);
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
