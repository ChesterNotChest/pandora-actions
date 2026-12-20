package com.pandora.server.services.TaskUserModule;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.AdminAuditLogModule.AuditEvent;
import com.pandora.server.services.AdminAuditLogModule.AuditSnapshot;
import com.pandora.server.services.TagTargetModule.TagProjection;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskTimes;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.Paging;
import com.pandora.server.services.shared.organization.OrganizationFacts;


import com.pandora.server.services.*;
import com.pandora.server.services.NotificationModule.NotificationOperations;
import com.pandora.server.services.TaskUserService.AssigneeReplacement;
import static com.pandora.server.services.TaskUserService.PERSONAL_TOP_LIMIT;
import static com.pandora.server.services.TaskUserService.UPCOMING_HOME_LIMIT;





import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.PersonalTopTaskResponse;
import com.pandora.server.requests.PersonalTopTasksRequest;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.services.TaskModule.TaskPermission.TaskViewScope;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Collection;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 任务—用户关系模块的门面：关联人写入与读取、本人关联任务读取、个人十大任务名单。
 *
 * <p>本类持有事务边界，控制器只做请求接入。三条不变量：
 * <ol>
 *   <li><b>本服务不直接改写任务状态或调用审核。</b>关联人实际变化由任务门面按既有
 *       提交/审核规则重判；已完成或归档任务不允许写入关联人，本服务自身不回写状态。</li>
 *   <li><b>个人名单只改本人关系行的展示顺序。</b>不要求任务增改权限，不改变任务状态，
 *       不删除关联事实；取消展示只清空顺序。</li>
 *   <li><b>移除关联与清空展示顺序在同一个对象操作里完成</b>（{@link TaskUser#disable()}），
 *       调用方无法只做一半。</li>
 * </ol>
 *
 * <p>排序与分页口径沿用任务模块：本人关联任务复用
 * {@link TaskRepository#ORDER_BY} 的四项比较键，不另立第二套顺序。
 *
 * <p>见 openspec/specs/backend--task-user/spec.md 与
 * openspec/specs/frontend--field-personal-top-tasks/spec.md。
 */
@Component
public class TaskUserOperations {
    @org.springframework.beans.factory.annotation.Autowired
    private com.pandora.server.services.shared.ConditionalReadRevisions revisions;
    private void invalidateTaskReads() {
        if (revisions != null) revisions.mark(com.pandora.server.services.shared.ConditionalReadRevisions.Scope.TASKS);
    }

    /** 主页自动展示的条数，也是个人名单的上限。只作用于这两个场景。 */


    /** 首页「公司十大任务」的上限；与个人名单上限数值相同，但语义独立。 */


    /** 展示顺序的取值上限，与 {@code V17__task_user.sql} 的 CHECK 一致。 */
    private static final int MAX_DISPLAY_ORDER = 10;

    /**
     * 一次整组替换的结果。
     *
     * <p>{@code changed} 是<b>任务行锁内</b>比较替换前后有效集合的结论，调用方只能
     * 据此决定是否重新判定审核；不能在锁外再补一次「替换前」读取，那会在等锁期间
     * 漏掉其它事务已提交的关联变化。
     */


    private final TaskUserRepository repository;
    private final TaskRepository taskRepository;
    private final TaskPermission taskPermission;
    private final OrganizationFacts organizationFacts;
    private final BusinessTime time;
    private final UserLifecycleLockPort userLifecycleLock;
    private final TagProjection tags;
    private final AdminAuditRecorder audit;
    private final NotificationOperations notifications;
    private final TaskWriteDepartmentLock writeLock;

    @Autowired
    public TaskUserOperations(TaskUserRepository repository, TaskRepository taskRepository,
                           TaskPermission taskPermission, OrganizationFacts organizationFacts,
                           BusinessTime time, UserLifecycleLockPort userLifecycleLock, TagProjection tags,
                           AdminAuditRecorder audit, NotificationOperations notifications,
                           TaskWriteDepartmentLock writeLock) {
        this.notifications=notifications;
        this.repository = repository;
        this.taskRepository = taskRepository;
        this.taskPermission = taskPermission;
        this.organizationFacts = organizationFacts;
        this.time = time;
        this.userLifecycleLock = userLifecycleLock;
        this.tags = tags;
        this.audit = audit;
        this.writeLock = writeLock;
    }

    // ── 关联人 ───────────────────────────────────────────────────

    /**
     * 整组替换任务的关联人，并在任务行锁内判断集合是否真的变化。
     *
     * <p><b>锁序</b>：先按标识升序锁住本次涉及的输入用户与既有关联用户，再锁任务行，
     * 最后写 {@code task_user}。这与离职/职位变更的「用户 → task_user」同向；不允许
     * 先锁任务再锁用户，否则会与离职清理形成跨资源环。
     *
     * <p>锁用户前先用<b>投影快照</b>做权限与状态预检，不加载 {@link Task} 实体；任务行锁后
     * 再用带行锁的同一投影复核，防止等锁期间任务被关闭或归档。既有关联用户一并锁定，
     * 是为了让“本次要移除的旧关联”也参与同一锁序，而不是只锁请求里的新用户。
     *
     * <p><b>比较也在任务行锁内完成</b>：替换前集合来自加锁读取，替换后集合来自同一批
     * 被改写的行。若在调用本方法前先读集合，等锁期间别的编辑者可能已提交新的关联，
     * 重放就会把真实变化误判成原样、或把原样误判成变化。
     *
     * <p><b>锁覆盖复核</b>：锁后加锁读取可能看到等锁期间由别的编辑者新增的有效关联。
     * 该用户不在锁前 {@code affectedUserIds} 里，生命周期锁没有覆盖；先锁任务再补锁
     * 用户会与并发替换形成锁环，因此这里返回状态冲突让调用方重试。重试时新用户会进入
     * {@code affectedUserIds}，并在任务锁前拿到生命周期锁。
     *
     * <p>移除的关联<b>同时清空展示顺序</b>，个人名单不会残留已失效任务的顺序。
     * 重复提交同一用户按一条处理（幂等成功），不映射成唯一性冲突。
     *
     * @throws ApiException 任务不存在、无权限、任务已完成，或锁后出现未覆盖锁的新关联
     *                      （{@code STATE_CONFLICT}）
     */
    public AssigneeReplacement replaceAssignees(long actorId, long taskId, List<Long> userIds) {
        TaskAccessSnapshot snapshot = taskRepository.findAccessSnapshotById(taskId)
                .orElseThrow(ApiException::taskNotFound);
        if (!taskPermission.isCurrentResponsible(actorId, snapshot.departmentId(),
                snapshot.responsibleUserId())) {
            throw ApiException.forbidden();
        }
        if (snapshot.status() == TaskStatus.CLOSED || snapshot.status() == TaskStatus.TO_BE_CLOSED) {
            throw ApiException.stateConflict("已完成或待验收的任务不可修改关联人");
        }
        List<Long> lockedUserIds = affectedUserIds(taskId, userIds);
        var prepared = writeLock.prepareTaskWrite(taskId, () -> {
            List<Long> ids = new ArrayList<>(lockedUserIds);
            ids.add(actorId);
            return ids;
        });
        writeLock.lockTaskForWrite(taskId);

        TaskAccessSnapshot locked = taskRepository.findAccessSnapshotByIdForUpdate(taskId)
                .orElseThrow(ApiException::taskNotFound);
        writeLock.requireCurrentLocked(prepared, locked);
        if (!taskPermission.isCurrentResponsible(actorId, locked.departmentId(),
                locked.responsibleUserId())) {
            throw ApiException.forbidden();
        }
        if (locked.status() == TaskStatus.CLOSED || locked.status() == TaskStatus.TO_BE_CLOSED) {
            throw ApiException.stateConflict("已完成或待验收的任务不可修改关联人");
        }
        List<TaskUser> current = repository.findByTaskIdOrderByIdAscForUpdate(taskId);
        requireAssigneeLocksCoverCurrent(current, lockedUserIds);
        List<Long> before = activeIds(current);
        List<Long> after = writeAssignees(taskId, userIds, current);
        if (notifications != null) notifications.assigned(taskId,actorId,after.stream().filter(id -> !before.contains(id)).toList());
        // 修正编排末位（D8）由 TaskService.replaceAssignees 包装层经统一端口触达。
        return new AssigneeReplacement(after, !sameIds(before, after), before.size());
    }

    /**
     * 锁后复核：当前有效关联的用户必须都在锁前取得的生命周期锁集合内。
     *
     * <p>不在集合内的新用户是等锁期间新加进来的。此时补锁用户会违反
     * 「用户 → 任务」的既有锁序，与并发替换互相等待；拒绝本次写入并让调用方重试，
     * 比绕过生命周期锁直接改关系安全。
     */
    private static void requireAssigneeLocksCoverCurrent(List<TaskUser> current,
                                                         List<Long> lockedUserIds) {
        Set<Long> locked = new HashSet<>(lockedUserIds);
        for (TaskUser relation : current) {
            if (!relation.isDisabled() && !locked.contains(relation.getUserId())) {
                throw ApiException.stateConflict("关联人已变化，请重新提交");
            }
        }
    }

    /**
     * 按标识升序锁定本次替换涉及的用户：请求目标 + 既有关联人。
     *
     * <p>调用方必须已开启写事务。只锁非空标识；空标识仍由
     * {@link #requireUsersExist(List)} 报字段校验失败。
     */
    public void lockAssignees(List<Long> userIds) {
        if (userIds == null) {
            return;
        }
        userIds.stream()
                .filter(java.util.Objects::nonNull)
                .distinct()
                .sorted()
                .forEach(userLifecycleLock::lock);
    }

    /** 本次替换可能触碰的用户集合：目标用户与任务当前关联用户。 */
    private List<Long> affectedUserIds(long taskId, List<Long> userIds) {
        LinkedHashSet<Long> affected = new LinkedHashSet<>();
        if (userIds != null) {
            userIds.stream().filter(java.util.Objects::nonNull).forEach(affected::add);
        }
        affected.addAll(repository.findUserIdsByTaskId(taskId));
        return List.copyOf(affected);
    }

    public List<Long> usersForReplacementLock(long taskId, List<Long> userIds) {
        return affectedUserIds(taskId, userIds);
    }

    /**
     * 供任务创建入口在<b>同一事务</b>内调用：权限已由创建入口核验。
     *
     * <p>拆成独立方法而不是让创建入口直接操作关系表，是为了让「关联端不存在则整体失败」
     * 只有一处实现。创建入口必须先 {@link #lockAssignees(List) 锁目标用户}，再
     * {@link #requireUsersExist(List) 校验存在性} 并落库任务，保证与离职/职位变更串行；
     * 内存替身也能观察到的位置失败，而不是只依赖事务回滚。
     */
    public void assignForNewTask(long taskId, List<Long> userIds) {
        writeAssignees(taskId, userIds);
    }

    /** 校验关联人都存在；不存在时返回 {@code NOT_FOUND}，不动任何关系。 */
    public void requireUsersExist(List<Long> userIds) {
        if (userIds == null) {
            return;
        }
        for (Long userId : userIds) {
            if (userId == null) {
                throw ApiException.validation("assigneeUserIds", "关联人标识不能为空");
            }
            if (!organizationFacts.userExists(userId)) {
                throw ApiException.userNotFound();
            }
        }
    }

    /** 读取任务的关联人；核验任务查看权限。 */
    public List<Long> listAssigneeIds(long actorId, long taskId) {
        Task task = requireTask(taskId);
        if (!taskPermission.canView(actorId, task)) {
            throw ApiException.forbidden();
        }
        return listAssigneeIds(taskId);
    }

    /**
     * 读取任务的关联人标识，不做权限判定。
     *
     * <p>仅供已核验过查看权限的调用方使用（任务详情的装配）。
     */
    public List<Long> listAssigneeIds(long taskId) {
        return repository.findByTaskIdAndDisabledFalseOrderByIdAsc(taskId).stream()
                .map(TaskUser::getUserId)
                .toList();
    }

    /**
     * 按用户端读取完整有效关系集合（含未入选个人名单的关系）。
     *
     * <p>与 {@link #listAssigneeIds(long)} 构成规格要求的双向查询：同一条关系从任一端
     * 查询都必须出现，不因查询方向改变归属事实。本方法不做权限判定，供调用模块引用；
     * 对外接口未暴露他人的完整关联集合。
     */
    public List<Long> relatedTaskIdsOfUser(long userId) {
        return repository.findByUserIdAndDisabledFalseOrderByIdAsc(userId).stream()
                .map(TaskUser::getTaskId)
                .toList();
    }

    // ── 本人关联任务 ─────────────────────────────────────────────

    /**
     * 主页「个人关联任务」自动展示的前十条。
     *
     * <p>十条上限<b>只</b>作用于这个场景：候选读取与日周月视图都不受它限制。
     * 有效关联不足十条就返回实际条数，不伪造、不重复补足。任务状态如实返回 ——
     * 待审核与已驳回不会因为出现在这里而被显示成进行中或已完成。
     */
    public List<TaskSummaryResponse> homeTopTen(long actorId) {
        Page<TaskListRow> found = assignedRows(actorId, PageRequest.of(0, PERSONAL_TOP_LIMIT));
        return tags.summaries(found.getContent().stream()
                .map(this::summary)
                .toList());
    }

    /**
     * 首页「公司十大任务」：本人有效关联且可查看、状态为进行中、截止时间落在业务时区
     * （默认 +08:00）业务日今天或未来的任务，按截止时间升序、任务标识升序，最多十条。
     *
     * <p>「今天已过的时刻仍属于今天」：日期边界取业务日 {@code 00:00}，不是当前时刻。
     * 因此今天上午 8 点的任务在上午 10 点查询时仍然入选；昨天 23:59 的任务不入选。
     * 边界日来自 {@link BusinessTime}，与任务模块共用业务时区（默认 +08:00）。
     *
     * <p>只展示进行中任务，待审核、已驳回与已完成都不进入本场景；已完成、归档、
     * 关联失效或无查看权限同样排除。状态、日期、权限过滤与排序先于十条上限在同一条
     * SQL 内完成（过滤先于 limit），不足十条返回实际条数，不补假数据。
     *
     * <p>本方法<b>不改变</b> {@link #homeTopTen(long)}：左下「本人关联任务」仍按任务模块
     * 的四键排序（进行中优先），本方法只服务右上「公司十大任务」的截止时间口径。
     */
    public List<TaskSummaryResponse> upcomingHome(long actorId) {
        Instant from = time.startOfDay(time.dateOf(time.now()));
        TaskViewScope scope = taskPermission.viewScope(actorId);
        if (!scope.allowed()) {
            return List.of();
        }

        PageRequest limit = PageRequest.of(0, UPCOMING_HOME_LIMIT);
        List<TaskListRow> found = taskRepository.findUpcomingAssignedRowsFiltered(
                scope.kind() == TaskViewScope.Kind.ALL,
                scope.kind() == TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskViewScope.Kind.TEAM,
                scope.kind() == TaskViewScope.Kind.OWNER,
                scope.kind() == TaskViewScope.Kind.SELF_ANY,
                scope.departmentId() == null ? -1 : scope.departmentId(),
                scope.teamMemberIds(), actorId, from, limit);
        return tags.summaries(found.stream()
                .map(this::summary)
                .toList());
    }

    /**
     * 个人十大任务的候选：本人全部有效关联且可查看的任务，按分页返回。
     *
     * <p>不套用十条上限，也不因名单已满而截断 —— 名单上限只约束「已入选」，
     * 候选是选择的前提，截断它会让第十一条永远选不进来。
     */
    public PageResult<TaskSummaryResponse> candidateTasks(long actorId, int page, int size) {
        Paging.requireSafeOffset(page, size);
        Page<TaskListRow> found = assignedRows(actorId, PageRequest.of(page, size));
        List<TaskSummaryResponse> items = found.getContent().stream()
                .map(this::summary)
                .toList();
        return PageResult.of(tags.summaries(items), page, size, found.getTotalElements());
    }

    // ── 个人十大任务名单 ─────────────────────────────────────────

    /**
     * 本人已保存的名单，按展示顺序升序。
     *
     * <p>任务已完成或本人当前已无查看权限的条目不再展示；其关系行与展示顺序不在此清理。
     * 部门归档由部门归档事务中的 {@link TaskTopOrderService} 清空本部门任务顺序；
     * 显式移除关联仍按原合同清空顺序。
     */
    public List<PersonalTopTaskResponse> personalTop(long actorId) {
        List<PersonalTopTaskResponse> entries = new ArrayList<>();
        for (TaskUser relation : repository
                .findByUserIdAndDisplayOrderIsNotNullAndDisabledFalseOrderByDisplayOrderAsc(actorId)) {
            Task task = taskRepository.findById(relation.getTaskId()).orElse(null);
            if (task == null) {
                continue;
            }
            // 与详情共用同一个查看锚点判定。
            if (!taskPermission.canView(actorId, task)) {
                continue;
            }
            entries.add(new PersonalTopTaskResponse(
                    relation.getDisplayOrder(), summary(task)));
        }
        return tags.personal(entries);
    }

    /**
     * 摘要装配：全天任务先按业务日归整起止，再交给共享工厂。
     *
     * <p>本模块的四处摘要读取都走这里，避免各处各自判断全天标记。
     */
    private TaskSummaryResponse summary(Task task) {
        TaskTimes times = TaskTimes.of(
                task.getStartTime(), task.getEndTime(), task.isAllDay(), time);
        return TaskSummaryResponse.of(task, times.startTime(), times.endTime());
    }

    private TaskSummaryResponse summary(TaskListRow row) {
        TaskTimes times = TaskTimes.of(row.startTime(), row.endTime(), row.allDay(), time);
        return TaskSummaryResponse.of(row, times.startTime(), times.endTime());
    }

    /**
     * 整次替换本人名单。
     *
     * <p>提交的是目标状态：未列出的任务其顺序被清空，关联事实保留。任一条目不满足
     * 关联、权限、顺序唯一或十条上限时整次失败，原名单不变。
     *
     * <p>并发写入撞上 {@code (user_id, display_order)} 唯一约束时映射为
     * {@code STATE_CONFLICT}，而不是让数据库异常冒成 500。
     */
    public List<PersonalTopTaskResponse> replacePersonalTop(
            long actorId, List<PersonalTopTasksRequest.Entry> entries) {
        AuditEvent failure = AuditEvent.failure(actorId, AuditAction.PERSONAL_TOP_TASKS_UPDATE,
                actorId, AuditSnapshot.empty());
        try {
            List<PersonalTopTasksRequest.Entry> requested =
                    entries == null ? List.of() : List.copyOf(entries);
            validatePersonalTop(requested);

            java.util.Set<Integer> departmentIds = new java.util.TreeSet<>();
            List<Long> clearTaskIds = new java.util.ArrayList<>();
            for (PersonalTopTasksRequest.Entry entry : requested) {
                TaskUser relation = repository.findByTaskIdAndUserId(entry.taskId(), actorId)
                        .filter(candidate -> !candidate.isDisabled())
                        .orElseThrow(ApiException::assignmentNotFound);
                Task task = taskRepository.findById(entry.taskId())
                        .orElseThrow(ApiException::assignmentNotFound);
                if (!taskPermission.canView(actorId, task)) {
                    throw ApiException.forbidden();
                }
                departmentIds.add(task.getDepartmentId());
            }
            // 未列出的旧名单行只清仍属于有效任务的行；已归档任务关系保持原样。
            for (TaskUser relation : repository
                    .findByUserIdAndDisplayOrderIsNotNullAndDisabledFalseOrderByDisplayOrderAsc(actorId)) {
                Task task = taskRepository.findById(relation.getTaskId()).orElse(null);
                if (task != null) {
                    clearTaskIds.add(task.getId());
                    departmentIds.add(task.getDepartmentId());
                }
            }
            for (Integer departmentId : departmentIds) {
                writeLock.lockDepartmentForWrite(departmentId);
            }

            List<PersonalTopTaskResponse> previous = personalTop(actorId);
            AuditSnapshot before = personalTopSnapshot(previous);
            failure = failure.withBefore(before);
            try {
                // 先清空再逐条写入：替换语义下，未列出的条目必须被清掉；
                // 清空也避免了「先写 1 号槽、再写 2 号槽」与既有值互换时的临时冲突。
                if (!clearTaskIds.isEmpty()) {
                    repository.clearDisplayOrdersForTasks(actorId, clearTaskIds);
                    invalidateTaskReads();
                }
                for (PersonalTopTasksRequest.Entry entry : requested) {
                    int updated = repository.setDisplayOrder(
                            entry.taskId(), actorId, entry.displayOrder());
                    if (updated == 0) {
                        // 关系在读取与写入之间失效：整次提交失败，原名单保持。
                        throw ApiException.stateConflict("名单已被其他操作改动，本次提交未生效");
                    }
                    invalidateTaskReads();
                }
            } catch (DataIntegrityViolationException ex) {
                throw ApiException.stateConflict("展示顺序冲突，名单未改变");
            }
            List<PersonalTopTaskResponse> result = personalTop(actorId);
            audit.record(actorId, AuditAction.PERSONAL_TOP_TASKS_UPDATE, actorId,
                    before, personalTopSnapshot(result));
            return result;
        } catch (RuntimeException ex) {
            audit.failure(failure, ex);
            throw ex;
        }
    }

    /** 个人十大任务名单的安全快照：只保存数量与有序任务标识。 */
    private static AuditSnapshot personalTopSnapshot(List<PersonalTopTaskResponse> rows) {
        String ids = rows.stream()
                .map(row -> String.valueOf(row.task().id()))
                .collect(java.util.stream.Collectors.joining(","));
        return AuditSnapshot.of("taskCount", rows.size()).put("taskIds", ids);
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private void writeAssignees(long taskId, List<Long> userIds) {
        writeAssignees(taskId, userIds, repository.findByTaskIdOrderByIdAsc(taskId));
    }

    /**
     * 在同一批关系行上完成写入并返回替换后的有效集合。
     *
     * <p>调用方传入的 {@code existingRows} 必须是任务行锁内取得的当前行：写入与
     * 前后比较共用同一份数据，不能再按锁前快照或另一次普通读取判断「原来是谁」。
     */
    private List<Long> writeAssignees(long taskId, List<Long> userIds,
                                      List<TaskUser> existingRows) {
        // 先校验原始输入再拼接目标集合：空标识必须报 VALIDATION_FAILED，
        // 不能等到不可变集合复制时以 NullPointerException 冒成 500。
        requireUsersExist(userIds);
        List<Long> desired = distinct(userIds);

        Map<Long, TaskUser> existing = new LinkedHashMap<>();
        for (TaskUser relation : existingRows) {
            existing.put(relation.getUserId(), relation);
        }

        for (Long userId : desired) {
            TaskUser relation = existing.get(userId);
            if (relation == null) {
                relation = TaskUser.create(taskId, userId);
                repository.save(relation);
                invalidateTaskReads();
                existing.put(userId, relation);
            } else if (relation.isDisabled()) {
                // 重新关联复活同一行，不插入第二条同键记录。
                relation.enable();
                repository.save(relation);
                invalidateTaskReads();
            }
        }

        for (TaskUser relation : existing.values()) {
            if (!desired.contains(relation.getUserId()) && !relation.isDisabled()) {
                // disable() 同时清空展示顺序，见 TaskUser#disable 的说明。
                relation.disable();
                repository.save(relation);
                invalidateTaskReads();
            }
        }
        return activeIds(existing.values());
    }

    private static List<Long> activeIds(Collection<TaskUser> relations) {
        return relations.stream()
                .filter(relation -> !relation.isDisabled())
                .map(TaskUser::getUserId)
                .toList();
    }

    /** 关联人集合是否一致：顺序与重复不构成变化，只有成员变化才算编辑。 */
    private static boolean sameIds(List<Long> before, List<Long> after) {
        return new HashSet<>(before).equals(new HashSet<>(after));
    }

    /**
     * 去重但保持提交顺序：关联事实不因调用方重复写同一个标识而变成两条。
     */
    private static List<Long> distinct(List<Long> userIds) {
        if (userIds == null || userIds.isEmpty()) {
            return List.of();
        }
        Set<Long> unique = new LinkedHashSet<>(userIds);
        unique.remove(null);
        return List.copyOf(unique);
    }

    private void validatePersonalTop(List<PersonalTopTasksRequest.Entry> entries) {
        if (entries.size() > PERSONAL_TOP_LIMIT) {
            throw ApiException.validation("entries", "个人名单最多十条");
        }
        Set<Long> taskIds = new HashSet<>();
        Set<Integer> orders = new HashSet<>();
        for (PersonalTopTasksRequest.Entry entry : entries) {
            if (entry == null || entry.taskId() == null) {
                throw ApiException.validation("entries", "任务标识不能为空");
            }
            Integer order = entry.displayOrder();
            if (order == null || order < 1 || order > MAX_DISPLAY_ORDER) {
                throw ApiException.validation("entries", "展示顺序须在 1 到 10 之间");
            }
            if (!taskIds.add(entry.taskId())) {
                throw ApiException.validation("entries", "同一任务不能在名单中重复");
            }
            if (!orders.add(order)) {
                throw ApiException.validation("entries", "展示顺序不能重复");
            }
        }
    }

    private Task requireTask(long taskId) {
        return taskRepository.findById(taskId)
                .orElseThrow(ApiException::taskNotFound);
    }

    /**
     * 本人可见范围内的关联任务；可见范围为空时直接返回空页。
     *
     * <p>当前查看谓词、本人有效关联和归档边界进入同一条仓储查询，并在 count、
     * 排序和 limit 之前完成，不在分页结果上二次过滤。
     */
    private Page<TaskListRow> assignedRows(long actorId, Pageable pageable) {
        TaskViewScope scope = taskPermission.viewScope(actorId);
        if (!scope.allowed()) {
            return new PageImpl<>(List.of(), pageable, 0);
        }
        return taskRepository.findAssignedRowsFiltered(
                List.of(TaskStatus.values()), TaskStatus.IN_PROGRESS,
                scope.kind() == TaskViewScope.Kind.ALL,
                scope.kind() == TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskViewScope.Kind.TEAM,
                scope.kind() == TaskViewScope.Kind.OWNER,
                scope.kind() == TaskViewScope.Kind.SELF_ANY,
                scope.departmentId() == null ? -1 : scope.departmentId(),
                scope.teamMemberIds(), actorId, pageable);
    }
}
