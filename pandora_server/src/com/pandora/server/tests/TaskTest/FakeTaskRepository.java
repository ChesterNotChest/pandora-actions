package com.pandora.server.tests.TaskTest;


import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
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
import com.pandora.server.requests.TaskArchiveSnapshot;
import com.pandora.server.requests.TaskSearchPerson;

/**
 * 任务仓储的内存替身，用于服务层行为测试。
 *
 * <p>归档由真实 {@code department.status} 决定，内存替身没有部门表，因此本替身只
 * 模拟普通（未归档）任务；归档读写的真实 SQL 由 MySQL/SQLite 集成测试承担。
 */
public final class FakeTaskRepository implements TaskRepository {

    private final Map<Long, Task> store = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();

    public boolean loseNextUpdateRace;
    public int lockedReads;
    public int assignedRowsFilteredCalls;
    public boolean terminateOnNextLockedRead;

    private Function<Collection<Long>, Collection<Long>> associatedTaskIds = userIds -> List.of();
    private java.util.function.BiPredicate<Long, Task> viewPredicate = (actorId, task) -> true;

    public void bindAssociatedTasks(Function<Collection<Long>, Collection<Long>> lookup) {
        this.associatedTaskIds = lookup;
    }

    public void bindViewPredicate(java.util.function.BiPredicate<Long, Task> predicate) {
        this.viewPredicate = predicate;
    }

