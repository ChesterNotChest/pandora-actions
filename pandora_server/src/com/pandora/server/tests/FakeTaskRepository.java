package com.pandora.server.tests;

import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.repositories.TaskRepository;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

import java.lang.reflect.Field;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Function;

/**
 * 任务仓储的内存替身，使服务层的行为可以在没有数据库的环境下被验证。
 *
 * <h2>它能证明什么、不能证明什么</h2>
 *
 * <p><b>能</b>：状态机的每一步、来源的派生、可见范围的收窄、分页与完成率口径 ——
 * 这些都在服务层，替身只负责按接口语义存取。
 *
 * <p><b>不能</b>：生产实现的 JPQL 是否写对。替身里的排序与条件更新是<b>另一份实现</b>，
 * 排序键若在 {@code TaskRepository.ORDER_BY} 里被删掉一项，本替身不会失败。
 * 这条差距写在变更 design 的风险里，并由
 * {@link TaskRepositoryQueryContractTest} 做一层窄守卫。
 *
 * <p>反射只在本替身里出现：{@code Task} 刻意没有状态与完成时间的写入器，
 * 而「按条件改状态」正是生产实现的 JPQL 批量更新所做的事，替身必须等价地模拟它。
 * 生产代码里没有反射，也没有因此放宽的实体。
 */
final class FakeTaskRepository implements TaskRepository {

    private final Map<Long, Task> store = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();

    /**
     * 置为 true 时，下一次条件更新返回 0 行 —— 模拟并发中「读到待审核、但在更新前
     * 已被别人改掉」的那一次。条件更新的 0 行分支是并发正确性的关键，
     * 而真并发无法在单元测试里稳定复现。
     */
    boolean loseNextUpdateRace;

    /** 锁读次数：用来断言内容编辑走的是 {@code SELECT ... FOR UPDATE} 那条路径。 */
    int lockedReads;

    /**
     * 置为 true 时，下一次锁读返回前先把任务改成已关闭 —— 模拟「终止事务先于编辑提交」
     * 这一并发顺序。编辑若按普通读取处理，会带着旧的进行中状态整行回写；锁读路径
     * 必须看到已关闭并拒绝修改。
     */
    boolean terminateOnNextLockedRead;

    /**
     * 关联用户 → 有效关联任务标识的查找。生产 SQL 用子查询完成同一件事；替身不能
     * 直接依赖 {@link FakeTaskUserRepository}（两者在装配时互为输入），故由夹具绑定。
     */
    private Function<Collection<Long>, Collection<Long>> associatedTaskIds = userIds -> List.of();

    void bindAssociatedTasks(Function<Collection<Long>, Collection<Long>> lookup) {
        this.associatedTaskIds = lookup;
    }

    @Override
    public Task save(Task task) {
        if (read(task, "id") == null) {
            write(task, "id", sequence.incrementAndGet());
        }
        store.put((Long) read(task, "id"), task);
        return task;
    }

    @Override
    public Optional<Task> findByIdAndDisabledFalse(Long id) {
        Task found = store.get(id);
        return found == null || found.isDisabled() ? Optional.empty() : Optional.of(found);
    }

    @Override
    public Optional<TaskAccessSnapshot> findAccessSnapshotById(Long id) {
        return findByIdAndDisabledFalse(id)
                .map(task -> new TaskAccessSnapshot(
                        task.getId(), task.getCreatorId(), task.getStatus()));
    }

    @Override
    public Optional<TaskAccessSnapshot> findAccessSnapshotByIdForUpdate(Long id) {
        lockedReads++;
        return findAccessSnapshotById(id);
    }

    @Override
    public Optional<Task> findByIdAndDisabledFalseForUpdate(Long id) {
        lockedReads++;
        Task found = findByIdAndDisabledFalse(id).orElse(null);
        if (found != null && terminateOnNextLockedRead) {
            terminateOnNextLockedRead = false;
            write(found, "status", TaskStatus.CLOSED);
            write(found, "completedTime", Instant.parse("2026-10-16T01:00:00Z"));
        }
        return Optional.ofNullable(found);
    }

