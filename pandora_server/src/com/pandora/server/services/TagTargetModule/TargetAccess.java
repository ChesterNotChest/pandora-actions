package com.pandora.server.services.TagTargetModule;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;



import com.pandora.server.services.*;



import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.schema.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import com.pandora.server.requests.TaskAccessSnapshot;

import java.util.ArrayList;
import java.util.Collection;
import java.util.EnumMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/** 附属评论/标记共享真实目标授权；写入在目标行锁内重新检查生命周期。 */
@Component
public class TargetAccess {
    private final JournalRepository journalRepository;
    private final TaskRepository taskRepository;
    private final TaskPermission tasks;
    private final JournalAccess journals;
    private final UserFactsPort users;
    private final BusinessDate dates;
    private final TaskWriteDepartmentLock writeLock;
    private final CustomerLiaisonRepository liaisons;
    private final CustomerOperations customers;
    private final TaskOrganizationFacts organizationFacts;

    /** 兼容仅使用 TASK/JOURNAL 的既有测试夹具；生产装配使用下方完整构造器。 */
    public TargetAccess(JournalRepository journalRepository, TaskRepository taskRepository,
                        TaskPermission tasks, JournalAccess journals, UserFactsPort users,
                        BusinessDate dates, TaskWriteDepartmentLock writeLock) {
        this(journalRepository, taskRepository, tasks, journals, users, dates, writeLock,
                null, null, null);
    }

    public TargetAccess(JournalRepository journalRepository, TaskRepository taskRepository,
                        TaskPermission tasks, JournalAccess journals, UserFactsPort users,
                        BusinessDate dates, TaskWriteDepartmentLock writeLock,
                        CustomerLiaisonRepository liaisons, CustomerOperations customers) {
        this(journalRepository, taskRepository, tasks, journals, users, dates, writeLock,
                liaisons, customers, null);
    }

    @Autowired
    public TargetAccess(JournalRepository journalRepository, TaskRepository taskRepository,
                        TaskPermission tasks, JournalAccess journals, UserFactsPort users,
                        BusinessDate dates, TaskWriteDepartmentLock writeLock,
                        CustomerLiaisonRepository liaisons, CustomerOperations customers,
                        TaskOrganizationFacts organizationFacts) {
        this.journalRepository = journalRepository;
        this.taskRepository = taskRepository;
        this.tasks = tasks;
        this.journals = journals;
        this.users = users;
        this.dates = dates;
        this.writeLock = writeLock;
        this.liaisons = liaisons;
        this.customers = customers;
        this.organizationFacts = organizationFacts;
    }

    public void require(PermissionEvaluator.UserFact actor, TargetType type, long id, boolean edit, boolean lock) {
        require(actor, type, id, edit, lock, null);
    }

