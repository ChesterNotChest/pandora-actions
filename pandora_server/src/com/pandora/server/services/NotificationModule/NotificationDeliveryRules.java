package com.pandora.server.services.NotificationModule;

import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.CommentRepository.CommentRepository;
import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.schema.Comment;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Liaison;
import com.pandora.server.repositories.TaskRepository.TaskHandoverRepository;
import com.pandora.server.schema.Notification;
import com.pandora.server.schema.NotificationEventType;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskHandoverRequest;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;

/**
 * 通知收件资格的唯一派生点：读取过滤与修正补齐共用同一判定，杜绝两套口径。
 *
 * <p>两步判定（先权限后细筛）：
 * <ol>
 *   <li>纯资源权限判断——收件人当前在职且可查看目标（经 {@link TargetAccess}，
 *       覆盖任务/日志停用与归档，仅普通资源权限，无归档专用放行）。</li>
 *   <li>按事件类型细筛候选——请求只取当前唯一审核人（B 的
 *       {@link TaskReviewerResolver}，本组件不另写审核树）；结果取当前任务负责人
 *       与有效关联人；任务评论取当前负责人、有效关联人与历史评论者；日志评论取
 *       日志创建人与历史评论者。新增关联与历史内容更新的时点候选不可重算，
 *       以本人未删除收件关系本身为历史候选凭据。</li>
 * </ol>
 *
 * <p>最终资格还须同时核验本人未删除收件关系——该核验由调用方的查询/加载完成，
 * 本组件不重复判定成员资格。归档任务不进入自动处理，不触发任何归档专用 getter。
 */
@Component
public class NotificationDeliveryRules {
    private TaskHandoverRepository handovers;
    @Autowired
    public void setHandovers(TaskHandoverRepository handovers) { this.handovers = handovers; }

    private boolean currentHandover(Notification event, Task task) {
        if (event.getEventType() != NotificationEventType.TASK_HANDOVER_REQUESTED) return true;
        return event.getResolutionState() == NotificationResolution.OPEN
                && handovers != null && handovers.findByTaskIdAndStatus(task.getId(), TaskHandoverRequest.Status.PENDING)
                .filter(h -> h.getId().equals(event.getHandoverRequestId())
                        && h.getApplicantId().equals(task.getResponsibleUserId())).isPresent();
    }

    private final UserFactsPort facts;
    private final TaskPermission permissions;
    private final TargetAccess targetAccess;
    private final TaskRepository tasks;
    private final TaskUserRepositoryAssociations associations;
    private final JournalRepository journals;
    private final CommentRepository comments;
    private final CustomerLiaisonRepository liaisons;
    private final CustomerOperations customers;
    private NotificationRepository events;

    private interface TaskUserRepositoryAssociations {
        List<TaskUser> findByTaskIdAndDisabledFalseOrderByIdAsc(Long taskId);
    }

    /** 兼容既有任务/评论测试；生产装配使用下方完整构造器。 */
    public NotificationDeliveryRules(UserFactsPort facts, TaskPermission permissions,
                                     TargetAccess targetAccess, TaskRepository tasks,
                                     com.pandora.server.repositories.TaskUserRepository.TaskUserRepository associations,
                                     JournalRepository journals, CommentRepository comments) {
        this(facts, permissions, targetAccess, tasks, associations, journals, comments, null, null);
    }

    @Autowired
    public NotificationDeliveryRules(UserFactsPort facts, TaskPermission permissions,
                                     TargetAccess targetAccess, TaskRepository tasks,
                                     com.pandora.server.repositories.TaskUserRepository.TaskUserRepository associations,
                                     JournalRepository journals, CommentRepository comments,
                                     CustomerLiaisonRepository liaisons, CustomerOperations customers) {
        this.facts = facts;
        this.permissions = permissions;
        this.targetAccess = targetAccess;
        this.tasks = tasks;
        this.associations = associations::findByTaskIdAndDisabledFalseOrderByIdAsc;
        this.journals = journals;
        this.comments = comments;
        this.liaisons = liaisons;
        this.customers = customers;
    }

