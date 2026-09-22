package com.pandora.server.services;

import com.pandora.server.repositories.JournalEntryRepository;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AccessTarget;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.JournalDtos;
import com.pandora.server.schema.JournalEntry;
import com.pandora.server.schema.PermissionEntity.PermissionOp;
import com.pandora.server.schema.PermissionEntity.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskDtos;
import com.pandora.server.schema.TaskPriority;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.schema.User;
import com.pandora.server.schema.UserDtos;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * 任务 —— 增删改查、可见范围、主页板块、视图。
 *
 * <p>两个贯穿性的事实：
 * <ul>
 *   <li><b>来源是算出来的。</b>由「创建者是谁」与「当前用户是谁」决定，
 *       表里没有这一列</li>
 *   <li><b>进度是算出来的。</b>由挂在该任务下的日志条条数得出，
 *       任务自身没有进度字段</li>
 * </ul>
 */
@Service
public class TaskService {

    /** 主页每个板块最多展示十条。 */
    private static final int PANEL_LIMIT = 10;

    private final TaskRepository taskRepository;
    private final TaskUserRepository taskUserRepository;
    private final JournalRepository journalRepository;
    private final JournalEntryRepository journalEntryRepository;
    private final UserRepository userRepository;
    private final RolePermissionRepository rolePermissionRepository;
    private final PermissionService permissionService;
    private final OrgService orgService;
    private final ViewAssembler assembler;

    public TaskService(TaskRepository taskRepository,
                       TaskUserRepository taskUserRepository,
                       JournalRepository journalRepository,
                       JournalEntryRepository journalEntryRepository,
                       UserRepository userRepository,
                       RolePermissionRepository rolePermissionRepository,
                       PermissionService permissionService,
                       OrgService orgService,
                       ViewAssembler assembler) {
        this.taskRepository = taskRepository;
        this.taskUserRepository = taskUserRepository;
        this.journalRepository = journalRepository;
        this.journalEntryRepository = journalEntryRepository;
        this.userRepository = userRepository;
        this.rolePermissionRepository = rolePermissionRepository;
        this.permissionService = permissionService;
        this.orgService = orgService;
        this.assembler = assembler;
    }

    // ── 读 ────────────────────────────────────────────────────────

    /** 当前用户可见的任务，按时间优先级排序。 */
    @Transactional(readOnly = true)
    public List<TaskDtos.TaskView> listVisible(User actor) {
        List<Task> visible = visibleTasks(actor);
        visible.sort(timePriorityOrder());
        return assemble(visible, actor, false);
    }

    @Transactional(readOnly = true)
    public TaskDtos.TaskView get(User actor, Long taskId) {
        Task task = requireTask(taskId);
        permissionService.require(actor, PermissionResource.TASK, PermissionOp.VIEW,
                targetOf(task), "查看该任务");
        return assemble(List.of(task), actor, true).get(0);
    }

    /**
     * 主页的四个板块。
     *
     * <p>两个维度：「他人派发 / 自己创建」×「高 / 低」。
     *
     * <p><b>「他人派发给当前用户」＝ 关联人里有当前用户，且创建者不是他。</b>
     * 这是 {@code home-dashboard} 的「分区归属」一句的字面口径 ——
     * 派发在这里就是「被写进关联人」（见 {@link #replaceAssignees}）。
     *
     * <p>⚠️ 判据不能简写成「创建者不是当前用户」。可见范围与派发是两件事：
     * {@link #visibleTaskIds} 对 {@code hie} 把下级并进了 scope，于是下级自建的
     * 私人待办、下级派给另一个下级的任务，对上级<b>都可见</b> —— 但它们从未
     * 派发给这个上级，不该落进上方的两格。可见只是「能看到」，够不上「派给我」。
     *
     * <p>因此会出现既不在任何一格里的任务（对我可见，但既不是我建的、也没派给
     * 我）。这是有意的：四格不重不漏指的是<b>进了格子的那些</b>归属唯一，
     * 不是「凡可见者必进格子」。
     *
     * <p>下面两格仍是<b>当前用户自己创建</b>的任务，判据只看创建者 ——
     * 故一名上级派发出去的任务会落在<b>下方</b>两格（创建者是他本人），
     * 哪怕关联人里没有他。这是需求方明确确认的预期行为。
     */
    @Transactional(readOnly = true)
    public TaskDtos.HomePanels homePanels(User actor) {
        List<Task> all = visibleTasks(actor);
        all.sort(timePriorityOrder());

        // 派发给我的：经「任务—用户关系」关联到我。取 ACTIVE 的那一批，
        // 与 visibleTaskIds 里 relatedToMe 的口径一致 —— 解除派发是置 DISABLED，
        // 解除之后就不该再算派给我。
        Set<Long> assignedToMe = taskUserRepository
                .findByUserIdAndRecordStatus(actor.getId(), RecordStatus.ACTIVE)
                .stream().map(TaskUser::getTaskId).collect(Collectors.toSet());

        List<Task> dispatchedHigh = new ArrayList<>();
        List<Task> dispatchedLow = new ArrayList<>();
        List<Task> createdHigh = new ArrayList<>();
        List<Task> createdLow = new ArrayList<>();

        for (Task t : all) {
            boolean mine = Objects.equals(t.getCreatorId(), actor.getId());
            boolean dispatchedToMe = !mine && assignedToMe.contains(t.getId());
            if (!mine && !dispatchedToMe) {
                continue;
            }
            boolean high = t.getPriority() == TaskPriority.HIGH;
            List<Task> bucket = mine
                    ? (high ? createdHigh : createdLow)
                    : (high ? dispatchedHigh : dispatchedLow);
            if (bucket.size() < PANEL_LIMIT) {
                bucket.add(t);
            }
        }

        return new TaskDtos.HomePanels(
                assemble(dispatchedHigh, actor, false),
                assemble(dispatchedLow, actor, false),
                assemble(createdHigh, actor, false),
                assemble(createdLow, actor, false));
    }

