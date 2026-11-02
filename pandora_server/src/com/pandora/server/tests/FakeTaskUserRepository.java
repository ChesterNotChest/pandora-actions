package com.pandora.server.tests;

import com.pandora.server.repositories.TaskUserRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

import java.lang.reflect.Field;
import java.time.Instant;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 任务—用户关系仓储的内存替身。
 *
 * <p>它实现的是「关系行怎么存、本人关联任务怎么筛和排」，不实现任何业务判定：
 * 顺序槽校验、权限核验、十条上限都在 {@code TaskUserService} 里，替身只按接口语义读写。
 *
 * <p>刻意模拟了<b>唯一键</b>（同一对标识重复插入、同一用户重复顺序值会失败）：
 * 那两条正是数据库没有 H2 可验证的约束，替身至少让「服务层以为可以写进去」的情形
 * 在测试里暴露出来。它守不住 JPQL 的真实执行结果 —— 那条差距写在变更 design 的风险里。
 */
final class FakeTaskUserRepository implements TaskUserRepository {

    private final Map<Long, TaskUser> store = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();
    private final FakeTaskRepository tasks;

    /** 置为 true 时，下一次写展示顺序抛唯一键冲突 —— 模拟并发写入同一顺序槽。 */
    boolean conflictOnNextDisplayOrderWrite;

    FakeTaskUserRepository(FakeTaskRepository tasks) {
        this.tasks = tasks;
    }

    @Override
    public TaskUser save(TaskUser relation) {
        for (TaskUser existing : store.values()) {
            if (existing != relation
                    && existing.getTaskId().equals(relation.getTaskId())
                    && existing.getUserId().equals(relation.getUserId())) {
                throw new DataIntegrityViolationException("uk_task_user_pair");
            }
        }
        if (read(relation, "id") == null) {
            write(relation, "id", sequence.incrementAndGet());
        }
        store.put((Long) read(relation, "id"), relation);
        return relation;
    }

    @Override
    public List<TaskUser> findAll() {
        return List.copyOf(store.values());
    }

    @Override
    public int disableActiveByTaskId(Long taskId) {
        int changed = 0;
        for (TaskUser relation : store.values()) {
            if (relation.getTaskId().equals(taskId) && !relation.isDisabled()) {
                relation.disable();
                changed++;
            }
        }
        return changed;
    }

    @Override
    public int disableActiveByUserId(Long userId) {
        int changed = 0;
        for (TaskUser relation : store.values()) {
            if (relation.getUserId().equals(userId) && !relation.isDisabled()) {
                relation.disable();
                changed++;
            }
        }
        return changed;
    }

    @Override
    public List<TaskUser> findByTaskIdOrderByIdAsc(Long taskId) {
        return store.values().stream()
                .filter(relation -> relation.getTaskId().equals(taskId))
                .sorted(Comparator.comparing(TaskUser::getId))
                .toList();
    }

    @Override
    public List<Long> findUserIdsByTaskId(Long taskId) {
        return findByTaskIdOrderByIdAsc(taskId).stream()
                .map(TaskUser::getUserId)
                .toList();
    }

    @Override
    public List<TaskUser> findByTaskIdOrderByIdAscForUpdate(Long taskId) {
        return findByTaskIdOrderByIdAsc(taskId);
    }

    @Override
    public List<TaskUser> findByTaskIdAndDisabledFalseOrderByIdAsc(Long taskId) {
        return findByTaskIdOrderByIdAsc(taskId).stream()
                .filter(relation -> !relation.isDisabled())
                .toList();
    }

    @Override
    public Optional<TaskUser> findByTaskIdAndUserId(Long taskId, Long userId) {
        return store.values().stream()
                .filter(relation -> relation.getTaskId().equals(taskId)
                        && relation.getUserId().equals(userId))
                .findFirst();
    }