    @Autowired
    public void setEvents(NotificationRepository events) {
        this.events = events;
    }

    /**
     * 开放请求的唯一当前审核人候选；非请求事件或目标不存在时为空。
     *
     * <p>修正编排不得遍历全部职位用户再逐个用 {@link #deliverable} 筛。请求候选
     * 由 B 的 {@link TaskPermission#currentReviewer} 权威解析直接给出，调用方仍须
     * 再用 {@link #deliverable} 完成资源查看与事件细筛确认。
     */
    public Set<Long> requestCandidateIds(Notification event) {
        return currentRequestReviewer(event).map(Set::of).orElse(Set.of());
    }

    /** 开放请求只有一个当前审核人；最终投递仍由 deliverable 校验。 */
    public Optional<Long> currentRequestReviewer(Notification event) {
        if (event == null || event.getEventType() == null || !event.getEventType().request()
                || !TargetType.TASK.name().equals(event.getTargetType())) {
            return Optional.empty();
        }
        return tasks.findById(event.getTargetId()).filter(task -> currentHandover(event, task)).flatMap(permissions::currentReviewer);
    }

    /** 第一步加第二步的完整判定；不校验收件关系成员资格（调用方负责）。 */
    public boolean deliverable(long user, Notification event) {
        Optional<UserFact> actor = facts.findFresh(user);
        if (actor.isEmpty()) {
            return false;
        }
        TargetType type = TargetType.valueOf(event.getTargetType());
        long targetId = event.getTargetId();
        if (!targetAccess.canView(actor.get(), type, targetId)) {
            return false;
        }
        return eventDeliverable(user, event, type, targetId, actor.get(), new ImmediateFilterFacts());
    }

    public ReadBatch beginRead(long user) {
        return new ReadBatch(user, facts.findFresh(user).orElse(null));
    }

    public ReadBatch beginRead(UserFact actor) {
        return new ReadBatch(actor == null ? 0L : actor.id(), actor);
    }

    private boolean eventDeliverable(long user, Notification event, TargetType type, long targetId,
                                     UserFact actor, FilterFacts filter) {
        NotificationEventType eventType = event.getEventType();
        if (type == TargetType.CUSTOMER_LIAISON) {
            Liaison liaison = filter.liaison(targetId);
            if (liaison == null || customers == null) return false;
            if (eventType == NotificationEventType.CUSTOMER_LIAISON_REQUESTED) {
                return filter.canManageCustomer(actor);
            }
            if (eventType == NotificationEventType.CUSTOMER_LIAISON_APPROVED
                    || eventType == NotificationEventType.CUSTOMER_LIAISON_REJECTED) {
                return liaison.getAuthorUserId() == user;
            }
            return false;
        }
        if (eventType.request()) {
            Task task = type == TargetType.TASK ? filter.task(targetId) : null;
            return task != null && filter.currentHandover(event, task)
                    && filter.currentReviewer(task)
                    .filter(reviewer -> reviewer == user).isPresent();
        }
        if (event.getCommentId() != null
                && !filter.commentAvailable(type, targetId, event.getCommentId())) {
            return false;
        }
        if (eventType == NotificationEventType.TASK_ASSIGNED
                || eventType == NotificationEventType.TASK_CONTENT_UPDATED) {
            return true;
        }
        if (eventType == NotificationEventType.TASK_COMMENT_CREATED
                || eventType == NotificationEventType.JOURNAL_COMMENT_CREATED) {
            if (event.getActorId() == user) {
                return false;
            }
            return belongsToCommentCandidates(user, type, targetId, filter);
        }
        return belongsToResultCandidates(user, type, targetId, filter);
    }

