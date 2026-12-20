package com.pandora.server.services.TaskModule;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshots;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;


import com.pandora.server.services.*;
import com.pandora.server.services.CustomerTaskModule.CustomerTaskOperations;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskUserModule.TaskUserOperations;


import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock.PreparedTaskWrite;

import com.pandora.server.services.TaskModule.TaskReviewReopener;

import com.pandora.server.services.TaskModule.TaskReviewerResolver;

import com.pandora.server.services.TaskModule.TaskPermission;

import com.pandora.server.services.TaskModule.TaskKeywordMatcher;

import com.pandora.server.services.TaskModule.TaskTimes;

import com.pandora.server.services.TaskModule.TaskOrganizationFacts;

import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;

import com.pandora.server.repositories.TagRepository.TagRepository;
import com.pandora.server.repositories.TagTargetRepository.TagTargetRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskPinRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import com.pandora.server.services.NotificationModule.OrganizationFactCorrection;
import com.pandora.server.schema.Role;
import com.pandora.server.requests.TaskArchiveSnapshot;
import com.pandora.server.schema.TaskPin;
import com.pandora.server.requests.TaskReviewRequest;
import com.pandora.server.requests.TaskSearchPerson;
import com.pandora.server.schema.Tag;

/**
 * 任务模块门面：任务创建、读取、维护、审核与负责人顺延能力的事务边界。
 *
 * <p>唯一维护主体是当前 {@code responsible_user_id}；审核唯一主体由
 * {@link TaskReviewerResolver} 在操作时解析。状态只经
 * {@link TaskRepository#updateStatusIfCurrent} 条件更新，普通编辑不写状态。
 *
 * <p>所有读取只判断、不修复；归档任务不进入普通 getter，管理员归档读取另设入口。
 */
@Component
public class TaskOperations {

    @Autowired
    private com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository organizationGuard;
    @Autowired(required = false)
    private com.pandora.server.repositories.TaskRepository.TaskHandoverRepository handovers;
    private final TaskRepository repository;
    @Autowired(required = false)
    private TaskPinRepository pins;
    private final TaskPermission permission;
    private final TaskOrganizationFacts organization;
    private final OrganizationHierarchy hierarchy;
    private final TaskReviewerResolver reviewers;
    private final TaskUserOperations taskUserService;
    private final BusinessTime time;
    private final TagProjection tags;
    private final TagRepository tagStore;
    private final TagTargetRepository tagTargetStore;
    private final AdminAuditRecorder audit;
    private final TaskReviewReopener reviewReopener;
    private final NotificationOperations notifications;
    private final TaskWriteDepartmentLock writeLock;
    /** 创建事务内的客户关系写入；创建无客户时不会调用。 */
    @Autowired
    private CustomerTaskOperations customerTasks;

    /**
     * 修正编排统一端口（D8）：任务写命令在同一写事务末位调用；受影响人员由端口定位。
     * 直构测试装配未注入时保持兼容，生产装配由 Spring 注入。
     */
    @Autowired(required = false)
    private com.pandora.server.services.NotificationModule.OrganizationFactCorrection factCorrection;

    @Autowired
    public TaskOperations(TaskRepository repository, TaskPermission permission,
                       TaskOrganizationFacts organization, OrganizationHierarchy hierarchy,
                       TaskReviewerResolver reviewers, TaskUserOperations taskUserService,
                       BusinessTime time, TagProjection tags, TagRepository tagStore,
                       TagTargetRepository tagTargetStore,
                       AdminAuditRecorder audit, NotificationOperations notifications,
                       TaskWriteDepartmentLock writeLock) {
        this.repository = repository;
        this.permission = permission;
        this.organization = organization;
        this.hierarchy = hierarchy;
        this.reviewers = reviewers;
        this.taskUserService = taskUserService;
        this.time = time;
        this.tags = tags;
        this.tagStore = tagStore;
        this.tagTargetStore = tagTargetStore;
        this.audit = audit;
        this.notifications = notifications;
        this.writeLock = writeLock;
        this.reviewReopener = new TaskReviewReopener(repository, permission, notifications, writeLock);
    }

    /**
     * 任务创建/实际变更/关联/标签/状态变化写命令的编排末位：D8 端口只刷新
     * 本任务开放请求的当前合格审核人关系；结果、评论与历史关联事件不重建。
     */
    private void afterTaskWrite(long taskId, long actorId) {
        if (factCorrection != null) {
            factCorrection.taskWritten(taskId, actorId);
        }
    }

