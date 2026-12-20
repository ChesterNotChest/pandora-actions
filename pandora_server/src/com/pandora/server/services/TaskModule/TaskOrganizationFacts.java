package com.pandora.server.services.TaskModule;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;

import com.pandora.server.services.*;

import com.pandora.server.schema.Role;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;

/**
 * 任务权限所需的当前组织事实窄端口。
 *
 * <p>事实权威来自 A 的单值组织模型：{@code app_user.department_id/team_id}、
 * {@code department.leader_id/status} 与 {@code team.leader_id/dept_id/status}。
 * 本端口只读，不写组织、不修复历史行，也不读取 {@code user_department}/{@code user_team}。
 *
 * <p>A 的组织人事实现尚未合入时，生产实现直接读取上述目标列；这些列必须由 A 的
 * V49 建立，缺失时应用以明确 schema 错误停止，不退回旧关系表。
 */
public interface TaskOrganizationFacts {

    /** 用户当前事实；离职用户保留原部门/团队字段但 {@code active=false}。 */
    record Person(long id, Role role, boolean active, Integer departmentId, Integer teamId) {
    }

    /** 当前部门事实；{@code active} 表示未逻辑删除。 */
    record DepartmentFact(int id, Long leaderId, boolean active) {
    }

    /** 当前团队事实；{@code departmentId} 为团队所属部门。 */
    record TeamFact(int id, int departmentId, Long leaderId, boolean active) {
    }

    /**
     * 一次集合判定所需的当前事实快照。
     *
     * <p>实现必须用有界批量查询取回人员/部门/团队；调用方在同一快照上复用
     * {@link OrganizationHierarchy} 原语，避免逐人回查数据库。快照只存在于单次
     * 判定调用内，不是持久化派生字段或跨请求授权图。
     */
    record Snapshot(List<Person> people, List<DepartmentFact> departments,
                    List<TeamFact> teams) {
        public Snapshot {
            people = List.copyOf(people);
            departments = List.copyOf(departments);
            teams = List.copyOf(teams);
        }
    }

    /** 单次快照上的只读事实视图；所有查找都是内存操作，不再访问数据库。 */
    final class SnapshotView implements TaskOrganizationFacts {
        private final Snapshot snapshot;
        private final Map<Long, Person> people = new LinkedHashMap<>();
        private final Map<Integer, DepartmentFact> departments = new LinkedHashMap<>();
        private final Map<Integer, TeamFact> teams = new LinkedHashMap<>();

        public SnapshotView(Snapshot snapshot) {
            this.snapshot = Objects.requireNonNull(snapshot);
            for (Person person : snapshot.people()) {
                people.put(person.id(), person);
            }
            for (DepartmentFact department : snapshot.departments()) {
                departments.put(department.id(), department);
            }
            for (TeamFact team : snapshot.teams()) {
                teams.put(team.id(), team);
            }
        }

        @Override
        public Optional<Person> findPerson(long userId) {
            return Optional.ofNullable(people.get(userId));
        }

        @Override
        public Optional<DepartmentFact> findDepartment(int departmentId) {
            return Optional.ofNullable(departments.get(departmentId));
        }

        @Override
        public Optional<TeamFact> findTeam(int teamId) {
            return Optional.ofNullable(teams.get(teamId));
        }

        @Override
        public Snapshot snapshot() {
            return snapshot;
        }

        @Override
        public List<Long> activeMemberIdsOfTeam(int teamId) {
            TeamFact team = teams.get(teamId);
            if (team == null || !team.active()) {
                return List.of();
            }
            DepartmentFact department = departments.get(team.departmentId());
            if (department == null || !department.active()) {
                return List.of();
            }
            return snapshot.people().stream()
                    .filter(Person::active)
                    .filter(person -> Integer.valueOf(teamId).equals(person.teamId())
                            && Integer.valueOf(team.departmentId()).equals(person.departmentId()))
                    .map(Person::id)
                    .sorted()
                    .toList();
        }

        @Override
        public Optional<Long> founderId() {
            return snapshot.people().stream()
                    .filter(Person::active)
                    .filter(person -> person.role() == Role.FOUNDER)
                    .map(Person::id)
                    .min(Long::compareTo);
        }
    }

    Optional<Person> findPerson(long userId);

    Optional<DepartmentFact> findDepartment(int departmentId);

    Optional<TeamFact> findTeam(int teamId);

    /** 当前人员/部门/团队的有界批量快照；不得逐人发起查询。 */
    Snapshot snapshot();

    /** 团队当前有效成员的标识；用于集合查看范围与团队锚点。 */
    List<Long> activeMemberIdsOfTeam(int teamId);

    /** 当前有效创始人中最小标识，作为唯一审核人兜底；没有则为空。 */
    Optional<Long> founderId();

    default boolean isRoot(long userId) {
        return findPerson(userId)
                .filter(Person::active)
                .map(person -> person.role() == Role.ADMIN || person.role() == Role.FOUNDER)
                .orElse(false);
    }
}