    private boolean belongsToCommentCandidates(long user, TargetType type, long targetId,
                                               FilterFacts filter) {
        Set<Long> candidates = new LinkedHashSet<>(filter.commentParticipantIds(type, targetId));
        if (type == TargetType.TASK) {
            Task task = filter.task(targetId);
            if (task == null) {
                return false;
            }
            addTaskCandidates(task, candidates, filter);
        } else {
            Optional<Journal> journal = filter.journal(targetId);
            if (journal.isEmpty()) {
                return false;
            }
            candidates.add(journal.get().getCreatorId());
        }
        return candidates.contains(user);
    }

    private boolean belongsToResultCandidates(long user, TargetType type, long targetId,
                                              FilterFacts filter) {
        if (type != TargetType.TASK) {
            return false;
        }
        Task task = filter.task(targetId);
        if (task == null) {
            return false;
        }
        Set<Long> candidates = new LinkedHashSet<>();
        addTaskCandidates(task, candidates, filter);
        return candidates.contains(user);
    }

    private void addTaskCandidates(Task task, Set<Long> candidates, FilterFacts filter) {
        if (task.getResponsibleUserId() != null) {
            candidates.add(task.getResponsibleUserId());
        }
        for (Long userId : filter.activeAssigneeIds(task.getId())) {
            candidates.add(userId);
        }
    }

    private interface FilterFacts {
        Liaison liaison(long id);
        Task task(long id);
        Optional<Journal> journal(long id);
        boolean commentAvailable(TargetType type, long targetId, long commentId);
        List<Long> commentParticipantIds(TargetType type, long targetId);
        List<Long> activeAssigneeIds(long taskId);
        boolean currentHandover(Notification event, Task task);
        boolean canManageCustomer(UserFact actor);
        Optional<Long> currentReviewer(Task task);
    }