    // ── 创建 ─────────────────────────────────────────────────────

    public TaskSubmissionResponse create(long actorId, TaskCreateRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_CREATE, null, AuditSnapshot.empty());
        try {
            // 与组织人事、交接共用门闩；在任何人员和部门锁之前获取。
            if (organizationGuard != null && organizationGuard.lock() != 1)
                throw new IllegalStateException("组织写门闩缺失");
            // 先解析/校验部门：无部门普通人员与根用户未选部门都归 400
            // VALIDATION_FAILED(departmentId)，只有组织资格本身无效才归 403。
            Integer departmentId = resolveCreationDepartment(actorId, request.departmentId());
            requireCreatableBy(actorId);
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            boolean allDay = request.allDayOrDefault();
            requireValidRange(startTime, endTime, allDay);
            List<Tag> selectedTags = validateInitialTags(request.initialTagIds());
            // 锁前只做一次当前授权批量预检；锁后创建路径还会按任务/客户当前事实复核。
            List<Long> selectedCustomerIds = request.customerIds() == null
                    || request.customerIds().isEmpty()
                    ? List.of()
                    : customerTasks.requireCreationCandidates(actorId, request.customerIds());
            List<Long> lockedPeople = new ArrayList<>();
            if (request.assigneeUserIds() != null) lockedPeople.addAll(request.assigneeUserIds());
            lockedPeople.add(actorId);
            hierarchy.activeDepartment(departmentId).map(TaskOrganizationFacts.DepartmentFact::leaderId)
                    .ifPresent(lockedPeople::add);
            organization.founderId().ifPresent(lockedPeople::add);
            taskUserService.lockAssignees(lockedPeople);
            // 创建者即负责人；与离职/调动按同一用户锁串行，并以锁后组织事实复核。
            Integer currentDepartment = resolveCreationDepartment(actorId, request.departmentId());
            requireCreatableBy(actorId);
            if (!Objects.equals(departmentId, currentDepartment)) {
                throw ApiException.stateConflict("人员部门已发生变化，请刷新后重试");
            }
            taskUserService.requireUsersExist(request.assigneeUserIds());
            writeLock.lockDepartmentForWrite(departmentId);

            boolean administrator = organization.findPerson(actorId)
                    .filter(TaskOrganizationFacts.Person::active)
                    .map(person -> person.role() == Role.ADMIN)
                    .orElse(false);
            boolean immediateApproval = administrator || reviewers.resolve(departmentId, actorId)
                    .orElseThrow(() -> ApiException.stateConflict("任务当前没有有效审核人")) == actorId;
            TaskStatus initialStatus = immediateApproval ? TaskStatus.IN_PROGRESS : TaskStatus.PENDING_REVIEW;

            Task created = Task.create(
                    request.name().trim(),
                    normalizeDetail(request.detail()),
                    actorId,
                    departmentId,
                    actorId,
                    startTime,
                    endTime,
                    initialStatus,
                    time.now(),
                    allDay);
            created.applyEffectiveEndTime(time.effectiveEnd(endTime, allDay));
            Task saved = repository.save(created);
            taskUserService.assignForNewTask(saved.getId(), request.assigneeUserIds());
            bindInitialTags(saved.getId(), selectedTags);
            // 任务、关联人、初始标签与客户关系共用本事务；任一客户失败则整单回滚。
            if (!selectedCustomerIds.isEmpty()) {
                customerTasks.bindForNewTask(actorId, saved.getId(), selectedCustomerIds);
            }
            if (notifications != null) {
                if (immediateApproval) {
                    notifications.approveImmediately(saved.getId(), actorId);
                } else {
                    notifications.request(saved.getId(), actorId, false);
                }
                notifications.assigned(saved.getId(), actorId, request.assigneeUserIds());
            }
            audit.record(actorId, AuditAction.TASK_CREATE, saved.getId(),
                    AuditSnapshot.empty(),
                    AuditSnapshots.task(saved, size(request.assigneeUserIds()), selectedTags.size()));
            afterTaskWrite(saved.getId(), actorId);
            return new TaskSubmissionResponse(toDetail(saved, actorId), null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 读取 ─────────────────────────────────────────────────────

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                int page,
                                                int size) {
        return list(actorId, statuses, null, null, null, false, null, false, false,
                null, null, page, size);
    }

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                int page,
                                                int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, false, null, false,
                false, null, null, page, size);
    }

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                int page,
                                                int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, associatedOnly, null,
                false, false, null, null, page, size);
    }

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                int page,
                                                int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, associatedOnly,
                associatedUserId, false, false, null, null, page, size);
    }

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                int page,
                                                int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, associatedOnly,
                associatedUserId, mineOnly, false, null, null, page, size);
    }

    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                boolean personalOrder,
                                                int page,
                                                int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, associatedOnly,
                associatedUserId, mineOnly, personalOrder, null, null, page, size);
    }

    /**
     * 任务集合读取。查看范围、状态、关键词、日期、目标人员、我的任务、创建人与
     * 负责人筛选全部进入同一条仓储查询，分页和 total 同源。
     *
     * <p>{@code personalOrder} 为既有置顶合同入口：过滤后在 SQL 内先比较本人有效置顶，
     * 再按原四键排序，最后分页；{@code countQuery} 仍只数同一过滤集合，不能取回后重排。
     */
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                Collection<TaskStatus> statuses,
                                                String keyword,
                                                Instant rangeStart,
                                                Instant rangeEnd,
                                                boolean associatedOnly,
                                                Long associatedUserId,
                                                boolean mineOnly,
                                                boolean personalOrder,
                                                Long creatorFilter,
                                                Long responsibleFilter,
                                                int page,
                                                int size) {
        if (associatedUserId != null && associatedOnly) {
            throw ApiException.validation("请求参数校验失败", Map.of(
                    "associatedUserId", "associatedUserId 不能与 associatedOnly=true 同时使用",
                    "associatedOnly", "associatedOnly 不能与 associatedUserId 同时使用"));
        }
        String normalizedKeyword = normalizeKeyword(keyword);
        requireValidQueryRange(rangeStart, rangeEnd);
        if (creatorFilter != null && creatorFilter <= 0) {
            throw ApiException.validation("creatorId", "创建人筛选必须为正整数");
        }
        if (responsibleFilter != null && responsibleFilter <= 0) {
            throw ApiException.validation("responsibleUserId", "负责人筛选必须为正整数");
        }

        if (associatedUserId != null) {
            if (organization.findPerson(associatedUserId)
                    .filter(TaskOrganizationFacts.Person::active).isEmpty()) {
                throw ApiException.userNotFound();
            }
            if (!permission.canViewPersonCalendar(actorId, associatedUserId)) {
                throw ApiException.forbidden();
            }
        }
        TaskPermission.TargetAssociationScope targetScope = associatedUserId == null
                ? TaskPermission.TargetAssociationScope.none()
                : permission.targetAssociationScope(associatedUserId);

        List<TaskStatus> boundary = statuses == null || statuses.isEmpty()
                ? List.of(TaskStatus.values())
                : List.copyOf(statuses);
        TaskViewScope scope = permission.viewScope(actorId);
        if (!scope.allowed()) {
            return PageResult.of(List.of(), page, size, 0);
        }
        // 范围早退之后再做偏移校验：无查看范围时维持既有 200 空页语义。
        Paging.requireSafeOffset(page, size);

        List<com.pandora.server.requests.TaskSearchPerson> people =
                normalizedKeyword == null ? List.of() : repository.findSearchPeople();
        List<Long> searchUserIds = people.stream()
                .filter(person -> TaskKeywordMatcher.matches(person, normalizedKeyword))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
        boolean searchPeople = !searchUserIds.isEmpty();
        Instant rangeDayStart = rangeStart == null ? null : time.startOfDay(time.dateOf(rangeStart));
        Instant rangeDayEndExclusive = rangeEnd == null
                ? null : time.startOfDay(time.dateOf(rangeEnd).plusDays(1));

        List<Long> teamMemberIds = scope.teamMemberIds().isEmpty()
                ? List.of(-1L) : scope.teamMemberIds();
        Integer viewDepartmentId = scope.departmentId() == null ? -1 : scope.departmentId();
        // 旧合同：个人排序只作用于普通本人列表，不作用于目标人员或 associatedOnly 视图。
        boolean usePins = personalOrder && associatedUserId == null && !associatedOnly;

        Page<TaskListRow> found = repository.findSummaryRowsFiltered(
                boundary, TaskStatus.IN_PROGRESS, normalizedKeyword,
                searchPeople, searchPeople ? searchUserIds : List.of(-1L),
                rangeStart, rangeEnd, rangeDayStart, rangeDayEndExclusive,
                scope.kind() == TaskViewScope.Kind.ALL,
                scope.kind() == TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskViewScope.Kind.TEAM,
                scope.kind() == TaskViewScope.Kind.OWNER,
                scope.kind() == TaskViewScope.Kind.SELF_ANY,
                viewDepartmentId, teamMemberIds, actorId,
                associatedOnly, mineOnly, associatedUserId,
                targetScope.valid(), targetScope.aboveDepartment(), targetScope.departmentId(),
                creatorFilter, responsibleFilter,
                usePins, usePins ? actorId : null,
                PageRequest.of(page, size));
        List<TaskSummaryResponse> items = found.getContent().stream().map(this::summary).toList();
        items = tags.summaries(items);
        if (usePins && pins != null && !items.isEmpty()) {
            var pinnedIds = pins.findByUserIdAndTaskIdInAndDisabledFalse(
                            actorId, items.stream().map(TaskSummaryResponse::id).toList())
                    .stream().map(com.pandora.server.schema.TaskPin::getTaskId)
                    .collect(java.util.stream.Collectors.toSet());
            items = items.stream()
                    .map(item -> item.withPinned(pinnedIds.contains(item.id())))
                    .toList();
        }
        return PageResult.of(items, page, size, found.getTotalElements());
    }

    /** 管理员归档只读集合；调用方必须先通过真实管理员身份校验。 */
    public PageResult<TaskSummaryResponse> archived(long actorId,
                                                    Collection<TaskStatus> statuses,
                                                    String keyword,
                                                    Instant rangeStart,
                                                    Instant rangeEnd,
                                                    Integer departmentId,
                                                    Long creatorFilter,
                                                    Long responsibleFilter,
                                                    int page,
                                                    int size) {
        requireAdministrator(actorId);
        String normalizedKeyword = normalizeKeyword(keyword);
        requireValidQueryRange(rangeStart, rangeEnd);
        if (departmentId != null && departmentId <= 0) {
            throw ApiException.validation("departmentId", "部门标识必须为正整数");
        }
        if (creatorFilter != null && creatorFilter <= 0) {
            throw ApiException.validation("creatorId", "创建人筛选必须为正整数");
        }
        if (responsibleFilter != null && responsibleFilter <= 0) {
            throw ApiException.validation("responsibleUserId", "负责人筛选必须为正整数");
        }
        Paging.requireSafeOffset(page, size);
        List<TaskStatus> boundary = statuses == null || statuses.isEmpty()
                ? List.of(TaskStatus.values()) : List.copyOf(statuses);
        List<com.pandora.server.requests.TaskSearchPerson> people =
                normalizedKeyword == null ? List.of() : repository.findArchivedSearchPeople();
        List<Long> searchUserIds = people.stream()
                .filter(person -> TaskKeywordMatcher.matches(person, normalizedKeyword))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
        Page<TaskListRow> found = repository.findArchivedSummaryRows(
                boundary, TaskStatus.IN_PROGRESS, normalizedKeyword,
                !searchUserIds.isEmpty(),
                searchUserIds.isEmpty() ? List.of(-1L) : searchUserIds,
                rangeStart, rangeEnd,
                rangeStart == null ? null : time.startOfDay(time.dateOf(rangeStart)),
                rangeEnd == null ? null : time.startOfDay(time.dateOf(rangeEnd).plusDays(1)),
                departmentId, creatorFilter, responsibleFilter, PageRequest.of(page, size));
        List<TaskSummaryResponse> items = found.getContent().stream().map(this::summary).toList();
        return PageResult.of(tags.summaries(items), page, size, found.getTotalElements());
    }

    public TaskDetailResponse detail(long actorId, long taskId) {
        Task task = requireTask(taskId);
        requireViewable(actorId, task);
        return toDetail(task, actorId);
    }

    /** Only for a handover command after its locked access check; normal reads must use detail. */
    public TaskDetailResponse handoverCommandResult(long actorId, long taskId) {
        return toDetail(requireTask(taskId), actorId);
    }
    /** 管理员归档只读详情；只使用归档投影，不加载可写 Task，也不计算审核资格。 */
    public TaskDetailResponse archivedDetail(long actorId, long taskId) {
        requireAdministrator(actorId);
        com.pandora.server.requests.TaskArchiveSnapshot task =
                repository.findArchivedSnapshotById(taskId).orElseThrow(ApiException::taskNotFound);
        TaskTimes times = TaskTimes.of(task.startTime(), task.endTime(), task.allDay(), time);
        return tags.detail(new TaskDetailResponse(
                task.id(), task.name(), task.detail(), task.status(),
                task.creatorId(), task.departmentId(), task.responsibleUserId(),
                times.startTime(), times.endTime(), task.completedTime(), task.createdTime(),
                taskUserService.listAssigneeIds(task.id()), List.of(), task.allDay(), false));
    }

    // ── 关联人 ───────────────────────────────────────────────────

    public TaskDetailResponse replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_ASSIGNEES_REPLACE, taskId,
                AuditSnapshot.empty());
        try {
            TaskUserService.AssigneeReplacement replacement =
                    taskUserService.replaceAssignees(actorId, taskId, userIds);
            if (replacement.changed()) {
                reviewReopener.afterEdit(taskId, actorId);
            }
            Task task = requireTask(taskId);
            int afterCount = taskUserService.listAssigneeIds(taskId).size();
            audit.record(actorId, AuditAction.TASK_ASSIGNEES_REPLACE, taskId,
                    AuditSnapshot.of("assigneeCount", replacement.beforeCount()),
                    AuditSnapshots.task(task, afterCount, null));
            afterTaskWrite(taskId, actorId);
            return toDetail(task, actorId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 审核 ─────────────────────────────────────────────────────

    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision) {
        return review(actorId, taskId, decision, null);
    }

    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision,
                                     Long requestNotificationId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_REVIEW, taskId,
                AuditSnapshot.empty());
        try {
            PreparedTaskWrite prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
            Task task = requireTaskForUpdate(taskId, prepared);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.currentReviewer(task).filter(reviewer -> reviewer == actorId).isPresent()) {
                throw ApiException.forbidden();
            }
            if (!permission.canView(actorId, task)) {
                throw ApiException.forbidden();
            }
            if (task.getStatus() != TaskStatus.PENDING_REVIEW
                    && task.getStatus() != TaskStatus.TO_BE_CLOSED) {
                throw ApiException.stateConflict("只有待审核或待验收的任务可以被审核");
            }
            if (notifications != null) {
                notifications.requireCurrentRequest(task, requestNotificationId);
            }
            TaskStatus current = task.getStatus();
            boolean closing = current == TaskStatus.TO_BE_CLOSED;
            TaskStatus target = closing
                    ? (decision == ReviewDecision.ACCEPT ? TaskStatus.CLOSED : TaskStatus.IN_PROGRESS)
                    : (decision == ReviewDecision.ACCEPT ? TaskStatus.IN_PROGRESS : TaskStatus.REJECTED);
            int updated = repository.updateStatusIfCurrent(
                    taskId, current, target, target == TaskStatus.CLOSED ? time.now() : null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务已被其他审核人处理，未覆盖已完成的决定");
            }
            if (target == TaskStatus.CLOSED && handovers != null) handovers.lockPendingByTaskId(taskId).ifPresent(h -> h.invalidate(time.now()));
            if (notifications != null) {
                notifications.resolve(taskId, actorId, closing, decision);
            }
            audit.record(actorId, AuditAction.TASK_REVIEW, taskId,
                    before, before.put("status", target.name()));
            afterTaskWrite(taskId, actorId);
            return detail(actorId, taskId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 修改与重新提交 ───────────────────────────────────────────

    public TaskSubmissionResponse edit(long actorId, long taskId, TaskEditRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_UPDATE, taskId, AuditSnapshot.empty());
        try {
            PreparedTaskWrite prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
            Task task = requireTaskForUpdate(taskId, prepared);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.isCurrentResponsible(actorId, task)) {
                throw ApiException.forbidden();
            }
            if (task.getStatus() == TaskStatus.CLOSED || task.getStatus() == TaskStatus.TO_BE_CLOSED) {
                throw ApiException.stateConflict("已完成或待验收的任务不可再修改");
            }
            failure = failure.withBefore(before);
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            boolean allDay = request.allDay() == null ? task.isAllDay() : request.allDay();
            if (allDay) {
                startTime = time.withTimeOfDayFrom(startTime, task.getStartTime());
                endTime = time.withTimeOfDayFrom(endTime, task.getEndTime());
            }
            requireValidRange(startTime, endTime, allDay);
            boolean contentChanged = contentChanged(task, request, startTime, endTime, allDay);
            task.edit(request.name().trim(), normalizeDetail(request.detail()),
                    startTime, endTime, allDay);
            task.applyEffectiveEndTime(time.effectiveEnd(endTime, allDay));
            repository.save(task);
            if (contentChanged) {
                reviewReopener.afterEdit(taskId, actorId);
            }
            TaskDetailResponse savedDetail = detail(actorId, taskId);
            audit.record(actorId, AuditAction.TASK_UPDATE, taskId,
                    before, AuditSnapshots.task(task, null, null)
                            .put("status", savedDetail.status().name()));
            afterTaskWrite(taskId, actorId);
            return new TaskSubmissionResponse(savedDetail, null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    public TaskSubmissionResponse resubmit(long actorId, long taskId, TaskEditRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_RESUBMIT, taskId, AuditSnapshot.empty());
        try {
            PreparedTaskWrite prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
            Task task = requireTaskForUpdate(taskId, prepared);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.isCurrentResponsible(actorId, task)) {
                throw ApiException.forbidden();
            }
            failure = failure.withBefore(before);
            if (task.getStatus() != TaskStatus.REJECTED) {
                throw ApiException.stateConflict("只有已驳回的任务可以修改并重新提交");
            }
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            boolean allDay = request.allDay() == null ? task.isAllDay() : request.allDay();
            if (allDay) {
                startTime = time.withTimeOfDayFrom(startTime, task.getStartTime());
                endTime = time.withTimeOfDayFrom(endTime, task.getEndTime());
            }
            requireValidRange(startTime, endTime, allDay);
            task.edit(request.name().trim(), normalizeDetail(request.detail()),
                    startTime, endTime, allDay);
            task.applyEffectiveEndTime(time.effectiveEnd(endTime, allDay));
            repository.save(task);

            Long reviewer = permission.currentReviewer(task)
                    .orElseThrow(() -> ApiException.stateConflict("任务当前没有有效审核人"));
            boolean selfReview = reviewer == actorId;
            TaskStatus target = selfReview ? TaskStatus.IN_PROGRESS : TaskStatus.PENDING_REVIEW;
            int updated = repository.updateStatusIfCurrent(taskId, TaskStatus.REJECTED, target, null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，重新提交未生效");
            }
            if (notifications != null) {
                if (selfReview) {
                    notifications.approveImmediately(taskId, actorId);
                } else {
                    notifications.request(taskId, actorId, false);
                }
            }
            TaskDetailResponse savedDetail = detail(actorId, taskId);
            audit.record(actorId, AuditAction.TASK_RESUBMIT, taskId,
                    before, AuditSnapshots.task(task, null, null)
                            .put("status", target.name()));
            afterTaskWrite(taskId, actorId);
            return new TaskSubmissionResponse(savedDetail, null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 申请验收 ─────────────────────────────────────────────────

    public TaskDetailResponse terminate(long actorId, long taskId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_TERMINATE, taskId, AuditSnapshot.empty());
        try {
            PreparedTaskWrite prepared = writeLock.prepareTaskWrite(taskId, List.of(actorId));
            Task task = requireTaskForUpdate(taskId, prepared);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.isCurrentResponsible(actorId, task)) {
                throw ApiException.forbidden();
            }
            failure = failure.withBefore(before);
            if (task.getStatus() != TaskStatus.IN_PROGRESS) {
                throw ApiException.stateConflict("只有进行中的任务可以申请验收");
            }
            Long reviewer = permission.currentReviewer(task)
                    .orElseThrow(() -> ApiException.stateConflict("任务当前没有有效审核人"));
            boolean selfReview = reviewer == actorId;
            TaskStatus target = selfReview ? TaskStatus.CLOSED : TaskStatus.TO_BE_CLOSED;
            if (selfReview && handovers != null) handovers.lockPendingByTaskId(taskId).ifPresent(h -> h.invalidate(time.now()));
            Instant completedAt = selfReview ? time.now() : null;
            int updated = repository.updateStatusIfCurrent(
                    taskId, TaskStatus.IN_PROGRESS, target, completedAt);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，验收申请未生效");
            }
            if (notifications != null) {
                if (selfReview) {
                    notifications.completeImmediately(taskId, actorId);
                } else {
                    notifications.request(taskId, actorId, true);
                }
            }
            audit.record(actorId, AuditAction.TASK_TERMINATE, taskId,
                    before, before.put("status", target.name())
                            .put("completedTime", completedAt == null ? null : completedAt.toString()));
            afterTaskWrite(taskId, actorId);
            return detail(actorId, taskId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 完成率 ───────────────────────────────────────────────────

    public CompletionRateResponse completionRate(YearMonth month) {
        YearMonth target = month != null ? month : YearMonth.from(time.dateOf(time.now()));
        Instant from = time.startOfMonth(target);
        Instant to = time.startOfNextMonth(target);
        long completed = repository.countByStatusInWindow(TaskStatus.CLOSED, from, to);
        long executable = repository.countByStatusesInWindow(enteredExecution(), from, to);
        return CompletionRateResponse.of(target, completed, executable);
    }

    private List<TaskStatus> enteredExecution() {
        return Arrays.stream(TaskStatus.values())
                .filter(TaskStatus::enteredExecution)
                .toList();
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private Integer resolveCreationDepartment(long actorId, Integer requestedDepartmentId) {
        TaskOrganizationFacts.Person actor = organization.findPerson(actorId)
                .filter(TaskOrganizationFacts.Person::active)
                .orElseThrow(ApiException::forbidden);
        if (OrganizationHierarchy.isRootRole(actor.role())) {
            if (requestedDepartmentId == null) {
                throw ApiException.validation("departmentId", "创始人或管理员必须显式选择有效部门");
            }
            return requireActiveDepartment(requestedDepartmentId);
        }
        if (actor.departmentId() == null) {
            throw ApiException.validation("departmentId", "当前用户没有有效部门归属，不能创建或派发任务");
        }
        Integer ownDepartment = requireActiveDepartment(actor.departmentId());
        if (requestedDepartmentId != null && !requestedDepartmentId.equals(ownDepartment)) {
            throw ApiException.validation("departmentId", "普通用户只能使用本人当前有效部门");
        }
        return ownDepartment;
    }

    private Integer requireActiveDepartment(int departmentId) {
        if (hierarchy.activeDepartment(departmentId).isEmpty()) {
            throw ApiException.validation("departmentId", "所选部门不存在或已归档");
        }
        return departmentId;
    }

    private void requireCreatableBy(long actorId) {
        if (!permission.canCreate(actorId)) {
            throw ApiException.forbidden();
        }
    }

    private void requireAdministrator(long actorId) {
        TaskOrganizationFacts.Person actor = organization.findPerson(actorId)
                .filter(TaskOrganizationFacts.Person::active).orElse(null);
        if (actor == null || actor.role() != com.pandora.server.schema.Role.ADMIN) {
            throw ApiException.forbidden();
        }
    }

    private Task requireTask(long taskId) {
        return repository.findById(taskId).orElseThrow(ApiException::taskNotFound);
    }

    private Task requireTaskForUpdate(long taskId, PreparedTaskWrite prepared) {
        writeLock.lockTaskForWrite(taskId);
        Task task = repository.findByIdForUpdate(taskId).orElseThrow(ApiException::taskNotFound);
        writeLock.requireCurrentLocked(prepared, task);
        return task;
    }

    private void requireViewable(long actorId, Task task) {
        if (!permission.canView(actorId, task)) {
            throw ApiException.forbidden();
        }
    }

    private static int size(Collection<?> values) {
        return values == null ? 0 : values.size();
    }

    private List<Tag> validateInitialTags(List<Long> initialTagIds) {
        if (initialTagIds == null || initialTagIds.isEmpty()) {
            return List.of();
        }
        if (tagStore == null || tagTargetStore == null) {
            throw new IllegalStateException("初始标签需要标签仓储");
        }
        LinkedHashSet<Long> ordered = new LinkedHashSet<>();
        for (Long id : initialTagIds) {
            if (id == null || id <= 0) {
                throw ApiException.validation("initialTagIds", "初始标签标识必须为正整数");
            }
            ordered.add(id);
        }
        Map<Long, Tag> found = new LinkedHashMap<>();
        for (Tag tag : tagStore.findEnabledByIdsForUpdate(ordered)) {
            found.put(tag.getId(), tag);
        }
        if (found.size() != ordered.size()) {
            throw ApiException.validation("initialTagIds", "初始标签不存在或已停用");
        }
        List<Tag> selected = new ArrayList<>(ordered.size());
        for (Long id : ordered) {
            selected.add(found.get(id));
        }
        return List.copyOf(selected);
    }

    private void bindInitialTags(long taskId, List<Tag> selected) {
        if (selected.isEmpty()) {
            return;
        }
        for (int index = 0; index < selected.size(); index++) {
            tagTargetStore.save(new TagTarget(selected.get(index).getId(), TargetType.TASK,
                    taskId, index + 1L));
        }
        tagStore.flush();
    }

    private void requireValidRange(Instant startTime, Instant endTime) {
        if (endTime.isBefore(startTime)) {
            throw ApiException.validation("endTime", "结束时间不能早于开始时间");
        }
    }

    private void requireValidRange(Instant startTime, Instant endTime, boolean allDay) {
        if (!allDay) {
            requireValidRange(startTime, endTime);
            return;
        }
        if (time.dateOf(endTime).isBefore(time.dateOf(startTime))) {
            throw ApiException.validation("endTime", "截止日期不能早于开始日期");
        }
    }

    private static void requireValidQueryRange(Instant rangeStart, Instant rangeEnd) {
        if ((rangeStart == null) != (rangeEnd == null)) {
            throw ApiException.validation("请求参数校验失败", Map.of(
                    "rangeStart", "rangeStart 与 rangeEnd 必须成对提供",
                    "rangeEnd", "rangeStart 与 rangeEnd 必须成对提供"));
        }
        if (rangeStart != null && rangeStart.isAfter(rangeEnd)) {
            throw ApiException.validation("请求参数校验失败", Map.of(
                    "rangeStart", "rangeStart 不得晚于 rangeEnd",
                    "rangeEnd", "rangeStart 不得晚于 rangeEnd"));
        }
    }

    private static String normalizeKeyword(String keyword) {
        if (keyword == null) {
            return null;
        }
        String trimmed = keyword.trim();
        return trimmed.isEmpty() ? null : trimmed.toLowerCase(Locale.ROOT);
    }

    private boolean contentChanged(Task task, TaskEditRequest request,
                                   Instant startTime, Instant endTime, boolean allDay) {
        return !Objects.equals(task.getName(), request.name().trim())
                || !Objects.equals(task.getDetail(), normalizeDetail(request.detail()))
                || !Objects.equals(task.getStartTime(), startTime)
                || !Objects.equals(task.getEndTime(), endTime)
                || task.isAllDay() != allDay;
    }

    private static Instant apiInstant(OffsetDateTime value, String field) {
        if (value == null) {
            throw ApiException.validation(field, "时间不能为空");
        }
        return BusinessTime.requireMillisecondPrecision(value.toInstant(), field);
    }

    private String normalizeDetail(String detail) {
        if (detail == null) {
            return null;
        }
        String trimmed = detail.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private TaskDetailResponse.HandoverView pendingHandover(Task task, long viewerId) {
        if (handovers == null || task.getStatus() == TaskStatus.CLOSED) return null;
        return handovers.findByTaskIdAndStatus(task.getId(), com.pandora.server.schema.TaskHandoverRequest.Status.PENDING)
                .filter(h -> java.util.Objects.equals(h.getApplicantId(), task.getResponsibleUserId()))
                .map(h -> new TaskDetailResponse.HandoverView(h.getId(), h.getTargetResponsibleUserId(),
                        permission.currentReviewer(task).filter(id -> id == viewerId).isPresent()))
                .orElse(null);
    }
    private TaskDetailResponse toDetail(Task task, long viewerId) {
        TaskTimes times = TaskTimes.of(
                task.getStartTime(), task.getEndTime(), task.isAllDay(), time);
        return tags.detail(new TaskDetailResponse(
                task.getId(),
                task.getName(),
                task.getDetail(),
                task.getStatus(),
                task.getCreatorId(),
                task.getDepartmentId(),
                task.getResponsibleUserId(),
                times.startTime(),
                times.endTime(),
                task.getCompletedTime(),
                task.getCreatedTime(),
                taskUserService.listAssigneeIds(task.getId()),
                List.of(),
                task.isAllDay(),
                reviewEligible(task, viewerId),
                pendingHandover(task, viewerId)));
    }

    private boolean reviewEligible(Task task, long viewerId) {
        return permission.canReview(viewerId, task);
    }

    private TaskSummaryResponse summary(TaskListRow row) {
        TaskTimes times = TaskTimes.of(row.startTime(), row.endTime(), row.allDay(), time);
        return TaskSummaryResponse.of(row, times.startTime(), times.endTime());
    }
}