    /**
     * 视图（日历）。以任务为呈现内容，按日期组织。
     *
     * <p>排期<b>只做呈现</b>：这里没有、也不会有任何改动排期的接口 ——
     * 对任务的改动发生在任务上。
     *
     * <p>每条任务进**它覆盖的每一天**，而不是只进一个「归桶日」。需求方明确
     * 要求「点某一天应命中所有 start ≤ 那天 ≤ end 的任务」—— 一条跨 21→27
     * 的任务，在这七天里任意一天点进去都该看到它。
     *
     * <p>原先按「开始时间所在的那一天，否则结束时间那一天」归入**单一**日桶，
     * 带来两个后果，都被这一改修掉：跨越某天的任务在别的日子点不到；以及从
     * 上月开始、本月结束的任务整个月都不出现（归桶日落在上月，不在本月）。
     */
    @Transactional(readOnly = true)
    public TaskDtos.CalendarMonth calendar(User actor, int year, int month) {
        LocalDate first = LocalDate.of(year, month, 1);
        LocalDate last = first.withDayOfMonth(first.lengthOfMonth());

        List<Task> visible = visibleTasks(actor);
        Map<LocalDate, List<Task>> byDay = new LinkedHashMap<>();
        for (LocalDate d = first; !d.isAfter(last); d = d.plusDays(1)) {
            byDay.put(d, new ArrayList<>());
        }
        for (Task t : visible) {
            for (LocalDate d = first; !d.isAfter(last); d = d.plusDays(1)) {
                if (covers(t, d)) {
                    byDay.get(d).add(t);
                }
            }
        }

        List<TaskDtos.CalendarDay> days = new ArrayList<>();
        for (Map.Entry<LocalDate, List<Task>> e : byDay.entrySet()) {
            List<Task> list = e.getValue();
            list.sort(timePriorityOrder());
            days.add(new TaskDtos.CalendarDay(e.getKey().toString(), assemble(list, actor, false)));
        }
        return new TaskDtos.CalendarMonth(year, month, days);
    }

    /**
     * 任务是否覆盖某一天（闭区间）。
     *
     * <p>两个时间各有缺失时的退化：只有开始时间 → 就那一天；只有结束时间 →
     * 也是那一天（否则它会在日历上彻底消失）；两个都没有 → 不覆盖任何一天。
     */
    private boolean covers(Task task, LocalDate day) {
        LocalDate start = task.getStartTime() == null ? null : task.getStartTime().toLocalDate();
        LocalDate end = task.getEndTime() == null ? null : task.getEndTime().toLocalDate();
        if (start == null && end == null) {
            return false;
        }
        if (start == null) {
            return end.equals(day);
        }
        if (end == null) {
            return start.equals(day);
        }
        return !day.isBefore(start) && !day.isAfter(end);
    }

    // ── 写 ────────────────────────────────────────────────────────