    public void require(PermissionEvaluator.UserFact actor, TargetType type, long id, boolean edit,
                        boolean lock, TaskWriteDepartmentLock.PreparedTaskWrite prepared) {
        if (type == null || id <= 0) throw BusinessException.invalid("targetId", "请选择有效的任务或日志");
        if (type == TargetType.CUSTOMER_LIAISON) {
            throw BusinessException.invalid("targetType", "目标类型不支持");
        }
        if (type == TargetType.TASK) {
            com.pandora.server.requests.TaskAccessSnapshot task = taskSnapshot(id, lock, prepared);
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
            Journal journal = journalRepository.findForTargetAccess(id, lock);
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
        if (type == TargetType.CUSTOMER_LIAISON) {
            if (liaisons == null || customers == null) return false;
            return liaisons.findById(id)
                    .map(liaison -> customers.canView(actor, liaison.getCustomerId()))
                    .orElse(false);
        }
        Journal journal = journalRepository.findForTargetAccess(id, false);
        return journal != null && !journal.isDisabled() && users.findFresh(journal.getCreatorId())
                .map(owner -> journals.can(actor, owner, PermissionOperation.view)).orElse(false);
    }
    public boolean canEdit(PermissionEvaluator.UserFact actor, TargetType type, long id) {
        // View access is checked by the caller. Denial here is data, not an exception
        // escaping a transactional permission service and marking the read rollback-only.
        if (type == TargetType.CUSTOMER_LIAISON) {
            throw BusinessException.invalid("targetType", "目标类型不支持");
        }
        if (type == TargetType.TASK) {
            com.pandora.server.requests.TaskAccessSnapshot task = taskSnapshot(id, false);
            if (task == null) throw BusinessException.notFound();
            return task.status() != TaskStatus.CLOSED
                    && task.status() != TaskStatus.TO_BE_CLOSED
                    && tasks.isCurrentResponsible(actor.id(), task.departmentId(),
                            task.responsibleUserId());
        }
        Journal journal = journalRepository.findForTargetAccess(id, false);
        if (journal == null || journal.isDisabled()) throw BusinessException.notFound();
        return JournalAccess.isEditable(journal.getCreatedAt(), dates.now()) && journals.can(actor,
                users.find(journal.getCreatorId()).orElseThrow(BusinessException::notFound),
                PermissionOperation.edit);
    }
    private com.pandora.server.requests.TaskAccessSnapshot taskSnapshot(long id, boolean lock) {
        return taskSnapshot(id, lock, null);
    }

    private com.pandora.server.requests.TaskAccessSnapshot taskSnapshot(long id, boolean lock,
                                                                        TaskWriteDepartmentLock.PreparedTaskWrite prepared) {
        if (!lock) return taskRepository.findAccessSnapshotById(id).orElse(null);
        writeLock.lockTaskForWrite(id);
        com.pandora.server.requests.TaskAccessSnapshot current =
                taskRepository.findAccessSnapshotByIdForUpdate(id).orElse(null);
        if (current != null && prepared != null) {
            writeLock.requireCurrentLocked(prepared, current);
        }
        return current;
    }

    public record TargetViewBatch(Map<TargetType, Map<Long, Boolean>> visibility,
                                  Map<Long, Task> tasks,
                                  Map<Long, List<Long>> taskActiveAssigneeIds,
                                  Map<Long, Optional<Long>> taskCurrentReviewers,
                                  Map<Long, Journal> journals,
                                  Map<Long, Liaison> liaisons,
                                  TaskOrganizationFacts.Snapshot organizationSnapshot) {
        public TargetViewBatch {
            Map<TargetType, Map<Long, Boolean>> copiedVisibility = new EnumMap<>(TargetType.class);
            visibility.forEach((type, values) -> copiedVisibility.put(type, Map.copyOf(values)));
            visibility = Map.copyOf(copiedVisibility);
            tasks = Map.copyOf(tasks);
            Map<Long, List<Long>> copiedAssignees = new LinkedHashMap<>();
            taskActiveAssigneeIds.forEach((id, users) -> copiedAssignees.put(id, List.copyOf(users)));
            taskActiveAssigneeIds = Map.copyOf(copiedAssignees);
            taskCurrentReviewers = Map.copyOf(taskCurrentReviewers);
            journals = Map.copyOf(journals);
            liaisons = Map.copyOf(liaisons);
        }

        public boolean canView(TargetType type, long targetId) {
            Map<Long, Boolean> values = visibility.get(type);
            return values != null && Boolean.TRUE.equals(values.get(targetId));
        }
    }

    public TargetViewBatch viewBatch(PermissionEvaluator.UserFact actor,
                                     Map<TargetType, Collection<Long>> idsByType) {
        return viewBatch(actor, idsByType, null, null, null);
    }

    public TargetViewBatch viewBatch(PermissionEvaluator.UserFact actor,
                                     Map<TargetType, Collection<Long>> idsByType,
                                     com.pandora.server.schema.PermissionCriterion customerViewCriterion,
                                     com.pandora.server.schema.PermissionCriterion taskViewCriterion) {
        return viewBatch(actor, idsByType, customerViewCriterion, taskViewCriterion, null);
    }

    public TargetViewBatch viewBatch(PermissionEvaluator.UserFact actor,
                                     Map<TargetType, Collection<Long>> idsByType,
                                     com.pandora.server.schema.PermissionCriterion customerViewCriterion,
                                     com.pandora.server.schema.PermissionCriterion taskViewCriterion,
                                     TaskOrganizationFacts.Snapshot existingSnapshot) {
        if (actor == null || idsByType == null || idsByType.isEmpty()) {
            return new TargetViewBatch(Map.of(), Map.of(), Map.of(), Map.of(),
                    Map.of(), Map.of(), existingSnapshot);
        }
        Map<TargetType, Map<Long, Boolean>> visibility = new EnumMap<>(TargetType.class);
        Map<Long, Task> taskRows = new LinkedHashMap<>();
        Map<Long, List<Long>> taskAssignees = new LinkedHashMap<>();
        Map<Long, Optional<Long>> taskReviewers = new LinkedHashMap<>();
        Map<Long, Journal> journalRows = new LinkedHashMap<>();
        Map<Long, Liaison> liaisonRows = new LinkedHashMap<>();
        TaskOrganizationFacts.Snapshot snapshot = existingSnapshot;
        Collection<Long> taskIds = idsByType.getOrDefault(TargetType.TASK, List.of());
        Collection<Long> journalIds = idsByType.getOrDefault(TargetType.JOURNAL, List.of());
        if ((!taskIds.isEmpty() || !journalIds.isEmpty())
                && snapshot == null && organizationFacts != null) {
            snapshot = organizationFacts.snapshot();
        }

        if (!taskIds.isEmpty()) {
            TaskPermission.TaskViewBatch batch = tasks.viewBatch(
                    actor.id(), taskIds, snapshot, taskViewCriterion);
            snapshot = batch.organizationSnapshot() != null
                    ? batch.organizationSnapshot() : snapshot;
            visibility.put(TargetType.TASK, batch.visibility());
            taskRows.putAll(batch.tasks());
            taskAssignees.putAll(batch.activeAssigneeIds());
            taskReviewers.putAll(batch.currentReviewers());
        }

        if (!journalIds.isEmpty()) {
            JournalAccess.JournalViewBatch batch = journals.viewBatch(actor, journalIds, snapshot);
            if (batch != null) {
                visibility.put(TargetType.JOURNAL, batch.visibility());
                journalRows.putAll(batch.journals());
            } else {
                Map<Long, Boolean> journalVisibility = new LinkedHashMap<>();
                for (Long id : journalIds) {
                    if (id == null) continue;
                    Journal journal = journalRepository.findForTargetAccess(id, false);
                    if (journal != null) journalRows.put(id, journal);
                    journalVisibility.put(id, canView(actor, TargetType.JOURNAL, id));
                }
                visibility.put(TargetType.JOURNAL, journalVisibility);
            }
        }

        Collection<Long> liaisonIds = idsByType.getOrDefault(TargetType.CUSTOMER_LIAISON, List.of());
        if (!liaisonIds.isEmpty()) {
            Map<Long, Boolean> liaisonVisibility = new LinkedHashMap<>();
            for (Long id : liaisonIds) if (id != null) liaisonVisibility.put(id, false);
            if (liaisons != null && customers != null) {
                List<Liaison> rows = liaisons.findByIdIn(liaisonIds);
                Set<Long> customerIds = new LinkedHashSet<>();
                for (Liaison liaison : rows) {
                    liaisonRows.put(liaison.getId(), liaison);
                    customerIds.add(liaison.getCustomerId());
                }
                Map<Long, Boolean> customerVisibility = customerViewCriterion != null
                        ? customers.canViewBatch(actor, customerIds, customerViewCriterion)
                        : customers.canViewBatch(actor, customerIds);
                for (Liaison liaison : rows) {
                    liaisonVisibility.put(liaison.getId(),
                            Boolean.TRUE.equals(customerVisibility.get(liaison.getCustomerId())));
                }
            }
            visibility.put(TargetType.CUSTOMER_LIAISON, liaisonVisibility);
        }

        return new TargetViewBatch(visibility, taskRows, taskAssignees, taskReviewers,
                journalRows, liaisonRows, snapshot);
    }

}