    @Override
    public Page<Task> findSummariesOrderedBy(Collection<TaskStatus> statuses,
                                             TaskStatus firstStatus,
                                             Pageable pageable) {
        return toPage(select(statuses, null, firstStatus), pageable);
    }

    @Override
    public Page<Task> findSummariesForCreatorsOrderedBy(Collection<TaskStatus> statuses,
                                                        TaskStatus firstStatus,
                                                        Collection<Long> creatorIds,
                                                        Pageable pageable) {
        return toPage(select(statuses, creatorIds, firstStatus), pageable);
    }

    @Override
    public Page<Task> findSummariesForVisibilityOrderedBy(Collection<TaskStatus> statuses,
                                                          TaskStatus firstStatus,
                                                          Collection<Long> creatorIds,
                                                          Collection<Long> associatedUserIds,
                                                          Pageable pageable) {
        Collection<Long> taskIds = associatedUserIds.isEmpty()
                ? List.of()
                : associatedTaskIds.apply(associatedUserIds);
        return toPage(select(statuses, creatorIds, taskIds, firstStatus), pageable);
    }

    @Override
    public List<com.pandora.server.requests.TaskSearchPerson> findSearchPeople() { return List.of(); }

    @Override
    public Page<TaskListRow> findSummaryRowsWithPeopleFiltered(Collection<TaskStatus> statuses,
            TaskStatus firstStatus, String keyword, Collection<Long> searchUserIds,
            Instant rangeStart, Instant rangeEnd,
            Instant rangeDayStart, Instant rangeDayEndExclusive,
            boolean unrestricted, Collection<Long> creatorIds,
            Collection<Long> associatedUserIds, boolean associatedOnly,
            boolean mineOnly, String eventType, Long actorId, Pageable pageable) {
        throw new UnsupportedOperationException("扩展人员匹配须使用真实 SQL 集成测试");
    }

    @Override
    public Page<TaskListRow> findSummaryRowsWithPeopleForTargetFiltered(Collection<TaskStatus> statuses,
            TaskStatus firstStatus, String keyword, Collection<Long> searchUserIds,
            Instant rangeStart, Instant rangeEnd,
            Instant rangeDayStart, Instant rangeDayEndExclusive,
            boolean unrestricted, Collection<Long> creatorIds,
            Collection<Long> associatedUserIds, Long targetUserId,
            boolean mineOnly, String eventType, Long actorId, Pageable pageable) {
        throw new UnsupportedOperationException("扩展人员匹配须使用真实 SQL 集成测试");
    }