    /** 新建任务。公司成员均可创建，不因职位高低而被排除。 */
    @Transactional
    public TaskDtos.TaskView create(User actor, TaskDtos.CreateTaskRequest req) {
        // task:edit 五行里最低是 crt（仅创建者）—— 创建者就是本人，故必然放行。
        // 仍走一次判定，使「放行由矩阵决定」这条要求在这里也成立。
        permissionService.require(actor, PermissionResource.TASK, PermissionOp.EDIT,
                AccessTarget.createdBy(actor.getId()), "创建任务");

        LocalDateTime now = LocalDateTime.now();
        Task task = new Task();
        task.setName(req.name());
        task.setDetail(req.detail());
        task.setPriority(TaskPriority.of(req.priority()));
        task.setCreatorId(actor.getId());
        task.setStartTime(req.startTime());
        task.setEndTime(req.endTime());
        task.setStatus(TaskStatus.IN_PROGRESS);
        task.setRecordStatus(RecordStatus.ACTIVE);
        task.setCreatedAt(now);
        task.setUpdatedAt(now);
        Task saved = taskRepository.save(task);

        replaceAssignees(saved.getId(), req.assigneeIds(), now);
        return assemble(List.of(saved), actor, true).get(0);
    }

    @Transactional
    public TaskDtos.TaskView update(User actor, Long taskId, TaskDtos.UpdateTaskRequest req) {
        Task task = requireTask(taskId);
        permissionService.require(actor, PermissionResource.TASK, PermissionOp.EDIT,
                targetOf(task), "修改该任务");

        if (req.name() != null && !req.name().isBlank()) {
            task.setName(req.name());
        }
        if (req.detail() != null) {
            task.setDetail(req.detail());
        }
        if (req.priority() != null && !req.priority().isBlank()) {
            task.setPriority(TaskPriority.of(req.priority()));
        }
        if (req.startTime() != null) {
            task.setStartTime(req.startTime());
        }
        if (req.endTime() != null) {
            task.setEndTime(req.endTime());
        }
        task.setUpdatedAt(LocalDateTime.now());
        taskRepository.save(task);

        if (req.assigneeIds() != null) {
            replaceAssignees(taskId, req.assigneeIds(), LocalDateTime.now());
        }
        return assemble(List.of(task), actor, true).get(0);
    }

    /**
     * 删除任务 —— <b>逻辑删除</b>。不调用任何物理删除，数据访问层也没有那个方法。
     */
    @Transactional
    public void disable(User actor, Long taskId) {
        Task task = requireTask(taskId);
        permissionService.require(actor, PermissionResource.TASK, PermissionOp.EDIT,
                targetOf(task), "删除该任务");
        task.setRecordStatus(RecordStatus.DISABLED);
        task.setUpdatedAt(LocalDateTime.now());
        taskRepository.save(task);
    }

    /**
     * 标记完成。<b>只有创建者能标记。</b>
     *
     * <p>完成是<b>动作</b>不是状态：它把状态转为「已关闭」，并记下完成时间。
     * 不存在第三种状态。
     */
    @Transactional
    public TaskDtos.TaskView finish(User actor, Long taskId) {
        Task task = requireTask(taskId);
        if (!Objects.equals(task.getCreatorId(), actor.getId())) {
            throw ApiException.forbidden("只有任务的创建者能标记完成");
        }
        if (task.getStatus() == TaskStatus.CLOSED) {
            throw ApiException.badRequest("该任务已经是已关闭状态");
        }
        LocalDateTime now = LocalDateTime.now();
        task.setStatus(TaskStatus.afterFinish());
        task.setFinishedAt(now);
        task.setUpdatedAt(now);
        taskRepository.save(task);
        return assemble(List.of(task), actor, true).get(0);
    }

    /** 重新打开。同样限创建者 —— 关闭与打开是同一件事的两个方向。 */
    @Transactional
    public TaskDtos.TaskView reopen(User actor, Long taskId) {
        Task task = requireTask(taskId);
        if (!Objects.equals(task.getCreatorId(), actor.getId())) {
            throw ApiException.forbidden("只有任务的创建者能重新打开");
        }
        task.setStatus(TaskStatus.IN_PROGRESS);
        task.setFinishedAt(null);
        task.setUpdatedAt(LocalDateTime.now());
        taskRepository.save(task);
        return assemble(List.of(task), actor, true).get(0);
    }

    // ── 可见范围 ──────────────────────────────────────────────────

    /**
     * 当前用户可见的任务。
     *
     * @see #visibleTaskIds(User)
     */
    @Transactional(readOnly = true)
    public List<Task> visibleTasks(User actor) {
        Set<Long> ids = visibleTaskIds(actor);
        if (ids.isEmpty()) {
            return new ArrayList<>();
        }
        return taskRepository.findAll().stream()
                .filter(t -> t.getRecordStatus().isActive() && ids.contains(t.getId()))
                .collect(Collectors.toCollection(ArrayList::new));
    }

