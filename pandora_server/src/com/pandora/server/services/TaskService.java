package com.pandora.server.services;

import com.pandora.server.repositories.TaskListRow;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.requests.CompletionRateResponse;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskDetailResponse;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.requests.TaskSource;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TaskPermission.TaskViewScope;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.transaction.annotation.Transactional;

import java.time.Clock;
import java.time.LocalDateTime;
import java.time.YearMonth;
import java.util.Arrays;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Objects;
import java.util.Set;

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

    private static final String MISSING_REVIEWER_NOTICE =
            "任务需要上级审核，但系统中没有可用的审核人，任务将保持待审核";

    private final TaskRepository repository;
    private final TaskPermission permission;
    private final TaskActorFacts actorFacts;
    private final TaskReviewPolicy reviewPolicy;
    private final TaskUserService taskUserService;
    private final TaskHomeService taskHomeService;
    private final Clock clock;

    @Autowired
    public TaskService(TaskRepository repository,
                       TaskPermission permission,
                       TaskActorFacts actorFacts,
                       TaskReviewPolicy reviewPolicy,
                       TaskUserService taskUserService,
                       TaskHomeService taskHomeService,
                       Clock clock) {
        this.repository = repository;
        this.permission = permission;
        this.actorFacts = actorFacts;
        this.reviewPolicy = reviewPolicy;
        this.taskUserService = taskUserService;
        this.taskHomeService = taskHomeService;
        this.clock = clock;
    }

    /** 测试与既有内部装配兼容；生产装配使用含主页配置服务的构造器。 */
    public TaskService(TaskRepository repository,
                       TaskPermission permission,
                       TaskActorFacts actorFacts,
                       TaskReviewPolicy reviewPolicy,
                       TaskUserService taskUserService,
                       Clock clock) {
        this(repository, permission, actorFacts, reviewPolicy, taskUserService, null, clock);
    }

    // ── 创建 ─────────────────────────────────────────────────────

    /**
     * 创建任务。
     *
     * <p>初值由审核起始层决定：需要审核的进入待审核，不需要的进入进行中。
     * 「创建成功」不等于「审核通过」—— 默认所有有上级的职位创建任务都要审核。
     *
     * <p>可选关联人与任务创建同事务：先校验用户存在、再落任务、再写关联。
     * 校验放在落库之前，是为了让「关联端不存在则整体失败」不依赖事务回滚也能成立；
     * 落库之后的写入失败仍由 {@code @Transactional} 整体回滚。
     */
    @Transactional
    public TaskSubmissionResponse create(long actorId, TaskCreateRequest request) {
        requireCreatableBy(actorId);
        requireValidRange(request.startTime(), request.endTime());
        taskUserService.requireUsersExist(request.assigneeUserIds());

        boolean needsReview = reviewPolicy.requiresReview(actorFacts, actorId);
        TaskStatus initialStatus = needsReview ? TaskStatus.PENDING_REVIEW : TaskStatus.IN_PROGRESS;

        Task created = Task.create(
                request.name().trim(),
                normalizeDetail(request.detail()),
                actorId,
                request.startTime(),
                request.endTime(),
                initialStatus,
                LocalDateTime.now(clock));
        Task saved = repository.save(created);
        taskUserService.assignForNewTask(saved.getId(), request.assigneeUserIds());

        // 需要审核却没有人能审时，任务照旧创建并保持待审核，只把原因带回去。
        // 不自动通过，也不降级成无审核流程 —— 那两种做法都会让审核在无人察觉时消失。
        String notice = needsReview && !permission.hasAvailableReviewer(actorId)
                ? MISSING_REVIEWER_NOTICE
                : null;
        return new TaskSubmissionResponse(toDetail(saved, actorId), notice);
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

    @Transactional(readOnly = true)
    public PageResult<TaskSummaryResponse> list(long actorId,
                                                 Collection<TaskStatus> statuses,
                                                 String keyword,
                                                 LocalDateTime rangeStart,
                                                 LocalDateTime rangeEnd,
                                                 int page,
                                                 int size) {
        Paging.requireValid(page, size);
        if (rangeStart != null && rangeEnd != null && rangeEnd.isBefore(rangeStart)) {
            throw ApiException.validation("rangeEnd", "查询结束时间不能早于开始时间");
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

        String normalizedKeyword = keyword == null || keyword.isBlank() ? null : keyword.trim();
        List<Long> creatorIds = scope.creatorIds().isEmpty() ? List.of(-1L) : scope.creatorIds();
        List<Long> associatedIds = scope.associatedUserIds().isEmpty()
                ? List.of(-1L) : scope.associatedUserIds();
        Page<TaskListRow> found = repository.findSummariesFiltered(
                boundary, TaskStatus.IN_PROGRESS, normalizedKeyword, rangeStart, rangeEnd,
                scope.unrestricted(), creatorIds, associatedIds, pageable);

        List<TaskSummaryResponse> items = found.getContent().stream()
                .map(task -> TaskSummaryResponse.of(task, actorId))
                .toList();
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
     * 任务侧改变关联人：关联写入本身不碰状态，关联人变化后再执行一次提交判定。
     *
     * <p>两件事分开是规格口径的落点：{@code backend--task-user} 要求「写入关联
     * SHALL NOT 自行改变任务状态」，而 {@code backend--task} 要求已通过任务的
     * 关联人变更重新执行提交判定。前者的主体是关系写入，后者的主体是任务模块的
     * 重新判定 —— 关系写入保持状态中立，判定由任务侧在同一个事务里完成。
     *
     * <p>只有关联集合<b>真的</b>变了才重判：一次原样重放不该把已通过的任务送回待审核。
     */
    @Transactional
    public TaskDetailResponse replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        Task task = requireTask(taskId);
        Set<Long> before = new LinkedHashSet<>(taskUserService.listAssigneeIds(taskId));
        List<Long> after = taskUserService.replaceAssignees(actorId, taskId, userIds);
        boolean changed = !before.equals(new LinkedHashSet<>(after));

        if (changed && task.getStatus() == TaskStatus.IN_PROGRESS) {
            rejudgeApprovedTask(taskId, task.getCreatorId());
        }
        // 返回本次变更结果，而不是再走一次查看判定：增改权限已在写入前核验。
        // 若整组替换把自己移出关联，查看权限会随关联消失；此时再判查看会把这次
        // 合法的写入连同响应一起回滚成 403。
        return toDetail(requireTask(taskId), actorId);
    }

    /**
     * 已通过任务的关键内容变更后重新执行提交判定。
     *
     * <p>只有一个方向：进行中 → 待审核。不需要审核的创建者（管理员与创始人）
     * 不会再进入审核，已经待审核的也不在这里重复处理 —— 那两类路径各自已有入口。
     *
     * @return 是否真的把任务送回了待审核；不需要审核时为 {@code false}
     */
    private boolean rejudgeApprovedTask(long taskId, long creatorId) {
        if (!reviewPolicy.requiresReview(actorFacts, creatorId)) {
            return false;
        }
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.IN_PROGRESS, TaskStatus.PENDING_REVIEW, null);
        if (updated == 0) {
            // 读取与更新之间状态已变化：整次提交失败，关联写入随之回滚。
            throw ApiException.stateConflict("任务状态已变化，变更未生效");
        }
        return true;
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
        Task task = requireTask(taskId);
        if (!permission.canReview(actorId, task.getCreatorId())) {
            throw ApiException.forbidden();
        }
        if (task.getStatus() != TaskStatus.PENDING_REVIEW) {
            throw ApiException.stateConflict("只有待审核的任务可以被审核");
        }

        TaskStatus target = decision == ReviewDecision.ACCEPT
                ? TaskStatus.IN_PROGRESS
                : TaskStatus.REJECTED;
        // 完成时间传 null：驳回不是完成，写它就等于把驳回算进完成率的分子。
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.PENDING_REVIEW, target, null);
        if (updated == 0) {
            throw ApiException.stateConflict("任务已被其他审核人处理，未覆盖已完成的决定");
        }
        return detail(actorId, taskId);
    }

    /** 逻辑删除使用任务写权限，不改变审核状态与完成时间。 */
    @Transactional
    public void disable(long actorId, long taskId) {
        if (taskHomeService != null) taskHomeService.lockForTaskDeletion();
        Task task = requireTaskForUpdate(taskId);
        if (!permission.canEdit(actorId, task.getId(), task.getCreatorId())) {
            throw ApiException.forbidden();
        }
        task.disable();
        repository.save(task);
        if (taskHomeService != null) {
            taskHomeService.remove(taskId);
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
     * <p>重判为待审核时与 create/resubmit 一样返回 {@code notice}：没有可用上级账号时，
     * 调用方需要知道任务为什么停在待审核，而不是只看到一个状态变化。
     */
    @Transactional
    public TaskSubmissionResponse edit(long actorId, long taskId, TaskEditRequest request) {
        Task task = requireTaskForUpdate(taskId);
        if (!permission.canEdit(actorId, task.getId(), task.getCreatorId())) {
            throw ApiException.forbidden();
        }
        if (task.getStatus() == TaskStatus.CLOSED) {
            // 已关闭是终态。规格禁止其再次提交；改内容却不重审会留下「内容变了、
            // 状态仍是已关闭」的中间态，故一并不放行。该解释登记在 QUESTIONS.md。
            throw ApiException.stateConflict("已关闭的任务不可再修改");
        }
        requireValidRange(request.startTime(), request.endTime());

        boolean contentChanged = contentChanged(task, request);
        Set<Long> assigneesBefore = request.assigneeUserIds() == null
                ? Set.of()
                : new LinkedHashSet<>(taskUserService.listAssigneeIds(taskId));
        task.edit(request.name().trim(),
                normalizeDetail(request.detail()),
                request.startTime(),
                request.endTime());
        repository.save(task);

        boolean assigneesChanged = false;
        if (request.assigneeUserIds() != null) {
            List<Long> after = taskUserService.replaceAssignees(
                    actorId, taskId, request.assigneeUserIds());
            assigneesChanged = !assigneesBefore.equals(new LinkedHashSet<>(after));
        }

        boolean rejudged = (contentChanged || assigneesChanged)
                && task.getStatus() == TaskStatus.IN_PROGRESS
                && rejudgeApprovedTask(taskId, task.getCreatorId());

        String notice = rejudged && !permission.hasAvailableReviewer(task.getCreatorId())
                ? MISSING_REVIEWER_NOTICE
                : null;
        // 授权以写入前的关联事实为准；移除本人关联后仍返回本次操作结果。
        return new TaskSubmissionResponse(toDetail(requireTask(taskId), actorId), notice);
    }

    /**
     * 驳回后修改并重新提交。
     *
     * <p>保留同一任务标识与原文，按<b>提交时</b>创建者的职位与审核起始层重新判定去向。
     * 职位变化只影响之后的提交，不追溯改写已经通过、驳回或关闭的任务。
     */
    @Transactional
    public TaskSubmissionResponse resubmit(long actorId, long taskId, TaskEditRequest request) {
        Task task = requireTaskForUpdate(taskId);
        requireCreator(actorId, task);
        if (task.getStatus() != TaskStatus.REJECTED) {
            throw ApiException.stateConflict("只有已驳回的任务可以修改并重新提交");
        }
        requireValidRange(request.startTime(), request.endTime());

        task.edit(request.name().trim(),
                normalizeDetail(request.detail()),
                request.startTime(),
                request.endTime());
        repository.save(task);
        if (request.assigneeUserIds() != null) {
            taskUserService.replaceAssignees(actorId, taskId, request.assigneeUserIds());
        }

        boolean needsReview = reviewPolicy.requiresReview(actorFacts, task.getCreatorId());
        TaskStatus target = needsReview ? TaskStatus.PENDING_REVIEW : TaskStatus.IN_PROGRESS;
        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.REJECTED, target, null);
        if (updated == 0) {
            throw ApiException.stateConflict("任务状态已变化，重新提交未生效");
        }

        String notice = needsReview && !permission.hasAvailableReviewer(task.getCreatorId())
                ? MISSING_REVIEWER_NOTICE
                : null;
        return new TaskSubmissionResponse(detail(actorId, taskId), notice);
    }

    // ── 终止 ─────────────────────────────────────────────────────

    /**
     * 创建者终止进行中的任务，转为已关闭并记录完成时间。
     *
     * <p>只认创建者，管理员也不能替他人终止 —— 规格把「非创建者终止进行中任务」
     * 明确列为无权限。待审核、已驳回、已关闭都不经此路径进入完成状态。
     */
    @Transactional
    public TaskDetailResponse terminate(long actorId, long taskId) {
        Task task = requireTask(taskId);
        requireCreator(actorId, task);
        if (task.getStatus() != TaskStatus.IN_PROGRESS) {
            throw ApiException.stateConflict("只有进行中的任务可以被终止");
        }

        int updated = repository.updateStatusIfCurrent(
                taskId, TaskStatus.IN_PROGRESS, TaskStatus.CLOSED, LocalDateTime.now(clock));
        if (updated == 0) {
            throw ApiException.stateConflict("任务状态已变化，终止未生效");
        }
        return detail(actorId, taskId);
    }

    // ── 完成率 ───────────────────────────────────────────────────

    /**
     * 任务完成率，按东八区自然月统计。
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
        YearMonth target = month != null ? month : YearMonth.now(clock);
        LocalDateTime from = target.atDay(1).atStartOfDay();
        // 半开区间的右端取次月首日零点：不必构造「当月最后一刻」，
        // 月末边界也就不会因为列类型的时间精度而漏掉记录。
        LocalDateTime to = target.plusMonths(1).atDay(1).atStartOfDay();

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

    private void requireValidRange(LocalDateTime startTime, LocalDateTime endTime) {
        if (endTime.isBefore(startTime)) {
            throw ApiException.validation("endTime", "结束时间不能早于开始时间");
        }
    }

    private boolean contentChanged(Task task, TaskEditRequest request) {
        return !Objects.equals(task.getName(), request.name().trim())
                || !Objects.equals(task.getDetail(), normalizeDetail(request.detail()))
                || !Objects.equals(task.getStartTime(), request.startTime())
                || !Objects.equals(task.getEndTime(), request.endTime());
    }

    /** 空白详情归一为 {@code null}，使「没填」与「填了空白」在库中不是两种状态。 */
    private String normalizeDetail(String detail) {
        if (detail == null) {
            return null;
        }
        String trimmed = detail.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    /**
     * 来源：相对查看者算出的判定，不是任务的固有属性。
     *
     * <p>同一条上级派发的任务，对下级是公司任务、对上级本人是个人任务 ——
     * 这正是它不能是存储列的直接证据。摘要形状的同一派生见
     * {@link TaskSummaryResponse#of}，集合读取与本人关联任务读取共用它。
     */
    private TaskSource sourceFor(Task task, long viewerId) {
        return isCreator(viewerId, task) ? TaskSource.PERSONAL : TaskSource.COMPANY;
    }

    private TaskSummaryResponse toSummary(Task task, long viewerId) {
        return TaskSummaryResponse.of(task, viewerId);
    }

    private TaskDetailResponse toDetail(Task task, long viewerId) {
        return new TaskDetailResponse(
                task.getId(),
                task.getName(),
                task.getDetail(),
                task.getStatus(),
                sourceFor(task, viewerId),
                task.getCreatorId(),
                task.getStartTime(),
                task.getEndTime(),
                task.getCompletedTime(),
                task.getCreatedTime(),
                taskUserService.listAssigneeIds(task.getId()));
    }
}