    @Override
    public List<TaskUser> findByUserIdAndDisabledFalseOrderByIdAsc(Long userId) {
        return store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId))
                .filter(relation -> !relation.isDisabled())
                .sorted(Comparator.comparing(TaskUser::getId))
                .toList();
    }

    @Override
    public List<TaskUser> findByUserIdAndDisplayOrderIsNotNullAndDisabledFalseOrderByDisplayOrderAsc(
            Long userId) {
        return store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId))
                .filter(relation -> !relation.isDisabled())
                .filter(relation -> relation.getDisplayOrder() != null)
                .sorted(Comparator.comparing(TaskUser::getDisplayOrder))
                .toList();
    }

    @Override
    public int clearDisplayOrders(Long userId) {
        int cleared = 0;
        for (TaskUser relation : store.values()) {
            if (relation.getUserId().equals(userId) && relation.getDisplayOrder() != null) {
                relation.hide();
                cleared++;
            }
        }
        return cleared;
    }

    @Override
    public int setDisplayOrder(Long taskId, Long userId, int displayOrder) {
        if (conflictOnNextDisplayOrderWrite) {
            conflictOnNextDisplayOrderWrite = false;
            throw new DataIntegrityViolationException("uk_task_user_display_order");
        }
        TaskUser relation = findByTaskIdAndUserId(taskId, userId)
                .filter(candidate -> !candidate.isDisabled())
                .orElse(null);
        if (relation == null) {
            return 0;
        }
        for (TaskUser existing : store.values()) {
            if (existing != relation
                    && !existing.isDisabled()
                    && existing.getUserId().equals(userId)
                    && Integer.valueOf(displayOrder).equals(existing.getDisplayOrder())) {
                throw new DataIntegrityViolationException("uk_task_user_display_order");
            }
        }
        relation.showAt(displayOrder);
        return 1;
    }

    @Override
    public Page<Task> findAssignedTasksOrderedBy(Long userId,
                                                 TaskStatus firstStatus,
                                                 Pageable pageable) {
        return toPage(assignedTasks(userId, null), pageable);
    }

    @Override
    public Page<Task> findAssignedTasksForCreatorsOrderedBy(Long userId,
                                                            Collection<Long> creatorIds,
                                                            TaskStatus firstStatus,
                                                            Pageable pageable) {
        return toPage(assignedTasks(userId, creatorIds), pageable);
    }

    @Override
    public List<Task> findUpcomingAssignedTasksOrderedByDeadline(Long userId,
                                                                 Instant from,
                                                                 Pageable pageable) {
        return upcomingTasks(userId, null, from, pageable);
    }

    @Override
    public List<Task> findUpcomingAssignedTasksForCreatorsOrderedByDeadline(
            Long userId,
            Collection<Long> creatorIds,
            Instant from,
            Pageable pageable) {
        return upcomingTasks(userId, creatorIds, from, pageable);
    }

    // ── 供测试构造与断言 ─────────────────────────────────────────

    /** 有效关系关联给给定用户的任务标识，模拟可见范围子查询，不读取已失效关系。 */
    List<Long> taskIdsAssociatedWith(Collection<Long> userIds) {
        return store.values().stream()
                .filter(relation -> !relation.isDisabled())
                .filter(relation -> userIds.contains(relation.getUserId()))
                .map(TaskUser::getTaskId)
                .distinct()
                .toList();
    }

    /** 直接放一条关联（可带展示顺序），绕过服务层 —— 用于构造历史数据。 */
    TaskUser seed(long taskId, long userId, Integer displayOrder) {
        TaskUser relation = TaskUser.create(taskId, userId);
        write(relation, "id", sequence.incrementAndGet());
        if (displayOrder != null) {
            relation.showAt(displayOrder);
        }
        store.put(relation.getId(), relation);
        return relation;
    }

    /** 直接置失效，用于构造「关系已移除」的历史状态。 */
    void seedDisabled(long taskId, long userId) {
        TaskUser relation = seed(taskId, userId, null);
        relation.disable();
    }

    List<TaskUser> all() {
        return List.copyOf(store.values());
    }

    TaskUser rowOf(long taskId, long userId) {
        return findByTaskIdAndUserId(taskId, userId).orElse(null);
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private List<Task> assignedTasks(long userId, Collection<Long> creatorIds) {
        List<Long> assignedTaskIds = store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId))
                .filter(relation -> !relation.isDisabled())
                .map(TaskUser::getTaskId)
                .toList();
        return tasks.all().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> assignedTaskIds.contains(task.getId()))
                .filter(task -> creatorIds == null || creatorIds.contains(task.getCreatorId()))
                .sorted(FakeTaskRepository.orderWith(TaskStatus.IN_PROGRESS))
                .toList();
    }

    /**
     * 与生产 JPQL 同口径：先按关联、任务未删除、创建者范围、进行中与日期边界过滤，
     * 再按截止时间、id 排序，最后由 pageable 截断。状态过滤必须在截断之前，
     * 不能复用 {@link #assignedTasks} 的四键排序作为最终顺序。
     */
    private List<Task> upcomingTasks(Long userId,
                                     Collection<Long> creatorIds,
                                     Instant from,
                                     Pageable pageable) {
        List<Task> sorted = assignedTasks(userId, creatorIds).stream()
                .filter(task -> task.getStatus() == TaskStatus.IN_PROGRESS)
                .filter(task -> !task.getEffectiveEndTime().isBefore(from))
                .sorted(Comparator.comparing(Task::getEffectiveEndTime)
                        .thenComparing(Task::getId))
                .toList();
        return toPage(sorted, pageable).getContent();
    }

    private static Page<Task> toPage(List<Task> sorted, Pageable pageable) {
        int from = (int) pageable.getOffset();
        if (from >= sorted.size()) {
            return new PageImpl<>(List.of(), pageable, sorted.size());
        }
        int to = Math.min(from + pageable.getPageSize(), sorted.size());
        return new PageImpl<>(List.copyOf(sorted.subList(from, to)), pageable, sorted.size());
    }

    private static Object read(TaskUser relation, String field) {
        try {
            Field declared = TaskUser.class.getDeclaredField(field);
            declared.setAccessible(true);
            return declared.get(relation);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("读取 " + field + " 失败", e);
        }
    }

    private static void write(TaskUser relation, String field, Object value) {
        try {
            Field declared = TaskUser.class.getDeclaredField(field);
            declared.setAccessible(true);
            declared.set(relation, value);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("写入 " + field + " 失败", e);
        }
    }
}