    /**
     * 可见任务的 id。
     *
     * <p>判据来自矩阵里 {@code task:view} 那一列该职位的取值：
     * <ul>
     *   <li>{@code mng} → 全部任务</li>
     *   <li>{@code hie} → 创建者是本人或本人的下级，或关联人中有本人或本人的下级</li>
     *   <li>其余准则 → 按 {@link PermissionService#allows} 逐条判定</li>
     * </ul>
     * 这里不写死「管理员看全部」这类分支，而是先取到准则再分派 —— 矩阵改了，
     * 本方法不需要改。
     */
    @Transactional(readOnly = true)
    public Set<Long> visibleTaskIds(User actor) {
        List<Task> active = taskRepository.findByRecordStatusOrderByIdDesc(RecordStatus.ACTIVE);
        Set<Long> relatedToMe = taskUserRepository
                .findByUserIdAndRecordStatus(actor.getId(), RecordStatus.ACTIVE)
                .stream().map(TaskUser::getTaskId).collect(Collectors.toSet());

        Set<Long> scope = new LinkedHashSet<>();
        scope.add(actor.getId());
        scope.addAll(orgService.subordinateIds(actor.getId()));

        Set<Long> visible = new LinkedHashSet<>();
        for (Task t : active) {
            boolean byCreator = t.getCreatorId() != null && scope.contains(t.getCreatorId());
            boolean byRelated = relatedToMe.contains(t.getId())
                    || relatedUsersInScope(t.getId(), scope);
            if (byCreator || byRelated) {
                visible.add(t.getId());
                continue;
            }
            // 兜底：走完整判定。当前矩阵下这一步对 hie 是冗余的，
            // 但矩阵改成一个更宽的准则时，这里不必跟着改。
            if (permissionService.allows(actor, PermissionResource.TASK, PermissionOp.VIEW,
                    targetOf(t, relatedToMe.contains(t.getId())))) {
                visible.add(t.getId());
            }
        }
        return visible;
    }

    private boolean relatedUsersInScope(Long taskId, Set<Long> scope) {
        return taskUserRepository.findByTaskIdAndRecordStatus(taskId, RecordStatus.ACTIVE)
                .stream().anyMatch(tu -> scope.contains(tu.getUserId()));
    }

    // ── 装配 ──────────────────────────────────────────────────────

    /**
     * 排序：<b>时间优先级</b>。
     *
     * <p>口径不在规格里，取值见仓库根 {@code QUESTIONS.md} 的 Q-44：
     * 依次比较 ① 进行中先于已关闭 ② 结束时间近者先 ③ 优先级高者先
     * ④ 创建时间新者先 —— 第四项是兜底，使排序稳定可复现。
     */
    public static Comparator<Task> timePriorityOrder() {
        return Comparator
                .comparing((Task t) -> t.getStatus() == TaskStatus.CLOSED)
                .thenComparing(t -> t.getEndTime() == null ? LocalDateTime.MAX : t.getEndTime())
                .thenComparing(t -> t.getPriority() == TaskPriority.LOW)
                .thenComparing(t -> t.getCreatedAt() == null ? LocalDateTime.MIN : t.getCreatedAt(),
                        Comparator.reverseOrder());
    }

    private List<TaskDtos.TaskView> assemble(List<Task> tasks, User actor, boolean withEntries) {
        if (tasks.isEmpty()) {
            return List.of();
        }
        List<Long> taskIds = tasks.stream().map(Task::getId).toList();

        Map<Long, String> userNames = userRepository.findAll().stream()
                .collect(Collectors.toMap(User::getId, User::getName, (a, b) -> a));

        Map<Long, List<Long>> assigneesByTask = new LinkedHashMap<>();
        taskUserRepository.findByTaskIdInAndRecordStatus(taskIds, RecordStatus.ACTIVE)
                .forEach(tu -> assigneesByTask.computeIfAbsent(tu.getTaskId(), k -> new ArrayList<>())
                        .add(tu.getUserId()));

        List<JournalEntry> allEntries = journalEntryRepository
                .findByTaskIdInAndRecordStatus(taskIds, RecordStatus.ACTIVE);
        Map<Long, List<JournalEntry>> entriesByTask = new LinkedHashMap<>();
        allEntries.forEach(e -> entriesByTask.computeIfAbsent(e.getTaskId(), k -> new ArrayList<>())
                .add(e));

        List<TaskDtos.TaskView> out = new ArrayList<>(tasks.size());
        for (Task t : tasks) {
            List<UserDtos.NamedRef> assignees = assigneesByTask
                    .getOrDefault(t.getId(), List.of()).stream()
                    .map(id -> new UserDtos.NamedRef(id, userNames.getOrDefault(id, "")))
                    .toList();

            List<JournalEntry> entries = entriesByTask.getOrDefault(t.getId(), List.of());
            List<JournalDtos.JournalEntryView> entryViews = withEntries
                    ? entries.stream()
                    .sorted(Comparator.comparing(JournalEntry::getCreatedAt,
                            Comparator.nullsLast(Comparator.naturalOrder())))
                    .map(e -> assembler.toEntryView(e, t.getName()))
                    .toList()
                    : List.of();

            out.add(assembler.toTaskView(
                    t,
                    userNames.getOrDefault(t.getCreatorId(), ""),
                    assignees,
                    entries.size(),
                    entryViews,
                    actor.getId()));
        }
        return out;
    }