    @Override
    public java.util.List<Long> findActiveIdsByResponsibleUserIdIn(java.util.Collection<Long> userIds) {
        return store.values().stream()
                .filter(task -> task.getResponsibleUserId() != null
                        && userIds.contains(task.getResponsibleUserId()))
                .map(Task::getId)
                .toList();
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
    public Optional<Task> findById(Long id) {
        return Optional.ofNullable(store.get(id));
    }

    @Override
    public List<Task> findActiveByIdInChunk(Collection<Long> ids) {
        return store.values().stream()
                .filter(task -> ids.contains(task.getId()))
                .sorted(Comparator.comparing(Task::getId))
                .toList();
    }

    @Override
    public Optional<Task> findByIdForUpdate(Long id) {
        lockedReads++;
        Task found = store.get(id);
        if (found != null && terminateOnNextLockedRead) {
            terminateOnNextLockedRead = false;
            write(found, "status", TaskStatus.CLOSED);
            write(found, "completedTime", Instant.parse("2026-10-16T01:00:00Z"));
        }
        return Optional.ofNullable(found);
    }

    @Override
    public Optional<TaskAccessSnapshot> findAccessSnapshotById(Long id) {
        return findById(id).map(this::snapshot);
    }

    @Override
    public Optional<TaskAccessSnapshot> findAccessSnapshotByIdForUpdate(Long id) {
        lockedReads++;
        return findByIdForUpdate(id).map(this::snapshot);
    }

    private TaskAccessSnapshot snapshot(Task task) {
        return new TaskAccessSnapshot(task.getId(), task.getCreatorId(),
                task.getDepartmentId(), task.getResponsibleUserId(), task.getStatus());
    }

    @Override
    public Optional<com.pandora.server.requests.TaskArchiveSnapshot> findArchivedSnapshotById(Long id) {
        return Optional.empty();
    }

    @Override
    public long countArchived() {
        return 0;
    }

    @Override
    public Page<com.pandora.server.requests.TaskArchiveSnapshot> findArchivedSnapshots(
            String pattern, String keyword, Pageable pageable) {
        return Page.empty(pageable);
    }

    @Override
    public Page<TaskListRow> findAssignedRowsFiltered(
            Collection<TaskStatus> statuses, TaskStatus firstStatus,
            boolean viewAll, boolean viewDepartment, boolean viewTeam, boolean viewOwnerOnly,
            boolean viewSelfAny,
            Integer viewDepartmentId, Collection<Long> teamMemberIds,
            Long actorId, Pageable pageable) {
        assignedRowsFilteredCalls++;
        Collection<Long> assigned = associatedTaskIds.apply(List.of(actorId));
        List<Task> selected = store.values().stream()
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> assigned.contains(task.getId()))
                .filter(task -> viewPredicate.test(actorId, task))
                .sorted(orderWith(firstStatus))
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of);
    }

    @Override
    public List<TaskListRow> findUpcomingAssignedRowsFiltered(
            boolean viewAll, boolean viewDepartment, boolean viewTeam, boolean viewOwnerOnly,
            boolean viewSelfAny,
            Integer viewDepartmentId, Collection<Long> teamMemberIds,
            Long actorId, Instant from, Pageable pageable) {
        Collection<Long> assigned = associatedTaskIds.apply(List.of(actorId));
        List<Task> selected = store.values().stream()
                .filter(task -> task.getStatus() == TaskStatus.IN_PROGRESS)
                .filter(task -> assigned.contains(task.getId()))
                .filter(task -> viewPredicate.test(actorId, task))
                .filter(task -> !task.getEffectiveEndTime().isBefore(from))
                .sorted(Comparator.comparing(Task::getEffectiveEndTime)
                        .thenComparing(Task::getId))
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of).getContent();
    }

    @Override
    public Page<TaskListRow> findHistoryTaskRows(String keyword, Pageable pageable) {
        List<Task> selected = store.values().stream()
                .filter(task -> keyword == null || task.getName().toLowerCase().contains(keyword.toLowerCase())
                        || String.valueOf(task.getId()).equals(keyword))
                .sorted(Comparator.comparing(Task::getId).reversed())
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of);
    }

    @Override
    public Page<TaskListRow> findSummaryRowsFiltered(
            Collection<TaskStatus> statuses, TaskStatus firstStatus, String keyword,
            boolean searchPeople, Collection<Long> searchUserIds,
            Instant rangeStart, Instant rangeEnd, Instant rangeDayStart,
            Instant rangeDayEndExclusive, boolean viewAll, boolean viewDepartment,
            boolean viewTeam, boolean viewOwnerOnly, boolean viewSelfAny,
            Integer viewDepartmentId, Collection<Long> teamMemberIds,
            Long actorId, boolean associatedOnly, boolean mineOnly, Long targetUserId,
            boolean targetAffiliationValid, boolean targetAboveDepartment,
            Integer targetDepartmentId, Long creatorFilter, Long responsibleFilter,
            boolean personalOrder, Long pinActorId, Pageable pageable) {
        Collection<Long> teamTasks = viewTeam
                ? associatedTaskIds.apply(teamMemberIds) : List.of();
        Collection<Long> actorTasks = actorId == null ? List.of()
                : associatedTaskIds.apply(List.of(actorId));
        Collection<Long> targetTasks = targetUserId == null ? List.of()
                : associatedTaskIds.apply(List.of(targetUserId));
        List<Task> selected = store.values().stream()
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> !searchPeople || searchUserIds.stream()
                        .anyMatch(id -> associatedTaskIds.apply(List.of(id)).contains(task.getId())))
                .filter(task -> viewOwnerOnly
                        ? task.getResponsibleUserId().equals(actorId)
                        && (viewDepartmentId == -1 || task.getDepartmentId().equals(viewDepartmentId))
                        : viewSelfAny
                        ? (task.getResponsibleUserId().equals(actorId)
                        || actorTasks.contains(task.getId()))
                        : viewAll || (task.getDepartmentId().equals(viewDepartmentId)
                        && (viewDepartment
                        || task.getResponsibleUserId().equals(actorId)
                        || actorTasks.contains(task.getId())
                        || (viewTeam && (teamMemberIds.contains(task.getResponsibleUserId())
                        || teamTasks.contains(task.getId()))))))
                .filter(task -> !associatedOnly || actorTasks.contains(task.getId()))
                .filter(task -> !mineOnly || task.getResponsibleUserId().equals(actorId)
                        || actorTasks.contains(task.getId()))
                .filter(task -> targetUserId == null
                        || (targetAffiliationValid
                        && targetTasks.contains(task.getId())
                        && (targetAboveDepartment
                        || java.util.Objects.equals(task.getDepartmentId(), targetDepartmentId))))
                .filter(task -> creatorFilter == null || creatorFilter.equals(task.getCreatorId()))
                .filter(task -> responsibleFilter == null
                        || responsibleFilter.equals(task.getResponsibleUserId()))
                .filter(task -> matchesKeyword(task, keyword))
                .filter(task -> intersectsRange(task, rangeStart, rangeEnd))
                .sorted(orderWith(firstStatus))
                .toList();
        return toPage(selected, pageable).map(TaskListRow::of);
    }

    @Override
    public Page<TaskListRow> findArchivedSummaryRows(
            Collection<TaskStatus> statuses, TaskStatus firstStatus, String keyword,
            boolean searchPeople, Collection<Long> searchUserIds, Instant rangeStart,
            Instant rangeEnd, Instant rangeDayStart, Instant rangeDayEndExclusive,
            Integer departmentId, Long creatorFilter, Long responsibleFilter, Pageable pageable) {
        return new PageImpl<>(List.of(), pageable, 0);
    }

    @Override
    public List<com.pandora.server.requests.TaskSearchPerson> findArchivedSearchPeople() {
        return List.of();
    }

    @Override
    public List<com.pandora.server.requests.TaskSearchPerson> findSearchPeople() {
        return List.of();
    }

    @Override
    public List<Task> findReviewCandidates(Collection<TaskStatus> statuses) {
        return store.values().stream()
                .filter(task -> statuses.contains(task.getStatus()))
                .sorted(Comparator.comparing(Task::getId))
                .toList();
    }

    @Override
    public long countByStatusInWindow(TaskStatus status, Instant from, Instant to) {
        return inWindow(from, to).stream().filter(task -> task.getStatus() == status).count();
    }

    @Override
    public long countByStatusesInWindow(Collection<TaskStatus> statuses, Instant from, Instant to) {
        return inWindow(from, to).stream().filter(task -> statuses.contains(task.getStatus())).count();
    }

    @Override
    public long countTargetTasksInWindow(Collection<TaskStatus> statuses, Long targetUserId,
                                         boolean targetAffiliationValid,
                                         boolean targetAboveDepartment, Integer targetDepartmentId,
                                         Instant from, Instant to, boolean viewAll,
                                         boolean viewDepartment, boolean viewTeam,
                                         boolean viewOwnerOnly, boolean viewSelfAny,
                                         Integer viewDepartmentId, Collection<Long> teamMemberIds,
                                         Long actorId) {
        if (targetUserId == null) {
            return 0;
        }
        Collection<Long> targetTaskIds = associatedTaskIds.apply(List.of(targetUserId));
        Collection<Long> teamTasks = viewTeam
                ? associatedTaskIds.apply(teamMemberIds) : List.of();
        Collection<Long> actorTasks = actorId == null ? List.of()
                : associatedTaskIds.apply(List.of(actorId));
        return store.values().stream()
                .filter(task -> statuses.contains(task.getStatus()))
                .filter(task -> !task.getEndTime().isBefore(from) && task.getEndTime().isBefore(to))
                .filter(task -> targetAffiliationValid
                        && targetTaskIds.contains(task.getId())
                        && (targetAboveDepartment
                        || java.util.Objects.equals(task.getDepartmentId(), targetDepartmentId)))
                .filter(task -> viewOwnerOnly
                        ? task.getResponsibleUserId().equals(actorId)
                        && (viewDepartmentId == -1 || task.getDepartmentId().equals(viewDepartmentId))
                        : viewSelfAny
                        ? (task.getResponsibleUserId().equals(actorId)
                        || actorTasks.contains(task.getId()))
                        : viewAll || (task.getDepartmentId().equals(viewDepartmentId)
                        && (viewDepartment || task.getResponsibleUserId().equals(actorId)
                        || actorTasks.contains(task.getId())
                        || (viewTeam && (teamMemberIds.contains(task.getResponsibleUserId())
                        || teamTasks.contains(task.getId()))))))
                .count();
    }

    @Override
    public int updateStatusIfCurrent(Long id, TaskStatus expected, TaskStatus target,
                                     Instant completedTime) {
        Task task = store.get(id);
        if (task == null || task.getStatus() != expected) {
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

    @Override
    public int updateResponsibleIfCurrent(Long id, Long expected, Long target) {
        Task task = store.get(id);
        if (task == null || task.getStatus() == TaskStatus.CLOSED
                || !java.util.Objects.equals(task.getResponsibleUserId(), expected)) {
            return 0;
        }
        write(task, "responsibleUserId", target);
        return 1;
    }

    // ── 供测试构造数据 ───────────────────────────────────────────

    public Task seed(long id, long creatorId, TaskStatus status,
              LocalDateTime startTime, LocalDateTime endTime,
              LocalDateTime createdTime, LocalDateTime completedTime) {
        ZoneOffset zone = ZoneOffset.ofHours(8);
        return seed(id, creatorId, status, startTime.toInstant(zone), endTime.toInstant(zone),
                createdTime.toInstant(zone), completedTime == null ? null : completedTime.toInstant(zone));
    }

    public Task seed(long id, long creatorId, TaskStatus status,
              Instant startTime, Instant endTime, Instant createdTime, Instant completedTime) {
        return seed(id, creatorId, status, startTime, endTime, createdTime, completedTime, 10, creatorId);
    }

    public Task seed(long id, long creatorId, TaskStatus status,
              Instant startTime, Instant endTime, Instant createdTime, Instant completedTime,
              Integer departmentId, Long responsibleUserId) {
        Task task = Task.create("任务" + id, "详情" + id, creatorId, departmentId,
                responsibleUserId, startTime, endTime, status, createdTime);
        write(task, "id", id);
        write(task, "completedTime", completedTime);
        store.put(id, task);
        sequence.updateAndGet(current -> Math.max(current, id));
        return task;
    }

    public List<Task> all() {
        return List.copyOf(store.values());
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

    private List<Task> inWindow(Instant from, Instant to) {
        return store.values().stream()
                .filter(task -> !task.getEndTime().isBefore(from) && task.getEndTime().isBefore(to))
                .toList();
    }

    public static Comparator<Task> orderWith(TaskStatus firstStatus) {
        return Comparator
                .comparingInt((Task task) -> task.getStatus() == firstStatus ? 0 : 1)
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
