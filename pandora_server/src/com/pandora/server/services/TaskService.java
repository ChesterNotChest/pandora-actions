package com.pandora.server.services;

import com.pandora.server.repositories.TagRepository;
import com.pandora.server.repositories.TaskRepository;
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
import com.pandora.server.schema.Tag;
import com.pandora.server.schema.TagTarget;
import com.pandora.server.schema.TargetType;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TaskPermission.TaskViewScope;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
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

/**
 * 任务模块的门面：控制器进入任务领域的唯一入口，并持有事务边界。
 *
 * <p>本类同时承载实现 —— 任务的业务逻辑尚未复杂到需要拆出 {@code TaskModule}，
 * 按 {@code standard--backend-server-foundation}「逻辑不复杂时可以不拆」。
 * 拆分的判据是复杂度，不是文件数量。
 *
 * <p><b>状态只能经 {@link TaskRepository#updateStatusIfCurrent} 流转。</b>
 * 本类没有任何一处直接写 {@code status} 或 {@code completedTime}：那两列是状态机的
 * 产物，一旦允许普通赋值，某次编辑就会顺手把它们改掉，而状态前提也就无从核验。
 *
 * <p>见 openspec/specs/backend--task/spec.md。
 */
@Service
public class TaskService {

    @Autowired
    private com.pandora.server.repositories.TaskPinRepository pins;

    private final TaskRepository repository;
    private final TaskPermission permission;
    private final TaskActorFacts actorFacts;
    private final TaskReviewPolicy reviewPolicy;
    private final TaskUserService taskUserService;
    private final RelationLifecycleService relationLifecycle;
    private final BusinessTime time;
    private final TagProjection tags;
    private final TagRepository tagStore;
    private final AdminAuditRecorder audit;

    /** 编辑后的统一重新判定入口；与标签写入共用同一份状态规则。 */
    private final TaskReviewReopener reviewReopener;
    // Required in production; legacy direct-construction unit fixtures have no notification database.
    private final TaskNotificationService notifications;

    /** 修正编排统一端口（D8）：任务写入后经统一入口刷新收件关系；legacy 直构测试为 null。 */
    private final com.pandora.server.ports.OrganizationFactCorrection factCorrection;

    /** 既有直接构造测试兼容；生产装配使用带审计与标签仓储的构造器。 */
    @Deprecated
    public TaskService(TaskRepository repository,
                       TaskPermission permission,
                       TaskActorFacts actorFacts,
                       TaskReviewPolicy reviewPolicy,
                       TaskUserService taskUserService,
                       RelationLifecycleService relationLifecycle,
                       BusinessTime time, TagProjection tags) {
        this(repository, permission, actorFacts, reviewPolicy, taskUserService, relationLifecycle,
                time, tags, null, AdminAuditRecorder.NOOP, null, null);
    }

    public TaskService(TaskRepository repository,
                       TaskPermission permission,
                       TaskActorFacts actorFacts,
                       TaskReviewPolicy reviewPolicy,
                       TaskUserService taskUserService,
                       RelationLifecycleService relationLifecycle,
                       BusinessTime time, TagProjection tags,
                       TagRepository tagStore, AdminAuditRecorder audit) {
        this(repository, permission, actorFacts, reviewPolicy, taskUserService, relationLifecycle,
                time, tags, tagStore, audit, null, null);
    }

    /** Production wiring requires notifications; legacy isolated domain fixtures use the overload above. */
    @Autowired
    public TaskService(TaskRepository repository, TaskPermission permission, TaskActorFacts actorFacts,
                       TaskReviewPolicy reviewPolicy, TaskUserService taskUserService,
                       RelationLifecycleService relationLifecycle, BusinessTime time, TagProjection tags,
                       TagRepository tagStore, AdminAuditRecorder audit, TaskNotificationService notifications,
                       com.pandora.server.ports.OrganizationFactCorrection factCorrection) {
        this.notifications = notifications;
        this.factCorrection = factCorrection;
        this.repository = repository;
        this.permission = permission;
        this.actorFacts = actorFacts;
        this.reviewPolicy = reviewPolicy;
        this.taskUserService = taskUserService;
        this.relationLifecycle = relationLifecycle;
        this.time = time;
        this.tags = tags;
        this.tagStore = tagStore;
        this.audit = audit;
        this.reviewReopener = new TaskReviewReopener(repository, actorFacts, reviewPolicy, notifications);
    }