    /** 资源侧的判定事实。 */
    public AccessTarget targetOf(Task task) {
        return targetOf(task, false);
    }

    private AccessTarget targetOf(Task task, boolean alreadyLoadedRelated) {
        Set<Long> related = alreadyLoadedRelated
                ? Set.of()
                : taskUserRepository.findByTaskIdAndRecordStatus(task.getId(), RecordStatus.ACTIVE)
                .stream().map(TaskUser::getUserId).collect(Collectors.toCollection(LinkedHashSet::new));
        return AccessTarget.of(task.getCreatorId(), related);
    }

    private Task requireTask(Long taskId) {
        return taskRepository.findById(taskId)
                .filter(t -> t.getRecordStatus().isActive())
                .orElseThrow(() -> ApiException.notFound("任务不存在"));
    }

    /**
     * 重设关联人。多对多，解除<b>不删行</b>，只置关联行为 DISABLED。
     *
     * <p>「上级向下级派发任务」就落在这里：把下级写进关联人即可，
     * <b>无需对方确认</b>。而该任务对下级算「公司」、对上级本人算「个人」——
     * 因为来源看的是创建者，不是关联人。
     */
    private void replaceAssignees(Long taskId, List<Long> userIds, LocalDateTime now) {
        if (userIds == null) {
            return;
        }
        Set<Long> wanted = new HashSet<>(userIds);

        Map<Long, TaskUser> existing = new HashMap<>();
        taskUserRepository.findByTaskIdAndRecordStatus(taskId, RecordStatus.ACTIVE)
                .forEach(tu -> existing.put(tu.getUserId(), tu));

        for (Long userId : wanted) {
            if (existing.containsKey(userId)) {
                continue;
            }
            TaskUser link = taskUserRepository.findById(new TaskUser.Key(taskId, userId))
                    .orElseGet(() -> {
                        TaskUser fresh = new TaskUser(taskId, userId);
                        fresh.setCreatedAt(now);
                        return fresh;
                    });
            link.setRecordStatus(RecordStatus.ACTIVE);
            link.setUpdatedAt(now);
            taskUserRepository.save(link);
        }
        for (Map.Entry<Long, TaskUser> e : existing.entrySet()) {
            if (!wanted.contains(e.getKey())) {
                TaskUser link = e.getValue();
                link.setRecordStatus(RecordStatus.DISABLED);
                link.setUpdatedAt(now);
                taskUserRepository.save(link);
            }
        }
    }

    /** 某任务挂着的日志条，供主页与任务页的就地展开。 */
    @Transactional(readOnly = true)
    public List<JournalDtos.JournalEntryView> entriesOf(User actor, Long taskId) {
        Task task = requireTask(taskId);
        permissionService.require(actor, PermissionResource.JRPC, PermissionOp.VIEW,
                targetOf(task), "查看该任务的日志条");
        return journalEntryRepository.findByTaskIdAndRecordStatus(taskId, RecordStatus.ACTIVE)
                .stream()
                .sorted(Comparator.comparing(JournalEntry::getCreatedAt,
                        Comparator.nullsLast(Comparator.naturalOrder())))
                .map(e -> assembler.toEntryView(e, task.getName()))
                .toList();
    }

    /** 供管理端首页统计复用：全部任务。 */
    @Transactional(readOnly = true)
    public List<Task> allActive() {
        return taskRepository.findByRecordStatusOrderByIdDesc(RecordStatus.ACTIVE);
    }

    /** 某任务的日志所属日志 id，供其它服务复用。 */
    @Transactional(readOnly = true)
    public Map<Long, Journal> journalsOf(List<Long> journalIds) {
        return journalRepository.findAll().stream()
                .filter(j -> journalIds.contains(j.getId()))
                .collect(Collectors.toMap(Journal::getId, j -> j, (a, b) -> a));
    }
}
