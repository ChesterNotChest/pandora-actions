package com.pandora.server.tests;

import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.UserTeam;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

import java.lang.reflect.Field;
import java.util.Collection;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

/**
 * 用户—团队关系仓储的内存替身。
 *
 * <p>只按接口语义存取：维护资格、部门一致性与存在性核验都在服务层。
 * 唯一键（同一对标识只有一条关系）在此也模拟，使「服务层以为可以插第二条」的情形
 * 在测试里暴露出来。
 */
final class FakeUserTeamRepository implements UserTeamRepository {

    private final Map<Long, UserTeam> store = new LinkedHashMap<>();
    private final AtomicLong sequence = new AtomicLong();

    @Override
    public UserTeam save(UserTeam relation) {
        for (UserTeam existing : store.values()) {
            if (existing != relation
                    && existing.getUserId().equals(relation.getUserId())
                    && existing.getTeamId().equals(relation.getTeamId())) {
                throw new DataIntegrityViolationException("uk_user_team_pair");
            }
        }
        if (read(relation, "id") == null) {
            write(relation, "id", sequence.incrementAndGet());
        }
        store.put((Long) read(relation, "id"), relation);
        return relation;
    }

    @Override
    public List<UserTeam> findAll() {
        return List.copyOf(store.values());
    }

    @Override
    public int disableActiveByTeamId(Integer teamId) {
        int changed = 0;
        for (UserTeam relation : store.values()) {
            if (!relation.isDisabled() && relation.getTeamId().equals(teamId)) {
                relation.disable();
                changed++;
            }
        }
        return changed;
    }

    /** 内存替身没有团队→部门映射；真实 SQL 的部门级联由 SQLite/MySQL 测试覆盖。 */
    @Override
    public int disableActiveByDepartmentId(Integer deptId) {
        return 0;
    }

    @Override
    public int disableActiveByUserId(Long userId) {
        int changed = 0;
        for (UserTeam relation : store.values()) {
            if (relation.getUserId().equals(userId) && !relation.isDisabled()) {
                relation.disable();
                changed++;
            }
        }
        return changed;
    }

    @Override
    public int upsert(Long userId, Integer teamId) {
        UserTeam relation = findByUserIdAndTeamId(userId, teamId).orElse(null);
        if (relation == null) {
            save(UserTeam.create(userId, teamId));
        } else if (relation.isDisabled()) {
            relation.enable();
            save(relation);
        }
        return 1;
    }

    @Override
    public int deleteActiveByUserIdAndTeamId(Long userId, Integer teamId) {
        UserTeam relation = findByUserIdAndTeamId(userId, teamId).orElse(null);
        if (relation == null || relation.isDisabled()) {
            return 0;
        }
        store.remove(relation.getId());
        return 1;
    }

    @Override
    public Optional<UserTeam> findByUserIdAndTeamId(Long userId, Integer teamId) {
        return store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId)
                        && relation.getTeamId().equals(teamId))
                .findFirst();
    }

    @Override
    public Page<UserTeam> findReadableByTeamIdOrderByIdAsc(
            Integer teamId, RecordStatus status, Pageable pageable) {
        return toPage(store.values().stream()
                .filter(relation -> relation.getTeamId().equals(teamId))
                .filter(relation -> !relation.isDisabled())
                .sorted(Comparator.comparing(UserTeam::getId))
                .toList(), pageable);
    }

    @Override
    public Page<UserTeam> findReadableByUserIdOrderByIdAsc(
            Long userId, RecordStatus status, Pageable pageable) {
        return toPage(activeTeamsOfUser(userId), pageable);
    }

    @Override
    public List<UserTeam> findAllByUserIdAndDisabledFalseOrderByIdAsc(Long userId) {
        return activeTeamsOfUser(userId);
    }

    @Override
    public List<Integer> findActiveTeamIdsByUserId(Long userId) {
        return activeTeamsOfUser(userId).stream().map(UserTeam::getTeamId).toList();
    }

    /** 内存替身没有团队→部门映射；离职清理断言直接使用仓储状态。 */
    @Override
    public List<Integer> findActiveTeamDepartmentIdsByUserId(Long userId) {
        return List.of();
    }

    /** 修正编排的受影响用户收集：按团队过滤有效成员，去重。 */
    @Override
    public List<Long> findActiveUserIdsByTeamId(Integer teamId) {
        return store.values().stream()
                .filter(relation -> relation.getTeamId().equals(teamId) && !relation.isDisabled())
                .map(UserTeam::getUserId)
                .distinct()
                .toList();
    }

    /** 内存替身没有团队→部门映射，部门维度返回空集合。 */
    @Override
    public List<Long> findActiveUserIdsByDepartmentId(Integer deptId) {
        return List.of();
    }

    @Override
    public boolean existsByUserIdAndTeamIdInAndDisabledFalse(Long userId, Collection<Integer> teamIds) {
        if (teamIds == null || teamIds.isEmpty()) {
            return false;
        }
        return store.values().stream()
                .anyMatch(relation -> relation.getUserId().equals(userId)
                        && !relation.isDisabled()
                        && teamIds.contains(relation.getTeamId()));
    }

    /** 内存替身没有团队→部门映射；该锁读方法只用于真实 SQLite 并发测试。 */
    @Override
    public int lockActiveByUserIdAndDepartmentId(Long userId, Integer deptId) {
        return (int) store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId) && !relation.isDisabled())
                .count();
    }

    // ── 供测试构造与断言 ─────────────────────────────────────────

    List<UserTeam> all() {
        return List.copyOf(store.values());
    }

    // ── 内部 ─────────────────────────────────────────────────────

    private List<UserTeam> activeTeamsOfUser(Long userId) {
        return store.values().stream()
                .filter(relation -> relation.getUserId().equals(userId))
                .filter(relation -> !relation.isDisabled())
                .sorted(Comparator.comparing(UserTeam::getId))
                .toList();
    }

    private static Page<UserTeam> toPage(List<UserTeam> sorted, Pageable pageable) {
        int from = (int) pageable.getOffset();
        if (from >= sorted.size()) {
            return new PageImpl<>(List.of(), pageable, sorted.size());
        }
        int to = Math.min(from + pageable.getPageSize(), sorted.size());
        return new PageImpl<>(List.copyOf(sorted.subList(from, to)), pageable, sorted.size());
    }

    private static Object read(UserTeam relation, String field) {
        try {
            Field declared = UserTeam.class.getDeclaredField(field);
            declared.setAccessible(true);
            return declared.get(relation);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("读取 " + field + " 失败", e);
        }
    }

    private static void write(UserTeam relation, String field, Object value) {
        try {
            Field declared = UserTeam.class.getDeclaredField(field);
            declared.setAccessible(true);
            declared.set(relation, value);
        } catch (ReflectiveOperationException e) {
            throw new IllegalStateException("写入 " + field + " 失败", e);
        }
    }
}
