package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;

/** 任务权限测试用组织事实替身；不读取旧关系表，只模拟 A 的单值事实。 */
public final class FakeTaskOrganizationFacts implements TaskOrganizationFacts {

    private final Map<Long, Person> people = new LinkedHashMap<>();
    private final Map<Integer, DepartmentFact> departments = new LinkedHashMap<>();
    private final Map<Integer, TeamFact> teams = new LinkedHashMap<>();

    public FakeTaskOrganizationFacts reset() {
        people.clear();
        departments.clear();
        teams.clear();
        return this;
    }

    public FakeTaskOrganizationFacts person(long id, Role role, boolean active,
                                     Integer departmentId, Integer teamId) {
        people.put(id, new Person(id, role, active, departmentId, teamId));
        return this;
    }

    public FakeTaskOrganizationFacts department(int id, Long leaderId, boolean active) {
        departments.put(id, new DepartmentFact(id, leaderId, active));
        return this;
    }

    public FakeTaskOrganizationFacts team(int id, int departmentId, Long leaderId, boolean active) {
        teams.put(id, new TeamFact(id, departmentId, leaderId, active));
        return this;
    }

    public FakeTaskOrganizationFacts removePerson(long id) {
        people.remove(id);
        return this;
    }

    public FakeTaskOrganizationFacts setPerson(long id, Role role, boolean active,
                                        Integer departmentId, Integer teamId) {
        return person(id, role, active, departmentId, teamId);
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
    public List<Long> activeMemberIdsOfTeam(int teamId) {        TeamFact team = teams.get(teamId);
        if (team == null || !team.active()) {
            return List.of();
        }
        DepartmentFact department = departments.get(team.departmentId());
        if (department == null || !department.active()) {
            return List.of();
        }
        List<Long> ids = new ArrayList<>();
        for (Person person : people.values()) {
            // 与生产端口同一“有效成员”契约：组织有效、在职、部门等于团队部门。
            if (person.active()
                    && Integer.valueOf(teamId).equals(person.teamId())
                    && Integer.valueOf(team.departmentId()).equals(person.departmentId())) {
                ids.add(person.id());
            }
        }
        ids.sort(Long::compareTo);
        return List.copyOf(ids);
    }

    @Override
    public Snapshot snapshot() {
        return new Snapshot(List.copyOf(people.values()),
                List.copyOf(departments.values()), List.copyOf(teams.values()));
    }

    @Override
    public Optional<Long> founderId() {
        return people.values().stream()
                .filter(Person::active)
                .filter(person -> person.role() == Role.FOUNDER)
                .map(Person::id)
                .sorted()
                .findFirst();
    }
}