    @Override
    public Page<TaskListRow> findSummaryRowsForTargetFiltered(Collection<TaskStatus> statuses,
                                            TaskStatus firstStatus,
                                            String keyword,
                                            Instant rangeStart,
                                            Instant rangeEnd,
                                            Instant rangeDayStart,
                                            Instant rangeDayEndExclusive,
                                            boolean unrestricted,
                                            Collection<Long> creatorIds,
                                            Collection<Long> associatedUserIds,
                                            Long targetUserId,
                                            boolean mineOnly,
                                            String eventType,
                                            Long actorId,
                                            Pageable pageable) {
        Collection<Long> taskIds = associatedUserIds.isEmpty()
                ? List.of()
                : associatedTaskIds.apply(associatedUserIds);
        Collection<Long> targetTaskIds = targetUserId == null
                ? List.of()
                : associatedTaskIds.apply(List.of(targetUserId));
        List<Task> selected = store.values().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> unrestricted || visibleByFacts(task, creatorIds, taskIds))
                .filter(task -> targetTaskIds.contains(task.getId()))
                .filter(task -> matchesMine(task, mineOnly, actorId))
                .filter(task -> matchesEventType(task, eventType, actorId))
                .filter(task -> matchesKeyword(task, keyword))
                .filter(task -> intersectsRange(task, rangeStart, rangeEnd))
                .sorted(orderWith(firstStatus))
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of);
    }

    @Override
    public Page<TaskListRow> findSummaryRowsFiltered(Collection<TaskStatus> statuses,
                                            TaskStatus firstStatus,
                                            String keyword,
                                            Instant rangeStart,
                                            Instant rangeEnd,
                                            Instant rangeDayStart,
                                            Instant rangeDayEndExclusive,
                                            boolean unrestricted,
                                            Collection<Long> creatorIds,
                                            Collection<Long> associatedUserIds,
                                            boolean associatedOnly,
                                            boolean mineOnly,
                                            String eventType,
                                            Long actorId,
                                            Pageable pageable) {
        Collection<Long> taskIds = associatedUserIds.isEmpty()
                ? List.of()
                : associatedTaskIds.apply(associatedUserIds);
        // 与生产 JPQL 的 ASSOCIATED_ONLY_FILTER 对应：本人有效关联（包括本人创建）。
        Collection<Long> myAssociatedTaskIds = !associatedOnly || actorId == null
                ? List.of()
                : associatedTaskIds.apply(List.of(actorId));
        List<Task> selected = store.values().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> unrestricted || visibleByFacts(task, creatorIds, taskIds))
                .filter(task -> !associatedOnly || actorId == null
                        || myAssociatedTaskIds.contains(task.getId()))
                .filter(task -> matchesMine(task, mineOnly, actorId))
                .filter(task -> matchesEventType(task, eventType, actorId))
                .filter(task -> matchesKeyword(task, keyword))
                .filter(task -> intersectsRange(task, rangeStart, rangeEnd))
                .sorted(orderWith(firstStatus))
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of);
    }

    /** 与生产 JPQL 的 MINE_ONLY_FILTER 对应：我创建或我有效关联。 */
    private boolean matchesMine(Task task, boolean mineOnly, Long actorId) {
        if (!mineOnly || actorId == null) return true;
        return actorId.equals(task.getCreatorId())
                || associatedTaskIds.apply(List.of(actorId)).contains(task.getId());
    }

    /** 与生产 JPQL 的 EVENT_TYPE_FILTER 对应：按查看者派生个人/公司事件。 */
    private boolean matchesEventType(Task task, String eventType, Long actorId) {
        if (eventType == null || actorId == null) return true;
        boolean mine = actorId.equals(task.getCreatorId());
        return switch (eventType) {
            case "PERSONAL" -> mine;
            case "COMPANY" -> !mine;
            default -> throw new UnsupportedOperationException("未知事件类型：" + eventType);
        };
    }

    @Override
    public Page<Task> findSummariesFilteredOrderedBy(Collection<TaskStatus> statuses,
                                                     TaskStatus firstStatus,
                                                     String keyword,
                                                     Instant rangeStart,
                                                     Instant rangeEnd,
                                                     Pageable pageable) {
        return toPage(select(statuses, null, null, firstStatus, keyword, rangeStart, rangeEnd), pageable);
    }

    @Override
    public Page<Task> findSummariesForCreatorsFilteredOrderedBy(Collection<TaskStatus> statuses,
                                                                TaskStatus firstStatus,
                                                                Collection<Long> creatorIds,
                                                                String keyword,
                                                                Instant rangeStart,
                                                                Instant rangeEnd,
                                                                Pageable pageable) {
        return toPage(select(statuses, creatorIds, null, firstStatus, keyword, rangeStart, rangeEnd), pageable);
    }

    @Override
    public Page<Task> findSummariesForVisibilityFilteredOrderedBy(Collection<TaskStatus> statuses,
                                                                  TaskStatus firstStatus,
                                                                  Collection<Long> creatorIds,
                                                                  Collection<Long> associatedUserIds,
                                                                  String keyword,
                                                                  Instant rangeStart,
                                                                  Instant rangeEnd,
                                                                  Pageable pageable) {
        Collection<Long> taskIds = associatedUserIds.isEmpty()
                ? List.of()
                : associatedTaskIds.apply(associatedUserIds);
        return toPage(select(statuses, creatorIds, taskIds, firstStatus, keyword, rangeStart, rangeEnd), pageable);
    }

    @Override
    public long countByStatusInWindow(TaskStatus status, Instant from, Instant to) {
        return inWindow(from, to).stream().filter(task -> task.getStatus() == status).count();
    }

    @Override
    public long countByStatusesInWindow(Collection<TaskStatus> statuses,
                                        Instant from,
                                        Instant to) {
        return inWindow(from, to).stream().filter(task -> statuses.contains(task.getStatus())).count();
    }

    @Override
    public long countTargetTasksInWindow(Collection<TaskStatus> statuses,
                                         Long targetUserId,
                                         Instant from,
                                         Instant to,
                                         boolean unrestricted,
                                         Collection<Long> creatorIds,
                                         Collection<Long> associatedUserIds) {
        if (targetUserId == null) {
            return 0;
        }
        Collection<Long> targetTaskIds = associatedTaskIds.apply(List.of(targetUserId));
        Collection<Long> viewerTaskIds = associatedUserIds == null || associatedUserIds.isEmpty()
                ? List.of()
                : associatedTaskIds.apply(associatedUserIds);
        return store.values().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> !task.getEndTime().isBefore(from) && task.getEndTime().isBefore(to))
                .filter(task -> targetTaskIds.contains(task.getId()))
                .filter(task -> unrestricted || visibleByFacts(task, creatorIds, viewerTaskIds))
                .count();
    }

    @Override
    public int updateStatusIfCurrent(Long id,
                                     TaskStatus expected,
                                     TaskStatus target,
                                     Instant completedTime) {
        Task task = store.get(id);
        if (task == null || task.isDisabled() || task.getStatus() != expected) {
            return 0;
        }
        if (loseNextUpdateRace) {
            loseNextUpdateRace = false;
            return 0;
        }
        write(task, "status", target);
        write(task, "completedTime", completedTime);
        return 1;
    }

    // ── 供测试构造数据 ───────────────────────────────────────────

    /** 直接放入一条既有的任务，绕过创建入口 —— 用于构造历史数据与特定状态。 */
    Task seed(long id,
              long creatorId,
              TaskStatus status,
              LocalDateTime startTime,
              LocalDateTime endTime,
              LocalDateTime createdTime,
              LocalDateTime completedTime) {
        ZoneOffset zone = ZoneOffset.ofHours(8);
        return seed(id, creatorId, status,
                startTime.toInstant(zone),
                endTime.toInstant(zone),
                createdTime.toInstant(zone),
                completedTime == null ? null : completedTime.toInstant(zone));
    }

    Task seed(long id,
              long creatorId,
              TaskStatus status,
              Instant startTime,
              Instant endTime,
              Instant createdTime,
              Instant completedTime) {
        Task task = Task.create("任务" + id, "详情" + id, creatorId, startTime, endTime, status, createdTime);
        write(task, "id", id);
        write(task, "completedTime", completedTime);
        store.put(id, task);
        sequence.updateAndGet(current -> Math.max(current, id));
        return task;
    }

    List<Task> all() {
        return List.copyOf(store.values());
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private List<Task> select(Collection<TaskStatus> statuses,
                              Collection<Long> creatorIds,
                              TaskStatus firstStatus) {
        return select(statuses, creatorIds, null, firstStatus);
    }

    private List<Task> select(Collection<TaskStatus> statuses,
                              Collection<Long> creatorIds,
                              Collection<Long> associatedTaskIds,
                              TaskStatus firstStatus) {
        return select(statuses, creatorIds, associatedTaskIds, firstStatus, null, null, null);
    }

    private List<Task> select(Collection<TaskStatus> statuses,
                              Collection<Long> creatorIds,
                              Collection<Long> associatedTaskIds,
                              TaskStatus firstStatus,
                              String keyword,
                              Instant rangeStart,
                              Instant rangeEnd) {
        return store.values().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> visibleByFacts(task, creatorIds, associatedTaskIds))
                .filter(task -> matchesKeyword(task, keyword))
                .filter(task -> intersectsRange(task, rangeStart, rangeEnd))
                .sorted(orderWith(firstStatus))
                .toList();
    }

    private static boolean matchesKeyword(Task task, String keyword) {
        if (keyword == null) {
            return true;
        }
        String needle = keyword.toLowerCase(java.util.Locale.ROOT);
        return task.getName().toLowerCase(java.util.Locale.ROOT).contains(needle)
                || (task.getDetail() != null
                && task.getDetail().toLowerCase(java.util.Locale.ROOT).contains(needle));
    }

    /**
     * 模拟生产的 {@code ALL_DAY_RANGE_FILTER}：全天任务按业务日覆盖整天，
     * 非全天任务用原始时刻做闭区间相交。
     */
    private static boolean intersectsRange(Task task, Instant rangeStart, Instant rangeEnd) {
        if (rangeStart == null) {
            return true;
        }
        Instant start = task.getStartTime();
        Instant end = task.getEndTime();
        if (task.isAllDay()) {
            ZoneOffset zone = ZoneOffset.ofHours(8);
            start = start.atZone(zone).toLocalDate().atStartOfDay(zone).toInstant();
            end = end.atZone(zone).toLocalDate().plusDays(1).atStartOfDay(zone).toInstant()
                    .minusMillis(1);
        }
        return !start.isAfter(rangeEnd) && !end.isBefore(rangeStart);
    }

    /** 创建者一侧与关联人一侧取并集，与生产查询里的 OR 条件对应。 */
    private static boolean visibleByFacts(Task task,
                                          Collection<Long> creatorIds,
                                          Collection<Long> associatedTaskIds) {
        if (creatorIds == null && associatedTaskIds == null) {
            return true;
        }
        boolean byCreator = creatorIds != null && creatorIds.contains(task.getCreatorId());
        boolean byAssociation = associatedTaskIds != null
                && associatedTaskIds.contains(task.getId());
        return byCreator || byAssociation;
    }

    private List<Task> inWindow(Instant from, Instant to) {
        return store.values().stream()
                .filter(task -> !task.isDisabled())
                .filter(task -> !task.getEndTime().isBefore(from) && task.getEndTime().isBefore(to))
                .toList();
    }

    /** 与 {@code TaskRepository.ORDER_BY} 的四项比较键对应。供本包内其它替身共用。 */
    static Comparator<Task> orderWith(TaskStatus firstStatus) {
        return Comparator
                .comparingInt((Task task) -> task.getStatus() == firstStatus ? 0 : 1)
                // 与 SQL 一致：按对外截止排序，全天任务用业务日末尾。
                .thenComparing(Task::getEffectiveEndTime)
                .thenComparing(Task::getCreatedTime, Comparator.reverseOrder())
                .thenComparing(Task::getId);
    }

    private static Page<Task> toPage(List<Task> sorted, Pageable pageable) {
        int from = (int) pageable.getOffset();
        if (from >= sorted.size()) {
            return new PageImpl<>(List.of(), pageable, sorted.size());
        }
        int to = Math.min(from + pageable.getPageSize(), sorted.size());
        return new PageImpl<>(List.copyOf(sorted.subList(from, to)), pageable, sorted.size());
    }

    private static Object read(Task task, String field) {
        try {
            Field declared = Task.class.getDeclaredField(field);
            declared.setAccessible(true);
            return declared.get(task);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("读取 " + field + " 失败", e);
        }
    }

    private static void write(Task task, String field, Object value) {
        try {
            Field declared = Task.class.getDeclaredField(field);
            declared.setAccessible(true);
            declared.set(task, value);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("写入 " + field + " 失败", e);
        }
    }
}