    private final class ImmediateFilterFacts implements FilterFacts {
        @Override public Liaison liaison(long id) {
            return liaisons == null ? null : liaisons.findById(id).orElse(null);
        }
        @Override public Task task(long id) {
            return tasks.findById(id).orElse(null);
        }
        @Override public Optional<Journal> journal(long id) {
            return journals.find(id);
        }
        @Override public boolean commentAvailable(TargetType type, long targetId, long commentId) {
            return comments.contains(type, targetId, commentId);
        }
        @Override public List<Long> commentParticipantIds(TargetType type, long targetId) {
            return new ArrayList<>(comments.participantIds(type, targetId));
        }
        @Override public List<Long> activeAssigneeIds(long taskId) {
            List<Long> ids = new ArrayList<>();
            for (TaskUser relation : associations.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId)) {
                ids.add(relation.getUserId());
            }
            return ids;
        }
        @Override public boolean currentHandover(Notification event, Task task) {
            return NotificationDeliveryRules.this.currentHandover(event, task);
        }
        @Override public boolean canManageCustomer(UserFact actor) {
            return customers != null && customers.canManage(actor);
        }
        @Override public Optional<Long> currentReviewer(Task task) {
            return permissions.currentReviewer(task);
        }
    }

    public record ResourceKey(TargetType targetType, long targetId) {
    }

    private record TargetKey(TargetType targetType, long targetId) {
    }

    public final class ReadBatch {
        private final long user;
        private final UserFact actor;
        private final Map<ResourceKey, Boolean> resourceResults = new LinkedHashMap<>();
        private final Map<Long, Task> taskRows = new LinkedHashMap<>();
        private final Map<Long, List<Long>> taskAssignees = new LinkedHashMap<>();
        private final Map<Long, Optional<Long>> taskReviewers = new LinkedHashMap<>();
        private final Map<Long, Journal> journalRows = new LinkedHashMap<>();
        private final Map<Long, Liaison> liaisonRows = new LinkedHashMap<>();
        private final Map<Long, Comment> activeComments = new LinkedHashMap<>();
        private final Set<Long> loadedCommentIds = new LinkedHashSet<>();
        private final Map<TargetKey, Set<Long>> commentParticipants = new LinkedHashMap<>();
        private final Set<TargetKey> loadedParticipantTargets = new LinkedHashSet<>();
        private final Map<Long, List<TaskHandoverRequest>> pendingHandovers = new LinkedHashMap<>();
        private final Set<Long> loadedHandoverTaskIds = new LinkedHashSet<>();
        private final Map<Long, Notification> handlingNotifications = new LinkedHashMap<>();
        private final Set<Long> loadedHandlingIds = new LinkedHashSet<>();
        private Boolean customerManage;
        private Boolean customerViewAll;
        private com.pandora.server.schema.PermissionCriterion customerViewCriterion;
        private com.pandora.server.schema.PermissionCriterion taskViewCriterion;
        private TaskPermission.TaskViewScope cachedTaskViewScope;
        private TaskOrganizationFacts.Snapshot organizationSnapshot;

        private ReadBatch(long user, UserFact actor) {
            this.user = user;
            this.actor = actor;
        }

        public Optional<UserFact> actor() {
            return Optional.ofNullable(actor);
        }

        public boolean canManageCustomers() {
            if (customerManage != null) {
                return customerManage;
            }
            if (actor == null || customers == null) {
                return customerManage = false;
            }
            com.pandora.server.schema.PermissionCriterion criterion =
                    customers.managementCriterion(actor);
            if (criterion == null) {
                return customerManage = customers.canManage(actor);
            }
            return customerManage = customers.canManage(actor, criterion);
        }

        public boolean viewAllCustomers() {
            if (customerViewAll != null) {
                return customerViewAll;
            }
            if (actor == null || customers == null) {
                return customerViewAll = false;
            }
            com.pandora.server.schema.PermissionCriterion criterion = ensureCustomerViewCriterion();
            if (criterion == null) {
                return customerViewAll = customers.viewAll(actor);
            }
            return customerViewAll = customers.viewAll(actor, criterion);
        }

        private com.pandora.server.schema.PermissionCriterion ensureCustomerViewCriterion() {
            if (customerViewCriterion == null && actor != null && customers != null) {
                customerViewCriterion = customers.viewCriterion(actor);
            }
            return customerViewCriterion;
        }

        private com.pandora.server.schema.PermissionCriterion ensureTaskViewCriterion() {
            if (taskViewCriterion == null && permissions != null) {
                taskViewCriterion = permissions.viewCriterion(user);
            }
            return taskViewCriterion;
        }

        public TaskPermission.TaskViewScope taskViewScope() {
            if (cachedTaskViewScope != null) {
                return cachedTaskViewScope;
            }
            if (permissions == null) {
                return cachedTaskViewScope = TaskPermission.TaskViewScope.none();
            }
            TaskPermission.TaskViewResolution resolution = permissions.viewScopeWithCriterion(user);
            if (resolution == null) {
                return cachedTaskViewScope = permissions.viewScope(user);
            }
            taskViewCriterion = resolution.criterion();
            return cachedTaskViewScope = resolution.scope();
        }

        public boolean prepareTargets(TargetType type, Collection<Long> ids) {
            if (type == null || ids == null || ids.isEmpty()) {
                return false;
            }
            return prepareTargetMap(Map.of(type, ids));
        }

        private boolean prepareTargetMap(Map<TargetType, Collection<Long>> idsByType) {
            Map<TargetType, Collection<Long>> missing = new LinkedHashMap<>();
            for (Map.Entry<TargetType, Collection<Long>> entry : idsByType.entrySet()) {
                if (entry.getKey() == null || entry.getValue() == null) continue;
                Set<Long> ids = new LinkedHashSet<>();
                for (Long id : entry.getValue()) {
                    if (id == null || id <= 0) continue;
                    if (!resourceResults.containsKey(new ResourceKey(entry.getKey(), id))) {
                        ids.add(id);
                    }
                }
                if (!ids.isEmpty()) missing.put(entry.getKey(), ids);
            }
            if (missing.isEmpty()) {
                return false;
            }
            if (actor == null) {
                for (Map.Entry<TargetType, Collection<Long>> entry : missing.entrySet()) {
                    for (Long id : entry.getValue()) {
                        resourceResults.put(new ResourceKey(entry.getKey(), id), false);
                    }
                }
                return false;
            }
            com.pandora.server.schema.PermissionCriterion resolvedCustomerView =
                    missing.containsKey(TargetType.CUSTOMER_LIAISON)
                            ? ensureCustomerViewCriterion() : customerViewCriterion;
            com.pandora.server.schema.PermissionCriterion resolvedTaskView =
                    missing.containsKey(TargetType.TASK)
                            ? ensureTaskViewCriterion() : taskViewCriterion;
            TargetAccess.TargetViewBatch batch = targetAccess.viewBatch(
                    actor, missing, resolvedCustomerView, resolvedTaskView, organizationSnapshot);
            if (batch == null) {
                prepareSingleFallback(actor, missing);
                return true;
            }
            if (batch.organizationSnapshot() != null) {
                organizationSnapshot = batch.organizationSnapshot();
            }
            for (Map.Entry<TargetType, Collection<Long>> entry : missing.entrySet()) {
                TargetType type = entry.getKey();
                for (Long id : entry.getValue()) {
                    resourceResults.put(new ResourceKey(type, id), batch.canView(type, id));
                    if (type == TargetType.TASK) {
                        Task task = batch.tasks().get(id);
                        if (task != null) taskRows.put(id, task);
                        taskAssignees.put(id, batch.taskActiveAssigneeIds().getOrDefault(id, List.of()));
                        taskReviewers.put(id, batch.taskCurrentReviewers().getOrDefault(id, Optional.empty()));
                    } else if (type == TargetType.JOURNAL) {
                        Journal journal = batch.journals().get(id);
                        if (journal != null) journalRows.put(id, journal);
                    } else if (type == TargetType.CUSTOMER_LIAISON) {
                        Liaison liaison = batch.liaisons().get(id);
                        if (liaison != null) liaisonRows.put(id, liaison);
                    }
                }
            }
            return true;
        }

        private void prepareSingleFallback(UserFact actor, Map<TargetType, Collection<Long>> missing) {
            for (Map.Entry<TargetType, Collection<Long>> entry : missing.entrySet()) {
                TargetType type = entry.getKey();
                for (Long id : entry.getValue()) {
                    resourceResults.put(new ResourceKey(type, id),
                            targetAccess.canView(actor, type, id));
                    if (type == TargetType.TASK) {
                        Task task = tasks.findById(id).orElse(null);
                        if (task != null) {
                            taskRows.put(id, task);
                            List<Long> assigneeIds = new ArrayList<>();
                            for (TaskUser relation :
                                    associations.findByTaskIdAndDisabledFalseOrderByIdAsc(id)) {
                                assigneeIds.add(relation.getUserId());
                            }
                            taskAssignees.put(id, assigneeIds);
                            Optional<Long> reviewer = permissions.currentReviewer(task);
                            taskReviewers.put(id, reviewer == null ? Optional.empty() : reviewer);
                        }
                    } else if (type == TargetType.JOURNAL) {
                        journals.find(id).ifPresent(journal -> journalRows.put(id, journal));
                    } else if (type == TargetType.CUSTOMER_LIAISON && liaisons != null) {
                        liaisons.findById(id).ifPresent(liaison -> liaisonRows.put(id, liaison));
                    }
                }
            }
        }

        public void prepare(Collection<Notification> notifications) {
            if (notifications == null || notifications.isEmpty()) {
                return;
            }
            Map<TargetType, Collection<Long>> idsByType = new LinkedHashMap<>();
            Set<Long> commentIds = new LinkedHashSet<>();
            Map<TargetType, Set<Long>> participantIds = new LinkedHashMap<>();
            Set<Long> handoverTaskIds = new LinkedHashSet<>();
            for (Notification notification : notifications) {
                if (notification == null || notification.getTargetType() == null) continue;
                TargetType type = TargetType.valueOf(notification.getTargetType());
                idsByType.computeIfAbsent(type, ignored -> new LinkedHashSet<>())
                        .add(notification.getTargetId());
                if (notification.getCommentId() != null) {
                    commentIds.add(notification.getCommentId());
                }
                if (notification.getEventType() == NotificationEventType.TASK_COMMENT_CREATED
                        || notification.getEventType() == NotificationEventType.JOURNAL_COMMENT_CREATED) {
                    participantIds.computeIfAbsent(type, ignored -> new LinkedHashSet<>())
                            .add(notification.getTargetId());
                }
                if (notification.getEventType() == NotificationEventType.TASK_HANDOVER_REQUESTED
                        && type == TargetType.TASK) {
                    handoverTaskIds.add(notification.getTargetId());
                }
            }
            prepareTargetMap(idsByType);
            ensureComments(commentIds);
            for (Map.Entry<TargetType, Set<Long>> entry : participantIds.entrySet()) {
                ensureParticipants(entry.getKey(), entry.getValue());
            }
            ensureHandovers(handoverTaskIds);
        }

        public void prepareRender(Collection<Notification> notifications) {
            prepare(notifications);
            if (notifications == null || notifications.isEmpty()) {
                return;
            }
            Set<Long> requestIds = new LinkedHashSet<>();
            for (Notification notification : notifications) {
                if (notification == null || notification.getRequestNotificationId() == null) continue;
                if (!loadedHandlingIds.contains(notification.getRequestNotificationId())) {
                    requestIds.add(notification.getRequestNotificationId());
                }
            }
            if (!requestIds.isEmpty()) {
                if (events != null) {
                    for (Notification loaded : events.findAllByIdIn(requestIds)) {
                        handlingNotifications.put(loaded.getId(), loaded);
                    }
                }
                loadedHandlingIds.addAll(requestIds);
            }
        }

        private void ensureComments(Collection<Long> ids) {
            Set<Long> missing = new LinkedHashSet<>();
            for (Long id : ids) {
                if (id != null && !loadedCommentIds.contains(id)) missing.add(id);
            }
            if (missing.isEmpty()) return;
            if (comments != null) {
                for (Comment comment : comments.findActiveByIdIn(missing)) {
                    activeComments.put(comment.getId(), comment);
                }
            }
            loadedCommentIds.addAll(missing);
        }

        private void ensureParticipants(TargetType type, Collection<Long> targetIds) {
            if (type != TargetType.TASK && type != TargetType.JOURNAL) return;
            Set<Long> missing = new LinkedHashSet<>();
            for (Long targetId : targetIds) {
                if (targetId == null) continue;
                TargetKey key = new TargetKey(type, targetId);
                if (!loadedParticipantTargets.contains(key)) {
                    missing.add(targetId);
                }
            }
            if (missing.isEmpty()) return;
            for (Long targetId : missing) {
                TargetKey key = new TargetKey(type, targetId);
                commentParticipants.put(key, new LinkedHashSet<>());
                loadedParticipantTargets.add(key);
            }
            if (comments == null) return;
            for (Object[] row : comments.participantRows(type, missing)) {
                long targetId = ((Number) row[0]).longValue();
                long creatorId = ((Number) row[1]).longValue();
                commentParticipants.computeIfAbsent(new TargetKey(type, targetId),
                        ignored -> new LinkedHashSet<>()).add(creatorId);
            }
        }

        private void ensureHandovers(Collection<Long> taskIds) {
            Set<Long> missing = new LinkedHashSet<>();
            for (Long taskId : taskIds) {
                if (taskId != null && !loadedHandoverTaskIds.contains(taskId)) missing.add(taskId);
            }
            if (missing.isEmpty()) return;
            for (Long taskId : missing) {
                pendingHandovers.put(taskId, new ArrayList<>());
                loadedHandoverTaskIds.add(taskId);
            }
            if (handovers == null) return;
            for (TaskHandoverRequest request : handovers.findByTaskIdInAndStatus(
                    missing, TaskHandoverRequest.Status.PENDING)) {
                pendingHandovers.computeIfAbsent(request.getTaskId(),
                        ignored -> new ArrayList<>()).add(request);
            }
        }

        public boolean deliverable(Notification event) {
            if (actor == null || event == null) return false;
            prepare(List.of(event));
            TargetType type = TargetType.valueOf(event.getTargetType());
            long targetId = event.getTargetId();
            if (!Boolean.TRUE.equals(resourceResults.get(new ResourceKey(type, targetId)))) {
                return false;
            }
            return eventDeliverable(user, event, type, targetId, actor, new BatchFilterFacts());
        }

        public Task task(long id) {
            return taskRows.get(id);
        }

        public Liaison liaison(long id) {
            return liaisonRows.get(id);
        }

        public Optional<Journal> activeJournal(long id) {
            Journal journal = journalRows.get(id);
            return journal != null && !journal.isDisabled() ? Optional.of(journal) : Optional.empty();
        }

        public Optional<Long> currentReviewer(Task task) {
            if (task == null || task.getId() == null) return Optional.empty();
            return taskReviewers.getOrDefault(task.getId(), Optional.empty());
        }

        public Optional<Long> currentReviewer(long taskId) {
            return taskReviewers.getOrDefault(taskId, Optional.empty());
        }

        public boolean commentAvailable(TargetType type, long targetId, long commentId) {
            Comment comment = activeComments.get(commentId);
            return comment != null
                    && comment.getTargetType() == type
                    && comment.getTargetId() == targetId;
        }

        public Notification handling(Notification notification) {
            if (notification.getRequestNotificationId() == null) {
                return notification;
            }
            return handlingNotifications.getOrDefault(notification.getRequestNotificationId(),
                    notification);
        }

        public boolean targetVisible(TargetType type, long targetId) {
            return Boolean.TRUE.equals(resourceResults.get(new ResourceKey(type, targetId)));
        }

        public boolean currentHandover(Notification event, Task task) {
            if (event.getEventType() != NotificationEventType.TASK_HANDOVER_REQUESTED) {
                return true;
            }
            return event.getResolutionState() == NotificationResolution.OPEN
                    && pendingHandovers.getOrDefault(task.getId(), List.of()).stream()
                    .anyMatch(h -> h.getId().equals(event.getHandoverRequestId())
                            && h.getApplicantId().equals(task.getResponsibleUserId()));
        }

        private final class BatchFilterFacts implements FilterFacts {
            @Override public Liaison liaison(long id) {
                return liaisonRows.get(id);
            }
            @Override public Task task(long id) {
                return taskRows.get(id);
            }
            @Override public Optional<Journal> journal(long id) {
                return activeJournal(id);
            }
            @Override public boolean commentAvailable(TargetType type, long targetId, long commentId) {
                return ReadBatch.this.commentAvailable(type, targetId, commentId);
            }
            @Override public List<Long> commentParticipantIds(TargetType type, long targetId) {
                return List.copyOf(commentParticipants.getOrDefault(
                        new TargetKey(type, targetId), Set.of()));
            }
            @Override public List<Long> activeAssigneeIds(long taskId) {
                return taskAssignees.getOrDefault(taskId, List.of());
            }
            @Override public boolean currentHandover(Notification event, Task task) {
                return ReadBatch.this.currentHandover(event, task);
            }
            @Override public boolean canManageCustomer(UserFact actor) {
                return canManageCustomers();
            }
            @Override public Optional<Long> currentReviewer(Task task) {
                return ReadBatch.this.currentReviewer(task);
            }
        }
    }
}