    /**
     * 修正编排统一端口（D8）：任务创建/实际变更/关联/标签/状态变化的写命令在同一写事务
     * 末位调用，对受影响人员（创建者 ∪ 当前有效关联人）刷新本任务收件关系。
     * legacy 直构测试装配（factCorrection 为 null）跳过。
     */
    private void afterTaskWrite(long taskId) {
        if (factCorrection == null) {
            return;
        }
        Task task = repository.findByIdAndDisabledFalse(taskId).orElse(null);
        if (task == null) {
            return;
        }
        java.util.LinkedHashSet<Long> affected = new java.util.LinkedHashSet<>();
        affected.add(task.getCreatorId());
        affected.addAll(taskUserService.activeAssigneeIds(taskId));
        factCorrection.taskWritten(taskId, affected);
    }

    // ── 创建 ─────────────────────────────────────────────────────

    /**
     * 创建任务。
     *
     * <p>初值由创建者当前职位决定：部门老总、团队长与员工进入待审核，
     * 管理员与创始人没有更高职位，进入进行中。「创建成功」不等于「审核通过」。
     *
     * <p>关联人、初始标签与任务创建同事务：先校验用户与标签存在、再落任务、
     * 再写关联与有序标记。校验放在落库之前，是为了让「关联端或标签不可用则整体
     * 失败」不依赖事务回滚也能成立；落库之后的写入失败仍由
     * {@code @Transactional} 整体回滚。
     *
     * <p>「创建时至少一个关联人」由请求体校验拦截
     * （{@link TaskCreateRequest} 的 {@code @NotNull} + {@code @Size(min = 1)}）；
     * 本方法保留对已给出关联人的存在性校验。
     */
    @Transactional
    public TaskSubmissionResponse create(long actorId, TaskCreateRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_CREATE, null, AuditSnapshot.empty());
        try {
            requireCreatableBy(actorId);
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            boolean allDay = request.allDayOrDefault();
            requireValidRange(startTime, endTime, allDay);
            // 标签先锁读再落任务：与标签删除串行，避免事务提交后留下指向已停用标签
            // 的有效关系。重复标识在锁读前按首次出现去重。
            List<Tag> selectedTags = validateInitialTags(request.initialTagIds());
            // 先锁目标用户再落任务：与离职/职位更新串行，避免创建事务在用户刚离职后
            // 仍写入一条指向已停用用户的有效关联。
            taskUserService.lockAssignees(request.assigneeUserIds());
            taskUserService.requireUsersExist(request.assigneeUserIds());

            boolean needsReview = reviewPolicy.requiresReview(actorFacts, actorId);
            TaskStatus initialStatus = needsReview ? TaskStatus.PENDING_REVIEW : TaskStatus.IN_PROGRESS;

            Task created = Task.create(
                    request.name().trim(),
                    normalizeDetail(request.detail()),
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
            if (notifications != null) {
                if (needsReview) notifications.request(saved.getId(),actorId,false);
                else notifications.approveImmediately(saved.getId(),actorId);
                notifications.assigned(saved.getId(),actorId,request.assigneeUserIds());
            }
            audit.record(actorId, AuditAction.TASK_CREATE, saved.getId(),
                    AuditSnapshot.empty(),
                    AuditSnapshots.task(saved, size(request.assigneeUserIds()),
                            selectedTags.size()));
            // 修正编排末位（D8）：任务写入经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(saved.getId());
            // 审核范围只看创建者职位，不查询系统里是否存在更高的实际账号。
            // notice 字段为响应形状保留，该路径不再生成缺审核人提示。
            return new TaskSubmissionResponse(toDetail(saved, actorId), null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 读取 ─────────────────────────────────────────────────────

    /**
     * 集合读取：按调用场景的状态边界过滤，再按任务查询口径排序。
     *
     * <p>可见范围在<b>查询里</b>收窄而不是取回后筛：后者会让被筛掉的条目占掉一页的
     * 名额，客户端拿到偏短的页、总数偏大，翻页时还会漏项。
     *
     * @param statuses 场景的状态边界；为空表示不限制状态
     */
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                  Collection<TaskStatus> statuses,
                                                  int page,
                                                  int size) {
        return list(actorId, statuses, null, null, null, page, size);
    }

    /**
     * 集合读取：状态、关键词与日期交集在同一查询内 AND，分页与 total 同源。
     *
     * <p>{@code keyword} 匹配任务名称/详情或有效关联人的姓名/账号；空白时不搜索。
     * 日期区间为闭区间交集，两端必须成对出现。旧的三参数 {@link #list(long, Collection, int, int)}
     * 仅把两个新条件留空，既有调用方不受影响。
     *
     * <p>摘要经 {@link TaskListRow} 投影取数，不加载详情等列表不需要的列；可见范围
     * 仍与过滤条件写在同一条查询里，分页和总数不会因为取回后再筛而错位。
     */
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                 Collection<TaskStatus> statuses,
                                                 String keyword,
                                                 Instant rangeStart,
                                                 Instant rangeEnd,
                                                 int page,
                                                 int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, false, page, size);
    }

