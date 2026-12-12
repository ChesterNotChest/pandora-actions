package com.pandora.server.tests.TaskTest;
import com.pandora.server.tests.RolePermissionTest.FakePermissionCriteria;


import com.pandora.server.services.TaskModule.TaskKeywordMatcher;

import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskUserRepository.TaskUserRepository;
import com.pandora.server.requests.TaskListRow;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.TaskUser;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.ServicePermissionCriteria;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.TaskSearchPerson;

/**
 * 任务集合 JPQL 的真实 SQLite 执行：关键词、状态、日期、分页、目标人员、
 * 我的任务、有效关联、归档派生边界与稳定排序。不使用取回后内存筛选。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-task-search-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS task_pin",
        "CREATE TABLE task_pin (id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "task_id BIGINT NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE(user_id,task_id))",
        "DROP TABLE IF EXISTS task_user",
        "DROP TABLE IF EXISTS task",
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, real_name TEXT, username TEXT, "
                + "phone TEXT, status TEXT, department_id INTEGER, team_id INTEGER)",
        "INSERT INTO app_user VALUES (1,'甲','jia','13800000001','ENABLED',10,NULL)",
        "INSERT INTO app_user VALUES (2,'乙','yi','13800000002','DISABLED',10,NULL)",
        "INSERT INTO app_user VALUES (9,'林晓','lin_xiao','13812345678','ENABLED',10,NULL)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, "
                + "status TEXT, created_at TIMESTAMP, updated_at TIMESTAMP)",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (10,'任务部','ENABLED')",
        "INSERT INTO department(dept_id,dept_name,status) VALUES (11,'归档部','DISABLED')",
        "CREATE TABLE task (id INTEGER PRIMARY KEY AUTOINCREMENT, name VARCHAR(200) NOT NULL, "
                + "detail TEXT, creator_id BIGINT NOT NULL, department_id INTEGER NOT NULL, "
                + "responsible_user_id BIGINT NOT NULL, start_time TIMESTAMP NOT NULL, "
                + "end_time TIMESTAMP NOT NULL, completed_time TIMESTAMP, status VARCHAR(16) NOT NULL, "
                + "all_day BOOLEAN NOT NULL DEFAULT 0, effective_end_time TIMESTAMP NOT NULL, "
                + "notification_revision BIGINT NOT NULL DEFAULT 0, "
                + "active_request_notification_id BIGINT, created_time TIMESTAMP NOT NULL)",
        "CREATE TABLE task_user (id INTEGER PRIMARY KEY AUTOINCREMENT, task_id BIGINT NOT NULL, "
                + "user_id BIGINT NOT NULL, display_order INTEGER, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (task_id, user_id), UNIQUE (user_id, display_order))"
})
public class TaskSearchSqliteTest {
    @org.springframework.test.context.bean.override.mockito.MockitoBean
    com.pandora.server.services.shared.ConditionalReadRevisions revisions;


    private static final String DATABASE_URL =
            "jdbc:sqlite:file:task-search-" + UUID.randomUUID() + "?mode=memory&cache=shared";
    private static final ZoneOffset ZONE = ZoneOffset.ofHours(8);

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> DATABASE_URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private TaskRepository repository;
    @Autowired
    private TaskUserRepository taskUsers;
    @Autowired
    private RolePermissionRepository rolePermissions;
    @Autowired
    private EntityManager entityManager;
    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void matrixScopeSingleAndSqlStayInLockstep() {
        jdbc.update("insert into app_user values (3,'root','root','13800000003','ENABLED',NULL,NULL)");
        FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
                .person(1, Role.EMPLOYEE, true, 10, 20)
                .person(2, Role.EMPLOYEE, true, 10, 20)
                .person(3, Role.ADMIN, true, null, null)
                .person(9, Role.EMPLOYEE, true, 10, 20)
                .department(10, null, true)
                .team(20, 10, null, true);

        long owned = task("owner", "body", TaskStatus.IN_PROGRESS, 10, 2, 1,
                at(1), at(2), false, at(1));
        long associated = task("associated", "body", TaskStatus.IN_PROGRESS, 10, 2, 2,
                at(1), at(2), false, at(1));
        long unrelated = task("unrelated", "body", TaskStatus.IN_PROGRESS, 10, 2, 9,
                at(1), at(2), false, at(1));
        taskUsers.save(TaskUser.create(associated, 1));
        long rootOwned = task("root-owned", "body", TaskStatus.IN_PROGRESS, 10, 2, 3,
                at(1), at(2), false, at(1));
        long rootAssociated = task("root-associated", "body", TaskStatus.IN_PROGRESS, 10, 2, 2,
                at(1), at(2), false, at(1));
        taskUsers.save(TaskUser.create(rootAssociated, 3));

        TaskPermission crt = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt));
        TaskPermission slf = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf));
        TaskPermission hie = permission(facts, FakePermissionCriteria.authoritativeMatrix());
        TaskPermission mng = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.mng)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.mng));

        assertTrue(crt.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(crt.canView(1L, repository.findById(associated).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.OWNER, crt.viewScope(1L).kind());
        assertEquals(List.of(owned), ids(matrixRows(crt.viewScope(1L), 1L, 0, 20)));
        Page<TaskListRow> crtFirst = matrixRows(crt.viewScope(1L), 1L, 0, 1);
        assertEquals(1, crtFirst.getTotalElements());
        assertEquals(1, crtFirst.getContent().size());

        assertTrue(slf.canView(1L, repository.findById(owned).orElseThrow()));
        assertTrue(slf.canView(1L, repository.findById(associated).orElseThrow()));
        assertFalse(slf.canView(1L, repository.findById(unrelated).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.SELF, slf.viewScope(1L).kind());
        assertEquals(2, matrixRows(slf.viewScope(1L), 1L, 0, 20).getTotalElements());
        assertEquals(Set.of(owned, associated),
                new java.util.HashSet<>(ids(matrixRows(slf.viewScope(1L), 1L, 0, 20))));

        assertTrue(hie.canView(1L, repository.findById(owned).orElseThrow()));
        assertTrue(hie.canView(1L, repository.findById(associated).orElseThrow()));
        assertFalse(hie.canView(1L, repository.findById(unrelated).orElseThrow()));
        assertEquals(2, matrixRows(hie.viewScope(1L), 1L, 0, 20).getTotalElements());

        assertTrue(mng.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(mng.canView(1L, repository.findById(unrelated).orElseThrow()));
        assertTrue(mng.canEdit(1L, repository.findById(owned).orElseThrow()));
        assertFalse(mng.canEdit(1L, repository.findById(unrelated).orElseThrow()),
                "mng 不能绕过当前负责人");
        assertEquals(2, matrixRows(mng.viewScope(1L), 1L, 0, 20).getTotalElements());

        TaskPermission rootSlf = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf));
        assertTrue(rootSlf.canView(3L, repository.findById(rootOwned).orElseThrow()));
        assertTrue(rootSlf.canView(3L, repository.findById(rootAssociated).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.SELF_ANY, rootSlf.viewScope(3L).kind());
        assertEquals(Set.of(rootOwned, rootAssociated),
                new java.util.HashSet<>(ids(matrixRows(rootSlf.viewScope(3L), 3L, 0, 20))));

        TaskPermission rootCrt = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.ADMIN, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt));
        assertTrue(rootCrt.canView(3L, repository.findById(rootOwned).orElseThrow()));
        assertFalse(rootCrt.canView(3L, repository.findById(rootAssociated).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.OWNER, rootCrt.viewScope(3L).kind());
        assertEquals(List.of(rootOwned), ids(matrixRows(rootCrt.viewScope(3L), 3L, 0, 20)));

        TaskPermission blocked = permission(facts, FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp));
        assertFalse(blocked.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(blocked.canEdit(1L, repository.findById(owned).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.NONE, blocked.viewScope(1L).kind());

        TaskPermission missing = permission(facts, new FakePermissionCriteria());
        assertFalse(missing.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(missing.canCreate(1L));
        assertEquals(TaskPermission.TaskViewScope.Kind.NONE, missing.viewScope(1L).kind());
    }

    @Test
    void realRolePermissionRowsDriveTaskPermission() throws IOException {
        jdbc.execute("drop table if exists role_permission");
        jdbc.execute("create table role_permission (id integer primary key autoincrement, "
                + "role_name varchar(32) not null, permission_entity_name varchar(64) not null, "
                + "operation_name varchar(8) not null, resource_name varchar(16) not null, "
                + "disabled boolean not null default 0, "
                + "unique(role_name, operation_name, resource_name))");
        jdbc.update("insert into role_permission(role_name,permission_entity_name,"
                + "operation_name,resource_name,disabled) values "
                + "('ADMIN','mng:view:task','view','task',0),"
                + "('ADMIN','mng:edit:task','edit','task',0),"
                + "('FOUNDER','hie:view:task','view','task',0),"
                + "('FOUNDER','mng:edit:task','edit','task',0),"
                + "('DEPARTMENT_HEAD','hie:view:task','view','task',0),"
                + "('DEPARTMENT_HEAD','hie:edit:task','edit','task',0),"
                + "('TEAM_LEAD','hie:view:task','view','task',0),"
                + "('TEAM_LEAD','crt:edit:task','edit','task',0),"
                + "('EMPLOYEE','hie:view:task','view','task',0),"
                + "('EMPLOYEE','crt:edit:task','edit','task',0),"
                + "('EMPLOYEE','hie:view:jrnl','view','jrnl',0)");
        String v50 = Files.readString(
                Path.of("src/resources/db/migration/V50__task_owner_department.sql"),
                StandardCharsets.UTF_8);
        java.util.regex.Matcher updates = java.util.regex.Pattern.compile(
                "UPDATE role_permission\\s+SET permission_entity_name = '([^']+)'\\s+"
                        + "WHERE operation_name = '([^']+)'\\s+AND resource_name = '([^']+)';")
                .matcher(v50);
        int applied = 0;
        while (updates.find()) {
            jdbc.update("update role_permission set permission_entity_name=? "
                            + "where operation_name=? and resource_name=?",
                    updates.group(1), updates.group(2), updates.group(3));
            applied++;
        }
        assertEquals(2, applied, "V50 的两条 task 更新应可执行");
        assertEquals("hie:view:jrnl", jdbc.queryForObject(
                "select permission_entity_name from role_permission "
                        + "where operation_name='view' and resource_name='jrnl'", String.class),
                "V50 不改其他 resource");
        PermissionService matrixPermissions = new PermissionService(
                rolePermissions, authorization -> 0L, org.mockito.Mockito.mock(UserFactsPort.class));
        ServicePermissionCriteria criteria = new ServicePermissionCriteria(matrixPermissions);
        for (Role role : Role.values()) {
            assertEquals(PermissionCriterion.hie,
                    criteria.criterion(role, PermissionOperation.view, PermissionResource.task));
            assertEquals(PermissionCriterion.slf,
                    criteria.criterion(role, PermissionOperation.edit, PermissionResource.task));
        }
        FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
                .person(1, Role.EMPLOYEE, true, 10, 20)
                .person(2, Role.EMPLOYEE, true, 10, 20)
                .department(10, null, true)
                .team(20, 10, null, true);
        OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
        TaskPermission permission = new TaskPermission(facts, hierarchy,
                new TaskReviewerResolver(facts, hierarchy), taskUsers,
                new ServicePermissionCriteria(matrixPermissions));
        long owned = task("db-matrix-owned", "body", TaskStatus.IN_PROGRESS, 10, 2, 1,
                at(1), at(2), false, at(1));
        long associated = task("db-matrix-assoc", "body", TaskStatus.IN_PROGRESS, 10, 2, 2,
                at(1), at(2), false, at(1));
        taskUsers.save(TaskUser.create(associated, 1));

        assertTrue(permission.canView(1L, repository.findById(owned).orElseThrow()));
        assertTrue(permission.canView(1L, repository.findById(associated).orElseThrow()));
        assertTrue(permission.canEdit(1L, repository.findById(owned).orElseThrow()));
        assertFalse(permission.canEdit(1L, repository.findById(associated).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.SELF, permission.viewScope(1L).kind());
        assertEquals(Set.of(owned, associated),
                new java.util.HashSet<>(ids(matrixRows(permission.viewScope(1L), 1L, 0, 20))));

        jdbc.update("update role_permission set permission_entity_name='stp:view:task' "
                + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='task'");
        jdbc.update("update role_permission set permission_entity_name='stp:edit:task' "
                + "where role_name='EMPLOYEE' and operation_name='edit' and resource_name='task'");
        entityManager.clear();
        assertFalse(permission.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(permission.canEdit(1L, repository.findById(owned).orElseThrow()));
        assertEquals(TaskPermission.TaskViewScope.Kind.NONE, permission.viewScope(1L).kind());

        jdbc.update("delete from role_permission where role_name='EMPLOYEE' and resource_name='task'");
        entityManager.clear();
        assertFalse(permission.canView(1L, repository.findById(owned).orElseThrow()));
        assertFalse(permission.canCreate(1L));
        assertEquals(TaskPermission.TaskViewScope.Kind.NONE, permission.viewScope(1L).kind());
    }

    private TaskPermission permission(FakeTaskOrganizationFacts facts,
                                      FakePermissionCriteria criteria) {
        OrganizationHierarchy hierarchy = new OrganizationHierarchy(facts);
        return new TaskPermission(facts, hierarchy,
                new TaskReviewerResolver(facts, hierarchy), taskUsers, criteria);
    }

    private Page<TaskListRow> matrixRows(TaskPermission.TaskViewScope scope, long actor,
                                         int page, int size) {
        return repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null, false,
                List.of(-1L), null, null, null, null,
                scope.kind() == TaskPermission.TaskViewScope.Kind.ALL,
                scope.kind() == TaskPermission.TaskViewScope.Kind.DEPARTMENT,
                scope.kind() == TaskPermission.TaskViewScope.Kind.TEAM,
                scope.kind() == TaskPermission.TaskViewScope.Kind.OWNER,
                scope.kind() == TaskPermission.TaskViewScope.Kind.SELF_ANY,
                scope.departmentId() == null ? -1 : scope.departmentId(),
                scope.teamMemberIds(), actor, false, false, null, false, false, null,
                null, null, false, null, PageRequest.of(page, size));
    }

    @Test
    void expandedPeopleSearchUsesTheSamePermissionStatusDateAndPageSet() {
        long first = task("一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(2), at(3), false, at(1));
        task("三", "正文", TaskStatus.CLOSED, 10, 1, 1, at(1), at(3), false, at(1));
        link(first, 9);
        link(second, 9);
        List<Long> matching = people("lin");
        assertEquals(List.of(9L), matching);

        var page0 = rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin", matching,
                at(1), at(3), true, 0, 1);
        var page1 = rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin", matching,
                at(1), at(3), true, 1, 1);
        assertEquals(2, page0.getTotalElements());
        assertFalse(page0.isLast());
        assertTrue(page1.isLast());
        assertFalse(page0.getContent().get(0).id().equals(page1.getContent().get(0).id()));
        assertEquals(0, repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "lin",
                true, matching, at(10), at(11), businessStart(at(10)), businessStart(at(12)),
                true, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20))
                .getTotalElements());
    }

    @Test
    void keywordMatchesActiveAssignees() {
        long first = task("包装任务", "打样", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("陈列任务", "制作", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        link(first, 9);
        link(second, 9);
        assertEquals(2, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "林",
                people("林"), null, null, true, 0, 1).getTotalElements());
        assertEquals(2, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "lin_",
                people("lin_"), null, null, true, 0, 10).getTotalElements());
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", first);
        assertEquals(1, rowsWithPeople(List.of(TaskStatus.IN_PROGRESS), "林",
                people("林"), null, null, true, 0, 10).getTotalElements());
    }

    @Test
    void keywordMatchesNameOrDetailLiterally() {
        long percent = task("完成100%", "进度", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long underscore = task("under_score", "详情", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        task("普通任务", "no match", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        assertEquals(List.of(percent), ids(rows(List.of(TaskStatus.IN_PROGRESS), "%", null,
                null, null, 0, 20)));
        assertEquals(List.of(underscore), ids(rows(List.of(TaskStatus.IN_PROGRESS), "under_",
                null, null, null, 0, 20)));
        assertEquals(3, rows(List.of(TaskStatus.IN_PROGRESS), null, null,
                null, null, 0, 20).getTotalElements(), "空白关键词不筛选");
    }

    @Test
    void rangeStatusAndPaginationShareOneSet() {
        long first = task("范围一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long second = task("范围二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(4), at(5), false, at(1));
        long closed = task("范围三", "正文", TaskStatus.CLOSED, 10, 1, 1,
                at(2), at(3), false, at(1));
        var page0 = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "范围",
                false, List.of(-1L), at(1), at(5), businessStart(at(1)),
                businessStart(at(6)), true, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 1));
        var page1 = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, "范围",
                false, List.of(-1L), at(1), at(5), businessStart(at(1)),
                businessStart(at(6)), true, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(1, 1));
        assertEquals(2, page0.getTotalElements());
        assertFalse(page0.isLast());
        assertTrue(page1.isLast());
        assertFalse(page0.getContent().get(0).id().equals(page1.getContent().get(0).id()));
        List<Long> paged = new java.util.ArrayList<>(ids(page0));
        paged.addAll(ids(page1));
        assertEquals(List.of(first, second), paged);
        assertFalse(List.of(first, second).contains(closed));
    }

    @Test
    void associatedOnlyFiltersCreatorStatusAndDisabledRelations() {
        long valid = task("有效关联", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long disabled = task("失效关联", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long completed = task("已完成", "正文", TaskStatus.CLOSED, 10, 1, 1,
                at(1), at(4), false, at(1));
        link(valid, 1);
        link(disabled, 1);
        jdbc.update("UPDATE task_user SET disabled=1 WHERE task_id=?", disabled);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), null, null, null, null,
                false, false, false, false, false, 10, List.of(-1L), 1L,
                true, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(valid), ids(page));
    }

    @Test
    void mineOnlyFiltersInSql() {
        long own = task("负责人本人", "正文", TaskStatus.IN_PROGRESS, 10, 9, 1,
                at(1), at(2), false, at(1));
        long associated = task("有效关联", "正文", TaskStatus.IN_PROGRESS, 10, 9, 9,
                at(1), at(2), false, at(1));
        long creatorOnly = task("仅创建", "正文", TaskStatus.IN_PROGRESS, 10, 1, 9,
                at(1), at(2), false, at(1));
        link(associated, 1);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), null, null, null, null,
                false, false, false, false, false, 10, List.of(-1L), 1L,
                false, true, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(own, associated), ids(page));
        assertFalse(ids(page).contains(creatorOnly));
    }

    @Test
    void allDayTasksMatchTheirBusinessDay() {
        long allDay = task("全天", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                Instant.parse("2026-10-05T10:00:00Z"), Instant.parse("2026-10-05T02:00:00Z"),
                true, at(1));
        long normal = task("普通", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                Instant.parse("2026-10-05T02:00:00Z"), Instant.parse("2026-10-05T03:00:00Z"),
                false, at(1));
        jdbc.update("UPDATE task SET effective_end_time=? WHERE id=?",
                new java.sql.Timestamp(businessStart(Instant.parse("2026-10-05T02:00:00Z"))
                        .plusSeconds(86_400).minusMillis(1).toEpochMilli()), allDay);
        var page = repository.findSummaryRowsFiltered(
                List.of(TaskStatus.IN_PROGRESS), TaskStatus.IN_PROGRESS, null,
                false, List.of(-1L), Instant.parse("2026-10-05T00:00:00Z"),
                Instant.parse("2026-10-05T23:59:59.999Z"), businessStart(at(5)),
                businessStart(at(6)), true, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(0, 20));
        assertEquals(List.of(normal, allDay), ids(page));
    }

    @Test
    void allDaySpanningWholeQuerySharesFilterCountAndPagination() {
        Instant rawStart = LocalDateTime.of(2026, 10, 1, 14, 30).toInstant(ZONE);
        Instant rawEnd = LocalDateTime.of(2026, 10, 5, 15, 30).toInstant(ZONE);
        long first = task("覆盖整个窗口", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                rawStart, rawEnd, true, at(1));
        long second = task("覆盖更长窗口", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(6), true, at(1));
        task("窗口之前", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(1), true, at(1));
        task("窗口之后", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(5), at(6), true, at(1));
        task("归档部门的覆盖任务", "正文", TaskStatus.IN_PROGRESS, 11, 1, 1,
                rawStart, rawEnd, true, at(1));
        task("非所选状态的覆盖任务", "正文", TaskStatus.PENDING_REVIEW, 10, 1, 1,
                rawStart, rawEnd, true, at(1));
        Instant start = LocalDateTime.of(2026, 10, 2, 0, 0).toInstant(ZONE);
        Instant end = LocalDateTime.of(2026, 10, 4, 0, 0).toInstant(ZONE).minusMillis(1);
        assertTrue(rawStart.isBefore(start));
        assertTrue(rawEnd.isAfter(end));

        Page<TaskListRow> page0 = rows(List.of(TaskStatus.IN_PROGRESS), null, null, start, end, 0, 1);
        Page<TaskListRow> page1 = rows(List.of(TaskStatus.IN_PROGRESS), null, null, start, end, 1, 1);
        Page<TaskListRow> page2 = rows(List.of(TaskStatus.IN_PROGRESS), null, null, start, end, 2, 1);
        assertEquals(List.of(first), ids(page0));
        assertEquals(List.of(second), ids(page1));
        assertTrue(page2.isEmpty());
        assertEquals(2, page0.getTotalElements());
        assertEquals(2, page1.getTotalElements());
        assertEquals(2, page2.getTotalElements());
        assertFalse(page0.isLast());
        assertTrue(page1.isLast());
    }

    @Test
    void ordersByEffectiveDeadlineAcrossPages() {
        long first = task("早一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(2), false, at(1));
        long second = task("早二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(3), false, at(1));
        long third = task("晚一", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(4), false, at(1));
        long fourth = task("晚二", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(1), at(5), false, at(1));
        assertEquals(List.of(first, second), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 0, 2)));
        assertEquals(List.of(third, fourth), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 1, 2)));
    }

    @Test
    void allDayTiesFallBackToCreatedTimeAndId() {
        long older = task("同日全天A", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(5), at(6), true, at(1));
        long newer = task("同日全天B", "正文", TaskStatus.IN_PROGRESS, 10, 1, 1,
                at(5), at(6), true, at(2));
        java.sql.Timestamp effective = new java.sql.Timestamp(
                businessStart(at(6)).minusMillis(1).toEpochMilli());
        jdbc.update("UPDATE task SET effective_end_time=? WHERE id IN (?,?)",
                effective, older, newer);
        assertEquals(List.of(newer, older), ids(rows(List.of(TaskStatus.IN_PROGRESS), null,
                null, null, null, 0, 20)));
    }

    private Page<TaskListRow> rows(List<TaskStatus> statuses, String keyword,
                                   List<Long> searchUserIds, Instant start, Instant end,
                                   int page, int size) {
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, keyword,
                searchUserIds != null && !searchUserIds.isEmpty(),
                searchUserIds == null || searchUserIds.isEmpty()
                        ? List.of(-1L) : searchUserIds,
                start, end,
                start == null ? null : businessStart(start),
                end == null ? null : businessStart(end).plusSeconds(86_400),
                true, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(page, size));
    }

    private Page<TaskListRow> rowsWithPeople(List<TaskStatus> statuses, String keyword,
                                             List<Long> searchUserIds, Instant start,
                                             Instant end, boolean viewAll, int page, int size) {
        return repository.findSummaryRowsFiltered(
                statuses, TaskStatus.IN_PROGRESS, keyword,
                !searchUserIds.isEmpty(), searchUserIds,
                start, end,
                start == null ? null : businessStart(start),
                end == null ? null : businessStart(end).plusSeconds(86_400),
                viewAll, false, false, false, false, 10, List.of(-1L), 1L,
                false, false, null, false, false, null, null, null, false, null, PageRequest.of(page, size));
    }

    private long task(String name, String detail, TaskStatus status, int departmentId,
                      long creatorId, long responsibleId, Instant start, Instant end,
                      boolean allDay, Instant createdTime) {
        long effectiveEnd = allDay
                ? businessStart(end).plusSeconds(86_400).minusMillis(1).toEpochMilli()
                : end.toEpochMilli();
        jdbc.update("INSERT INTO task(name,detail,creator_id,department_id,responsible_user_id,"
                        + "start_time,end_time,status,all_day,effective_end_time,created_time) "
                        + "VALUES (?,?,?,?,?,?,?,?,?,?,?)",
                name, detail, creatorId, departmentId, responsibleId,
                new java.sql.Timestamp(start.toEpochMilli()),
                new java.sql.Timestamp(end.toEpochMilli()),
                status.name(), allDay ? 1 : 0,
                new java.sql.Timestamp(effectiveEnd),
                new java.sql.Timestamp(createdTime.toEpochMilli()));
        return jdbc.queryForObject("SELECT MAX(id) FROM task", Long.class);
    }

    private void link(long taskId, long userId) {
        jdbc.update("INSERT INTO task_user(task_id,user_id,disabled) VALUES (?,?,0)",
                taskId, userId);
    }

    private List<Long> people(String keyword) {
        return repository.findSearchPeople().stream()
                .filter(person -> com.pandora.server.services.TaskModule.TaskKeywordMatcher.matches(
                        person, keyword))
                .map(com.pandora.server.requests.TaskSearchPerson::id).toList();
    }

    private static List<Long> ids(Page<TaskListRow> page) {
        return page.getContent().stream().map(TaskListRow::id).toList();
    }

    private static Instant at(int day) {
        return LocalDateTime.of(2026, 10, day, 9, 0).toInstant(ZONE);
    }

    private static Instant businessStart(Instant instant) {
        return instant.atZone(ZONE).toLocalDate().atStartOfDay().toInstant(ZONE);
    }
}
