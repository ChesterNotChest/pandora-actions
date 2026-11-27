package com.pandora.server.repositories.TaskRepository;

import com.pandora.server.schema.Position;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;

/**
 * B 的任务组织事实只读实现。
 *
 * <p>直接读取 A 的目标单值列，避免在 B 中复制 A 的组织写命令。缺少
 * {@code app_user.department_id/team_id} 时抛出明确的 schema 依赖错误，
 * 不读取已退役的 {@code user_department}/{@code user_team}，也不做运行时修复。
 */
@Component
public class TaskOrganizationJdbcAdapter implements TaskOrganizationFacts {

    private final JdbcTemplate jdbc;

    public TaskOrganizationJdbcAdapter(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public Optional<Person> findPerson(long userId) {
        try {
            List<Person> rows = jdbc.query("""
                    select user_id, position_name, status, department_id, team_id
                    from app_user
                    where user_id = ?
                    """, (rs, rowNum) -> new Person(
                    rs.getLong("user_id"),
                    position(rs.getString("position_name")),
                    "ENABLED".equals(rs.getString("status")),
                    nullableInteger(rs.getObject("department_id")),
                    nullableInteger(rs.getObject("team_id"))), userId);
            return rows.stream().findFirst();
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("app_user.department_id/team_id", missingColumn);
        }
    }

    @Override
    public Optional<DepartmentFact> findDepartment(int departmentId) {
        try {
            List<DepartmentFact> rows = jdbc.query("""
                    select dept_id, leader_id, status
                    from department
                    where dept_id = ?
                    """, (rs, rowNum) -> new DepartmentFact(
                    rs.getInt("dept_id"),
                    nullableLong(rs.getObject("leader_id")),
                    "ENABLED".equals(rs.getString("status"))), departmentId);
            return rows.stream().findFirst();
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("department.leader_id/status", missingColumn);
        }
    }

    @Override
    public Optional<TeamFact> findTeam(int teamId) {
        try {
            List<TeamFact> rows = jdbc.query("""
                    select team_id, dept_id, leader_id, status
                    from team
                    where team_id = ?
                    """, (rs, rowNum) -> new TeamFact(
                    rs.getInt("team_id"),
                    rs.getInt("dept_id"),
                    nullableLong(rs.getObject("leader_id")),
                    "ENABLED".equals(rs.getString("status"))), teamId);
            return rows.stream().findFirst();
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("team.dept_id/leader_id/status", missingColumn);
        }
    }

    @Override
    public List<Long> activeMemberIdsOfTeam(int teamId) {
        try {
            // 成员必须同时满足：团队有效、所属部门有效、人员在职、人员部门等于团队部门。
            // 不满足的行保留在存储中供审计，但绝不进入任务集合范围。
            return jdbc.queryForList("""
                    select u.user_id
                    from app_user u
                    join team t on t.team_id = u.team_id
                    join department d on d.dept_id = t.dept_id
                    where u.team_id = ?
                      and u.status = 'ENABLED'
                      and t.status = 'ENABLED'
                      and d.status = 'ENABLED'
                      and u.department_id = t.dept_id
                    order by u.user_id
                    """, Long.class, teamId);
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("app_user.department_id/team_id、team 或 department", missingColumn);
        }
    }

    @Override
    public Snapshot snapshot() {
        try {
            // 有界批量：人员、部门、团队各一条查询；不为每个候选人员回查。
            List<Person> people = jdbc.query("""
                    select user_id, position_name, status, department_id, team_id
                    from app_user
                    """, (rs, rowNum) -> new Person(
                    rs.getLong("user_id"),
                    position(rs.getString("position_name")),
                    "ENABLED".equals(rs.getString("status")),
                    nullableInteger(rs.getObject("department_id")),
                    nullableInteger(rs.getObject("team_id"))));
            List<DepartmentFact> departments = jdbc.query("""
                    select dept_id, leader_id, status
                    from department
                    """, (rs, rowNum) -> new DepartmentFact(
                    rs.getInt("dept_id"),
                    nullableLong(rs.getObject("leader_id")),
                    "ENABLED".equals(rs.getString("status"))));
            List<TeamFact> teams = jdbc.query("""
                    select team_id, dept_id, leader_id, status
                    from team
                    """, (rs, rowNum) -> new TeamFact(
                    rs.getInt("team_id"),
                    rs.getInt("dept_id"),
                    nullableLong(rs.getObject("leader_id")),
                    "ENABLED".equals(rs.getString("status"))));
            return new Snapshot(people, departments, teams);
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("app_user.department_id/team_id、department 或 team", missingColumn);
        }
    }

    @Override
    public Optional<Long> founderId() {
        try {
            return jdbc.queryForList("""
                    select min(user_id) from app_user
                    where position_name = '创始人' and status = 'ENABLED'
                    """, Long.class).stream().filter(java.util.Objects::nonNull).findFirst();
        } catch (org.springframework.jdbc.BadSqlGrammarException missingColumn) {
            throw targetSchema("app_user.position_name/status", missingColumn);
        }
    }

    private static Role position(String label) {
        if (label == null) {
            return Role.EMPLOYEE;
        }
        try {
            return Position.ofLabel(label).role();
        } catch (IllegalArgumentException unknown) {
            return Role.EMPLOYEE;
        }
    }

    private static IllegalStateException targetSchema(String columns,
                                                      org.springframework.jdbc.BadSqlGrammarException cause) {
        return new IllegalStateException(
                "目标 schema 缺少 A 的单值组织事实（" + columns + "）；需先执行 V49，"
                        + "不读取旧 user_department/user_team", cause);
    }

    private static Integer nullableInteger(Object value) {
        return value == null ? null : ((Number) value).intValue();
    }

    private static Long nullableLong(Object value) {
        return value == null ? null : ((Number) value).longValue();
    }
}