    /**
     * 集合读取，可按「仅本人关联」再收窄。
     *
     * @param associatedOnly 为 true 时只保留当前操作者有效关联的任务（包括本人创建）；
     *                       该条件与权限范围、状态、关键词、日期交集一并 AND
     */
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                 Collection<TaskStatus> statuses,
                                                 String keyword,
                                                 Instant rangeStart,
                                                 Instant rangeEnd,
                                                 boolean associatedOnly,
                                                 int page,
                                                 int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd, associatedOnly, null, page, size);
    }

    /**
     * 集合读取，可再按目标人员的有效关联收窄。
     *
     * <p>目标人员由服务端重新校验：本人或管理员放行，其他职位只在严格下级时放行；
     * 目标不存在/停用返回 404。人员级放行之后仍 AND 查看者原有任务范围、状态、
     * 关键词、日期与逻辑删除条件，并用同一谓词产出 total。
     *
     * @param associatedUserId 目标人员；与 {@code associatedOnly} 互斥
     */
    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                 Collection<TaskStatus> statuses,
                                                 String keyword,
                                                 Instant rangeStart,
                                                 Instant rangeEnd,
                                                 boolean associatedOnly,
                                                 Long associatedUserId,
                                                 int page,
                                                 int size) {
        return list(actorId, statuses, keyword, rangeStart, rangeEnd,
                associatedOnly, associatedUserId, false, page, size);
    }

    /**
     * 集合读取，可再按「我的任务」收窄。
     *
     * <p>任务列表的默认口径是 {@code mineOnly=true}：只保留当前操作者创建的任务与
     * 当前操作者存在有效关联的任务。它仍 AND 既有可见范围，因此不会扩大任何人能看到的
     * 集合；下级创建且当前操作者既未创建也未关联的任务不再出现在默认列表里，
     * 需要审核这类任务时以 {@code mineOnly=false} 显式读取原可见范围。
     *
     * @param associatedUserId 目标人员；与 {@code associatedOnly} 互斥
     * @param mineOnly         为 true 时只保留我创建或我有效关联的任务
     */
    @Transactional(readOnly = true)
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
                associatedUserId, mineOnly, false, page, size);
    }

    @Transactional(readOnly = true)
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
        if (associatedUserId != null && associatedOnly) {
            throw ApiException.validation("请求参数校验失败", Map.of(
                    "associatedUserId", "associatedUserId 不能与 associatedOnly=true 同时使用",
                    "associatedOnly", "associatedOnly 不能与 associatedUserId 同时使用"));
        }
        Paging.requireValid(page, size);
        String normalizedKeyword = normalizeKeyword(keyword);
        requireValidQueryRange(rangeStart, rangeEnd);

        if (associatedUserId != null) {
            // 目标缺席/停用与“无权查看”必须区分：前者 404，后者 403。
            if (actorFacts.findUserFact(associatedUserId).isEmpty()) {
                throw ApiException.userNotFound();
            }
            if (!permission.canViewPersonCalendar(actorId, associatedUserId)) {
                throw ApiException.forbidden();
            }
        }

        List<TaskStatus> boundary = statuses == null || statuses.isEmpty()
                ? List.of(TaskStatus.values())
                : List.copyOf(statuses);
        PageRequest pageable = PageRequest.of(page, size);

        TaskViewScope scope = permission.viewScope(actorId);
        if (!scope.allowed()) {
            // 一条都看不到。此处直接返回空页，不去发一条 IN () 的查询：
            // 空集合的 IN 是语法上就说不通的比较，靠它的副作用表达「看不到任何任务」
            // 会让结果取决于数据库对空列表的处理。
            return PageResult.of(List.of(), page, size, 0);
        }

        // 受限分支的空集合补一个不存在的用户标识，避免构造空 IN ()；完全放行时
        // unrestricted 已使这两个分支恒真，补位值不会参与结果。
        List<Long> creatorIds = scope.creatorIds().isEmpty() ? List.of(-1L) : scope.creatorIds();
        List<Long> associatedIds = scope.associatedUserIds().isEmpty()
                ? List.of(-1L) : scope.associatedUserIds();
        List<Long> searchUserIds = normalizedKeyword == null ? List.of() : repository.findSearchPeople().stream()
                .filter(person -> TaskKeywordMatcher.matches(person, normalizedKeyword))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
        // 全天任务按业务日覆盖整天：请求区间外扩成两个日界参数，供 SQL 与
        // 非全天任务的原时刻判据并行使用（见 ALL_DAY_RANGE_FILTER）。
        Instant rangeDayStart = rangeStart == null ? null : time.startOfDay(time.dateOf(rangeStart));
        Instant rangeDayEndExclusive = rangeEnd == null
                ? null : time.startOfDay(time.dateOf(rangeEnd).plusDays(1));
        boolean usePins = personalOrder && associatedUserId == null && !associatedOnly;
        Page<TaskListRow> found;
        if (usePins) {
            found = searchUserIds.isEmpty()
                    ? pins.findSummaryRowsFilteredPinned(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedOnly,
                        mineOnly, actorId, pageable)
                    : pins.findSummaryRowsWithPeopleFilteredPinned(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, searchUserIds, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedOnly,
                        mineOnly, actorId, pageable);
        } else if (associatedUserId == null) {
            found = searchUserIds.isEmpty()
                    ? repository.findSummaryRowsFiltered(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedOnly,
                        mineOnly, actorId, pageable)
                    : repository.findSummaryRowsWithPeopleFiltered(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, searchUserIds, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedOnly,
                        mineOnly, actorId, pageable);
        } else {
            found = searchUserIds.isEmpty()
                    ? repository.findSummaryRowsForTargetFiltered(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedUserId,
                        mineOnly, actorId, pageable)
                    : repository.findSummaryRowsWithPeopleForTargetFiltered(
                        boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, searchUserIds, rangeStart, rangeEnd,
                        rangeDayStart, rangeDayEndExclusive,
                        scope.unrestricted(), creatorIds, associatedIds, associatedUserId,
                        mineOnly, actorId, pageable);
        }

        List<TaskSummaryResponse> items = found.getContent().stream()
                .map(this::summary)
                .toList();
        items = tags.summaries(items);
        if (usePins && !items.isEmpty()) {
            var pinnedIds = pins.findByUserIdAndTaskIdInAndDisabledFalse(
                    actorId, items.stream().map(TaskSummaryResponse::id).toList()).stream()
                    .map(com.pandora.server.schema.TaskPin::getTaskId).collect(java.util.stream.Collectors.toSet());
            items = items.stream().map(item -> item.withPinned(pinnedIds.contains(item.id()))).toList();
        }
        return PageResult.of(items, page, size, found.getTotalElements());
    }

    /** 单对象详情读取。 */
    @Transactional(readOnly = true)
    public TaskDetailResponse detail(long actorId, long taskId) {
        Task task = requireTask(taskId);
        // 先按标识取出再判权限：不存在的任务返回「不存在」，存在但无权返回「无权限」，
        // 两者的 code 不同，且无权限的文案不透露任务内容。
        requireViewable(actorId, task);
        return toDetail(task, actorId);
    }

    // ── 关联人 ───────────────────────────────────────────────────

    /**
     * 改变关联人也算编辑：集合真的变了就重新判定，需要审核则回到待审核。
     *
     * <p>原样重放（提交的集合与库内一致）不构成编辑，不改变状态；否则任何一次
     * 表单提交都会把已通过的任务送回审核。待审核、已驳回与不需要审核的创建者
     * 由 {@link TaskReviewReopener} 各自保持不变。
     *
     * <p>集合是否变化由 {@link TaskUserService#replaceAssignees} 在任务行锁内比较：
     * 如果在调用前先读「替换前」集合，等锁期间提交的关联变化会被漏判，重审可能不触发。
     *
     * <p>已完成与待验收任务的关联写入由 {@link TaskUserService#replaceAssignees}
     * 拒绝；逻辑删除仍走独立的禁用入口，不经过这里。
     */
    @Transactional
    public TaskDetailResponse replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_ASSIGNEES_REPLACE, taskId, AuditSnapshot.empty());
        try {
            TaskUserService.AssigneeReplacement replacement =
                    taskUserService.replaceAssignees(actorId, taskId, userIds);
            if (replacement.changed()) {
                reviewReopener.afterEdit(taskId,actorId);
            }
            // 返回本次变更结果，而不是再走一次查看判定：增改权限已在写入前核验。
            // 若整组替换把自己移出关联，查看权限会随关联消失；此时再判查看会把这次
            // 合法的写入连同响应一起回滚成 403。重审可能已改写状态，所以重新读取。
            Task task = requireTask(taskId);
            int afterCount = taskUserService.listAssigneeIds(taskId).size();
            audit.record(actorId, AuditAction.TASK_ASSIGNEES_REPLACE, taskId,
                    AuditSnapshot.of("assigneeCount", replacement.beforeCount()),
                    AuditSnapshots.task(task, afterCount, null));
            // 修正编排末位（D8）：关联变化经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(taskId);
            return toDetail(task, actorId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 审核 ─────────────────────────────────────────────────────

    /**
     * 审核：接受或驳回。
     *
     * <p>资格独立核验 —— 严格高于创建者职位，不由矩阵的增改准则、也不由关联事实授予。
     * 状态转换走条件更新：并发下只有一个请求能改成功，另一个得到状态冲突。
     */
    @Transactional
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision) {
        return review(actorId,taskId,decision,null);
    }

    @Transactional
    public TaskDetailResponse review(long actorId, long taskId, ReviewDecision decision, Long requestNotificationId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_REVIEW, taskId,
                AuditSnapshot.empty());
        try {
            Task task = requireTaskForUpdate(taskId);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.canReview(actorId, task.getCreatorId())) {
                throw ApiException.forbidden();
            }
            if (requestNotificationId != null && !permission.canView(actorId, taskId, task.getCreatorId())) {
                throw ApiException.forbidden();
            }
            if (task.getStatus() != TaskStatus.PENDING_REVIEW
                    && task.getStatus() != TaskStatus.TO_BE_CLOSED) {
                throw ApiException.stateConflict("只有待审核或待验收的任务可以被审核");
            }

            if (notifications != null) notifications.requireCurrentRequest(task,requestNotificationId);
            TaskStatus current = task.getStatus();
            boolean closing = current == TaskStatus.TO_BE_CLOSED;
            TaskStatus target = closing
                    ? (decision == ReviewDecision.ACCEPT ? TaskStatus.CLOSED : TaskStatus.IN_PROGRESS)
                    : (decision == ReviewDecision.ACCEPT ? TaskStatus.IN_PROGRESS : TaskStatus.REJECTED);
            // 仅验收审批通过记录完成时间；其他审核结果均不是完成。
            int updated = repository.updateStatusIfCurrent(
                    taskId, current, target, target == TaskStatus.CLOSED ? time.now() : null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务已被其他审核人处理，未覆盖已完成的决定");
            }
            if (notifications != null) notifications.resolve(taskId,actorId,closing,decision);
            audit.record(actorId, AuditAction.TASK_REVIEW, taskId,
                    before, before.put("status", target.name()));
            // 修正编排末位（D8）：状态变化经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(taskId);
            return detail(actorId, taskId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 逻辑删除使用任务写权限，不改变审核状态与完成时间。
     *
     * <p>已完成任务是生命周期终点，但仍可逻辑删除；终态约束只禁止内容、关联与
     * 状态被改写，不扩大成禁止删除。
     *
     * <p><b>状态门槛</b>：待审核、已驳回与待验收仍在审核流转中，删除会绕开审核链路，
     * 因此一律拒绝并给出状态冲突。先判权再判状态，避免无权用户借错误码探测任务。
     */
    @Transactional
    public void disable(long actorId, long taskId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_DISABLE, taskId, AuditSnapshot.empty());
        try {
            Task task = requireTaskForUpdate(taskId);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.canEdit(actorId, task.getId(), task.getCreatorId())) {
                throw ApiException.forbidden();
            }
            failure = failure.withBefore(before);
            if (task.getStatus() == TaskStatus.PENDING_REVIEW
                    || task.getStatus() == TaskStatus.REJECTED
                    || task.getStatus() == TaskStatus.TO_BE_CLOSED) {
                throw ApiException.stateConflict("待审核、已驳回与待验收的任务不能删除");
            }
            task.disable();
            repository.save(task);
            // 删除不是“读时过滤”：同一事务内停用关系并释放个人名单顺序槽。
            relationLifecycle.disableTaskRelationsForTask(taskId);
            audit.record(actorId, AuditAction.TASK_DISABLE, taskId,
                    before, before.put("disabled", true));
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 修改 ─────────────────────────────────────────────────────

    /**
     * 一般编辑：改名称、详情与起止时间，<b>不改状态</b>。
     *
     * <p>已通过的任务在关键内容变更后重新执行一次提交判定；待审核与已驳回不在此重判 ——
     * 后者要走「修改并重新提交」入口，否则一般编辑就成了绕过审核的后门。
     *
     * <p><b>读取用行锁</b>：实体的整行 UPDATE 会带上 status 与 completedTime，
     * 普通读取后再 save 会用旧值覆盖并发提交的审核／终止结果。行锁让编辑事务与
     * 状态写入互斥；提交后的状态写入会基于新状态重新判定。
     *
     * <p>重判只看创建者当前职位，不查询实际上级账号，也不生成缺审核人提示。
     */
    @Transactional
    public TaskSubmissionResponse edit(long actorId, long taskId, TaskEditRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_UPDATE, taskId, AuditSnapshot.empty());
        try {
            Task task = requireTaskForUpdate(taskId);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            if (!permission.canEdit(actorId, task.getId(), task.getCreatorId())) {
                throw ApiException.forbidden();
            }
            failure = failure.withBefore(before);
            if (task.getStatus() == TaskStatus.CLOSED || task.getStatus() == TaskStatus.TO_BE_CLOSED) {
                // 已完成是生命周期终点：内容、关联与状态都不能再被改写。
                // 逻辑删除走独立入口，不受这条编辑限制。
                throw ApiException.stateConflict("已完成或待验收的任务不可再修改");
            }
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            // 三态：缺省保持原值，避免旧客户端编辑全天任务时静默摘掉标记。
            boolean allDay = request.allDay() == null ? task.isAllDay() : request.allDay();
            // 全天任务的时分不可编辑，日期取请求值、时分取库内原值。详情只返回归整边界，
            // 若把回传值直接写库，库里保存的原始时分就会被清零（design D2）。
            if (allDay) {
                startTime = time.withTimeOfDayFrom(startTime, task.getStartTime());
                endTime = time.withTimeOfDayFrom(endTime, task.getEndTime());
            }
            requireValidRange(startTime, endTime, allDay);

            boolean contentChanged = contentChanged(task, request, startTime, endTime, allDay);
            task.edit(request.name().trim(),
                    normalizeDetail(request.detail()),
                    startTime,
                    endTime,
                    allDay);
            task.applyEffectiveEndTime(time.effectiveEnd(endTime, allDay));
            repository.save(task);

            if (contentChanged) {
                reviewReopener.afterEdit(taskId,actorId);
            }

            // notice 字段为响应形状保留；关键内容变更的重判不再依赖实际上级账号。
            TaskDetailResponse savedDetail = detail(actorId, taskId);
            audit.record(actorId, AuditAction.TASK_UPDATE, taskId,
                    before, AuditSnapshots.task(task, null, null)
                            .put("status", savedDetail.status().name()));
            // 修正编排末位（D8）：实际变更经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(taskId);
            return new TaskSubmissionResponse(savedDetail, null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /**
     * 驳回后修改并重新提交。
     *
     * <p>保留同一任务标识与原文，按<b>提交时</b>创建者的当前职位重新判定去向。
     * 职位变化只影响之后的提交，不追溯改写已经通过、驳回或关闭的任务。
     *
     * <p><b>读取用行锁</b>：重提会改内容，随后以旧状态做条件转换。若只做普通读取，
     * Hibernate 在条件更新前 flush 实体时会把读取到的 REJECTED 一并写回，两个并发
     * 重提都可能通过条件更新并先后覆盖内容。先取行锁，锁后重新核对创建者与状态，
     * 后到者读到的就是已提交的 PENDING_REVIEW，只能得到状态冲突。
     */
    @Transactional
    public TaskSubmissionResponse resubmit(long actorId, long taskId, TaskEditRequest request) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_RESUBMIT, taskId, AuditSnapshot.empty());
        try {
            Task task = requireTaskForUpdate(taskId);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            requireCreator(actorId, task);
            failure = failure.withBefore(before);
            if (task.getStatus() != TaskStatus.REJECTED) {
                throw ApiException.stateConflict("只有已驳回的任务可以修改并重新提交");
            }
            Instant startTime = apiInstant(request.startTime(), "startTime");
            Instant endTime = apiInstant(request.endTime(), "endTime");
            boolean allDay = request.allDay() == null ? task.isAllDay() : request.allDay();
            // 同一般编辑：全天任务只允许换日期，时分沿用库内原值。
            if (allDay) {
                startTime = time.withTimeOfDayFrom(startTime, task.getStartTime());
                endTime = time.withTimeOfDayFrom(endTime, task.getEndTime());
            }
            requireValidRange(startTime, endTime, allDay);

            task.edit(request.name().trim(),
                    normalizeDetail(request.detail()),
                    startTime,
                    endTime,
                    allDay);
            task.applyEffectiveEndTime(time.effectiveEnd(endTime, allDay));
            repository.save(task);

            boolean needsReview = reviewPolicy.requiresReview(actorFacts, task.getCreatorId(), actorId);
            TaskStatus target = needsReview ? TaskStatus.PENDING_REVIEW : TaskStatus.IN_PROGRESS;
            int updated = repository.updateStatusIfCurrent(
                    taskId, TaskStatus.REJECTED, target, null);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，重新提交未生效");
            }

            if (notifications != null) {
                if (needsReview) notifications.request(taskId,actorId,false);
                else notifications.approveImmediately(taskId,actorId);
            }
            // notice 字段为响应形状保留；重新提交不再依赖实际上级账号。
            TaskDetailResponse savedDetail = detail(actorId, taskId);
            audit.record(actorId, AuditAction.TASK_RESUBMIT, taskId,
                    before, AuditSnapshots.task(task, null, null)
                            .put("status", target.name()));
            // 修正编排末位（D8）：重新提交经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(taskId);
            return new TaskSubmissionResponse(savedDetail, null);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 终止 ─────────────────────────────────────────────────────

    /**
     * 创建者申请验收进行中的任务，进入待验收；上级通过后才记录完成时间。
     *
     * <p>只认创建者，管理员也不能替他人终止 —— 规格把「非创建者终止进行中任务」
     * 明确列为无权限。待审核、已驳回、已完成都不经此路径进入完成状态。
     */
    @Transactional
    public TaskDetailResponse terminate(long actorId, long taskId) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.TASK_TERMINATE, taskId, AuditSnapshot.empty());
        try {
            Task task = requireTaskForUpdate(taskId);
            AuditSnapshot before = AuditSnapshots.task(task, null, null);
            requireCreator(actorId, task);
            failure = failure.withBefore(before);
            if (task.getStatus() != TaskStatus.IN_PROGRESS) {
                throw ApiException.stateConflict("只有进行中的任务可以申请验收");
            }

            boolean needsReview = reviewPolicy.requiresReview(actorFacts, task.getCreatorId(), actorId);
            TaskStatus target = needsReview ? TaskStatus.TO_BE_CLOSED : TaskStatus.CLOSED;
            Instant completedAt = needsReview ? null : time.now();
            int updated = repository.updateStatusIfCurrent(
                    taskId, TaskStatus.IN_PROGRESS, target, completedAt);
            if (updated == 0) {
                throw ApiException.stateConflict("任务状态已变化，验收申请未生效");
            }
            if (notifications != null) {
                if (needsReview) notifications.request(taskId, actorId, true);
                else notifications.completeImmediately(taskId, actorId);
            }
            audit.record(actorId, AuditAction.TASK_TERMINATE, taskId,
                    before, before.put("status", target.name())
                            .put("completedTime", completedAt == null ? null : completedAt.toString()));
            // 修正编排末位（D8）：状态变化经统一端口刷新受影响人员的收件关系。
            afterTaskWrite(taskId);
            return detail(actorId, taskId);
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    // ── 完成率 ───────────────────────────────────────────────────

    /**
     * 任务完成率，按业务时区（默认 +08:00）自然月统计。
     *
     * <p>任务以<b>结束时间</b>归属月份，不按创建时间：一项上月创建、本月截止的任务
     * 计入本月，因为它本月才该完成。跨月后自然切到新月份，不使用滚动 30 天窗口。
     *
     * <p>分母为零时返回「不适用」而不是 0% —— 见
     * {@link CompletionRateResponse#of} 的说明。
     *
     * @param month 统计月份；传 {@code null} 取当前自然月
     */
    @Transactional(readOnly = true)
    public CompletionRateResponse completionRate(YearMonth month) {
        YearMonth target = month != null ? month : YearMonth.from(time.dateOf(time.now()));
        Instant from = time.startOfMonth(target);
        // 半开区间的右端取次月首日零点：不必构造「当月最后一刻」，
        // 月末边界也就不会因为列类型的时间精度而漏掉记录。
        Instant to = time.startOfNextMonth(target);

        long completed = repository.countByStatusInWindow(TaskStatus.CLOSED, from, to);
        long executable = repository.countByStatusesInWindow(enteredExecution(), from, to);
        return CompletionRateResponse.of(target, completed, executable);
    }

    /**
     * 「已进入执行阶段」的状态集合。
     *
     * <p>从枚举自身取而不是在这里列一遍：它是 {@link TaskStatus#enteredExecution()}
     * 的同一条判据，抄第二份就会在状态增减时只改一处。
     */
    private List<TaskStatus> enteredExecution() {
        return Arrays.stream(TaskStatus.values())
                .filter(TaskStatus::enteredExecution)
                .toList();
    }

    private static int size(Collection<?> values) {
        return values == null ? 0 : values.size();
    }

    /**
     * 校验并去重初始标签，保持首次出现顺序。
     *
     * <p>标签目录对所有已登录用户开放；这里只校验存在/启用与标识合法性，不授予
     * 标签管理或任务创建权限，也不创建标签。失败发生在任务行落库之前。
     */
    private List<Tag> validateInitialTags(List<Long> initialTagIds) {
        if (initialTagIds == null || initialTagIds.isEmpty()) {
            return List.of();
        }
        if (tagStore == null) {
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

    /** 在同一创建事务内按选择顺序建立任务标签关系；显式 flush 保证响应可读。 */
    private void bindInitialTags(long taskId, List<Tag> selected) {
        if (selected.isEmpty()) {
            return;
        }
        for (int index = 0; index < selected.size(); index++) {
            tagStore.save(new TagTarget(selected.get(index).getId(), TargetType.TASK,
                    taskId, index + 1L));
        }
        tagStore.flush();
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private Task requireTask(long taskId) {
        return repository.findByIdAndDisabledFalse(taskId)
                .orElseThrow(ApiException::taskNotFound);
    }

    /**
     * 以行锁读取任务，供内容编辑在「读取 → 校验 → 修改 → 提交」全程持有。
     *
     * <p>锁的持有者是本方法所在的事务：调用方必须处于 {@code @Transactional} 内。
     */
    private Task requireTaskForUpdate(long taskId) {
        return repository.findByIdAndDisabledFalseForUpdate(taskId)
                .orElseThrow(ApiException::taskNotFound);
    }

    private void requireViewable(long actorId, Task task) {
        if (!permission.canView(actorId, task.getId(), task.getCreatorId())) {
            throw ApiException.forbidden();
        }
    }

    /**
     * 创建者就是操作者本人，因此「能否创建」就是矩阵里创建者准则的判定：
     * 任何职位都可以创建任务，被拦截的职位不能。
     *
     * <p>请求体里的关联人不参与这里：创建资格不能由调用方通过把自己列进关联人改变。
     */
    private void requireCreatableBy(long actorId) {
        if (!permission.canCreate(actorId)) {
            throw ApiException.forbidden();
        }
    }

    private void requireCreator(long actorId, Task task) {
        if (!isCreator(actorId, task)) {
            throw ApiException.forbidden();
        }
    }

    private boolean isCreator(long actorId, Task task) {
        return task.getCreatorId() != null && task.getCreatorId() == actorId;
    }

    private void requireValidRange(Instant startTime, Instant endTime) {
        if (endTime.isBefore(startTime)) {
            throw ApiException.validation("endTime", "结束时间不能早于开始时间");
        }
    }

    /**
     * 起止校验：全天任务按业务**日**比较，其余按绝对时刻。
     *
     * <p>全天任务只表达「哪几天」，同一天内的时分先后不构成逆序；跨日仍要求
     * 结束日不早于开始日。
     */
    private void requireValidRange(Instant startTime, Instant endTime, boolean allDay) {
        if (!allDay) {
            requireValidRange(startTime, endTime);
            return;
        }
        if (time.dateOf(endTime).isBefore(time.dateOf(startTime))) {
            throw ApiException.validation("endTime", "截止日期不能早于开始日期");
        }
    }

    /**
     * 查询日期区间：两端成对，且起始不晚于结束。
     *
     * <p>查询区间与任务自身的起止时间约束分开：前者是请求参数，后者是写入校验。
     */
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

    /** 关键词只做 trim；空串等价于不搜索。大小写归一由 SQL 的 LOWER 与本地替身共同保证。 */
    private static String normalizeKeyword(String keyword) {
        if (keyword == null) {
            return null;
        }
        String trimmed = keyword.trim();
        return trimmed.isEmpty() ? null : trimmed.toLowerCase(Locale.ROOT);
    }

    /** 比较已归一后的写入值，避免全天任务把「回传的归整边界」误判成内容变更。 */
    private boolean contentChanged(Task task, TaskEditRequest request,
                                   Instant startTime, Instant endTime, boolean allDay) {
        return !Objects.equals(task.getName(), request.name().trim())
                || !Objects.equals(task.getDetail(), normalizeDetail(request.detail()))
                || !Objects.equals(task.getStartTime(), startTime)
                || !Objects.equals(task.getEndTime(), endTime)
                || task.isAllDay() != allDay;
    }

    /** API 时刻必须是带偏移的 ISO-8601，归一为 UTC 毫秒。 */
    private static Instant apiInstant(OffsetDateTime value, String field) {
        if (value == null) {
            throw ApiException.validation(field, "时间不能为空");
        }
        return BusinessTime.requireMillisecondPrecision(value.toInstant(), field);
    }

    /** 空白详情归一为 {@code null}，使「没填」与「填了空白」在库中不是两种状态。 */
    private String normalizeDetail(String detail) {
        if (detail == null) {
            return null;
        }
        String trimmed = detail.trim();
        return trimmed.isEmpty() ? null : trimmed;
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
                times.startTime(),
                times.endTime(),
                task.getCompletedTime(),
                task.getCreatedTime(),
                taskUserService.listAssigneeIds(task.getId()),
                java.util.List.of(),
                task.isAllDay(),
                reviewEligible(task, viewerId)));
    }

    /**
     * 审核入口投影：只对待审核/待验收、非本人且当前组织范围内合格的查看者返回 true。
     *
     * <p>它只收窄界面动作，不是审核授权；审核写入仍由 {@link TaskPermission#canReview}
     * 在写事务中重新判定。本人和不可审核状态短路，避免无意义的组织查询。
     */
    private boolean reviewEligible(Task task, long viewerId) {
        TaskStatus status = task.getStatus();
        if (status != TaskStatus.PENDING_REVIEW && status != TaskStatus.TO_BE_CLOSED) {
            return false;
        }
        if (task.getCreatorId() == viewerId) {
            return false;
        }
        return permission.canReview(viewerId, task.getCreatorId());
    }

    /** 摘要装配：全天任务先按业务日归整时刻，再交给共享工厂。 */
    private TaskSummaryResponse summary(TaskListRow row) {
        TaskTimes times = TaskTimes.of(row.startTime(), row.endTime(), row.allDay(), time);
        return TaskSummaryResponse.of(row, times.startTime(), times.endTime());
    }
}
