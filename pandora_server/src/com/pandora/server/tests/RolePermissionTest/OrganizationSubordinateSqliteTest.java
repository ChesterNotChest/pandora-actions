package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.tests.shared.OrganizationFixtures;

import com.pandora.server.services.UserModule.UserFacts;
import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;
import com.pandora.server.tests.TaskUserTest.FakeTaskUserRepository;
import com.pandora.server.tests.TaskTest.FakeTaskRepository;
import com.pandora.server.services.UserModule.UserFactsAdapter;
import com.pandora.server.repositories.RolePermissionRepository.RolePermissionRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.TaskSummaryResponse;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.ResourceFacts;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.boot.jdbc.test.autoconfigure.JdbcTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.RowMapper;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.repositories.TaskRepository.TaskRepository;

/**
 * 当前 A 单值组织 schema 上真实 SQL 的锚点矩阵。
 *
 * <p>直接执行生产只读适配器与统一 hier 原语，不使用内存假组织事实。
 * 覆盖部门直属/团队成员/负责人槽、根同级、候选池、状态变更即时失权、
 * 任务查看并集与非法负责人安全拒绝。
 */
@JdbcTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1",
        "spring.datasource.hikari.pool-name=pandora-org-anchor-sqlite-pool"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS app_user",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE app_user (user_id BIGINT PRIMARY KEY, username TEXT, real_name TEXT, "
                + "position_name TEXT, status TEXT, department_id INTEGER, team_id INTEGER)",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, status TEXT)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY, team_name TEXT, dept_id INTEGER, "
                + "leader_id BIGINT, status TEXT)",
        "INSERT INTO app_user VALUES "
                + "(1,'admin1','管理员','管理员','ENABLED',NULL,NULL),"
                + "(2,'founder1','创始人','创始人','ENABLED',NULL,NULL),"
                + "(3,'head1','A部负责人','部门老总','ENABLED',1,NULL),"
                + "(4,'lead11','A1负责人','团队长','ENABLED',1,11),"
                + "(5,'staff11','A1员工','员工','ENABLED',1,11),"
                + "(6,'lead12','A2负责人','团队长','ENABLED',1,12),"
                + "(7,'staff12','A2员工','员工','ENABLED',1,12),"
                + "(8,'direct1','A部直属','员工','ENABLED',1,NULL),"
                + "(9,'lead21','B1负责人','团队长','ENABLED',2,21),"
                + "(10,'head2','B部负责人','部门老总','ENABLED',2,NULL),"
                + "(11,'pool','候选池员工','员工','ENABLED',NULL,NULL)",
        "INSERT INTO department VALUES (1,'A部',3,'ENABLED'),(2,'B部',10,'ENABLED')",
        "INSERT INTO team VALUES (11,'A1',1,4,'ENABLED'),(12,'A2',1,6,'ENABLED'),"
                + "(21,'B1',2,9,'ENABLED')"
})
public class OrganizationSubordinateSqliteTest {

    private static final String URL = "jdbc:sqlite:file:org-anchor-" + UUID.randomUUID()
            + "?mode=memory&cache=shared";

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> URL);
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    JdbcTemplate jdbc;

    TaskOrganizationFacts facts;
    OrganizationHierarchy hierarchy;
    TaskReviewerResolver reviewers;
    TaskPermission permission;
    FakeTaskRepository tasks;
    FakeTaskUserRepository relations;

    @BeforeEach
    void setUp() {
        facts = new TaskOrganizationJdbcAdapter(jdbc);
        hierarchy = new OrganizationHierarchy(facts);
        reviewers = new TaskReviewerResolver(facts, hierarchy);
        tasks = new FakeTaskRepository();
        relations = new FakeTaskUserRepository(tasks);
        permission = new TaskPermission(facts, hierarchy, reviewers, relations,
                FakePermissionCriteria.authoritativeMatrix());
    }

    @Test
    void anchorHierMatrix() {
        // 纯读：所有锚点判断前后，用户/部门/团队行与负责人槽、状态完全不变。
        String before = readOnlySnapshot();
        for (long anchor : List.of(1L, 2L, 3L, 4L, 5L, 8L, 11L)) {
            for (long viewer : List.of(1L, 2L, 3L, 4L, 5L, 6L, 8L, 9L, 10L, 11L)) {
                hierarchy.personAnchorHit(anchor, viewer);
            }
            hierarchy.departmentAnchorHit(1, anchor);
            hierarchy.departmentAnchorHit(2, anchor);
            hierarchy.teamAnchorHit(11, anchor);
            hierarchy.teamAnchorHit(21, anchor);
            hierarchy.collectionScope(anchor);
        }
        assertEquals(before, readOnlySnapshot(), "权限读取不得写入或修复组织事实");

        // 人员锚点自身及实际有效祖先；其他团队/部门不命中。
        assertTrue(hierarchy.personAnchorHit(5L, 5L));
        assertTrue(hierarchy.personAnchorHit(5L, 4L));
        assertTrue(hierarchy.personAnchorHit(5L, 3L));
        assertTrue(hierarchy.personAnchorHit(5L, 2L));
        assertTrue(hierarchy.personAnchorHit(5L, 1L));
        assertFalse(hierarchy.personAnchorHit(5L, 6L));
        assertFalse(hierarchy.personAnchorHit(5L, 9L));
        assertFalse(hierarchy.personAnchorHit(5L, 10L));

        // 部门直属成员只到部门负责人与根，不虚构团队路径。
        assertTrue(hierarchy.personAnchorHit(8L, 8L));
        assertTrue(hierarchy.personAnchorHit(8L, 3L));
        assertTrue(hierarchy.personAnchorHit(8L, 2L));
        assertFalse(hierarchy.personAnchorHit(8L, 4L));
        assertFalse(hierarchy.personAnchorHit(8L, 10L));

        // 候选池普通人只有本人与根，部门/团队负责人均不命中。
        assertTrue(hierarchy.personAnchorHit(11L, 11L));
        assertTrue(hierarchy.personAnchorHit(11L, 2L));
        assertTrue(hierarchy.personAnchorHit(11L, 1L));
        assertFalse(hierarchy.personAnchorHit(11L, 3L));
        assertFalse(hierarchy.personAnchorHit(11L, 4L));
        assertFalse(hierarchy.personAnchorHit(11L, 9L));

        // 根同级人员锚点互不命中；部门组织锚点对二者都命中。
        assertFalse(hierarchy.personAnchorHit(1L, 2L));
        assertFalse(hierarchy.personAnchorHit(2L, 1L));
        assertTrue(hierarchy.departmentAnchorHit(1, 1L));
        assertTrue(hierarchy.departmentAnchorHit(1, 2L));

        // 部门组织锚点只命中本部门有效负责人与根。
        assertTrue(hierarchy.departmentAnchorHit(1, 3L));
        assertTrue(hierarchy.departmentAnchorHit(1, 2L));
        assertTrue(hierarchy.departmentAnchorHit(1, 1L));
        assertFalse(hierarchy.departmentAnchorHit(1, 4L));
        assertFalse(hierarchy.departmentAnchorHit(1, 8L));
        assertFalse(hierarchy.departmentAnchorHit(2, 3L));

        // 团队组织锚点命中团队负责人、父部门负责人与根，不命中成员/无关分支。
        assertTrue(hierarchy.teamAnchorHit(11, 4L));
        assertTrue(hierarchy.teamAnchorHit(11, 3L));
        assertTrue(hierarchy.teamAnchorHit(11, 2L));
        assertTrue(hierarchy.teamAnchorHit(11, 1L));
        assertFalse(hierarchy.teamAnchorHit(11, 5L));
        assertFalse(hierarchy.teamAnchorHit(11, 6L));
        assertFalse(hierarchy.teamAnchorHit(21, 4L));

        // 集合范围与单项命中来自同一事实：团队/部门/本人/候选池。
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.TEAM,
                hierarchy.collectionScope(4L).kind());
        assertEquals(Set.of(4L, 5L), Set.copyOf(facts.activeMemberIdsOfTeam(11)));
        assertTrue(permission.viewScope(4L).teamMemberIds().contains(5L));
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.DEPARTMENT,
                hierarchy.collectionScope(3L).kind());
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.SELF,
                hierarchy.collectionScope(5L).kind());
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.ALL,
                hierarchy.collectionScope(1L).kind());
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.NONE,
                hierarchy.collectionScope(11L).kind());

        // 停用人员/团队/部门，路径立即失效，不保留曾归属。
        jdbc.update("update app_user set status='DISABLED' where user_id=5");
        assertFalse(hierarchy.personAnchorHit(5L, 5L));
        assertFalse(hierarchy.personAnchorHit(5L, 4L));
        assertFalse(hierarchy.personAnchorHit(5L, 3L));
        jdbc.update("update app_user set status='ENABLED' where user_id=5");

        jdbc.update("update team set status='DISABLED' where team_id=11");
        assertFalse(hierarchy.teamAnchorHit(11, 4L));
        assertFalse(hierarchy.personAnchorHit(5L, 5L));
        assertFalse(hierarchy.personAnchorHit(5L, 3L));
        jdbc.update("update team set status='ENABLED' where team_id=11");

        jdbc.update("update department set status='DISABLED' where dept_id=1");
        assertFalse(hierarchy.departmentAnchorHit(1, 3L));
        assertFalse(hierarchy.teamAnchorHit(11, 4L));
        assertFalse(hierarchy.personAnchorHit(5L, 5L));
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.NONE,
                hierarchy.collectionScope(5L).kind());
        jdbc.update("update department set status='ENABLED' where dept_id=1");

        // 错误部门/团队配对不是有效成员节点，不能创造任何路径。
        jdbc.update("insert into app_user values "
                + "(12,'conflict','矛盾成员','员工','ENABLED',2,11)");
        assertFalse(hierarchy.personAnchorHit(12L, 12L));
        assertFalse(hierarchy.personAnchorHit(12L, 4L));
        assertFalse(hierarchy.personAnchorHit(12L, 10L));
        assertFalse(hierarchy.personAnchorHit(12L, 2L));
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.NONE,
                hierarchy.collectionScope(12L).kind());
        jdbc.update("update app_user set department_id=1 where user_id=12");
        assertTrue(hierarchy.personAnchorHit(12L, 12L));
        assertTrue(hierarchy.personAnchorHit(12L, 4L));
        assertTrue(hierarchy.personAnchorHit(12L, 3L));

        // 离职人员不得以空归属取得候选池顶层路径。
        jdbc.update("insert into app_user values "
                + "(13,'left-pool','离职候选','员工','DISABLED',NULL,NULL)");
        assertFalse(hierarchy.personAnchorHit(13L, 13L));
        assertFalse(hierarchy.personAnchorHit(13L, 2L));
        assertFalse(hierarchy.personAnchorHit(13L, 1L));

        // 负责人槽位事实决定路径，不依赖 UI 位置、rank 或缓存。
        jdbc.update("update department set leader_id=8 where dept_id=1");
        assertTrue(hierarchy.departmentAnchorHit(1, 8L));
        assertFalse(hierarchy.departmentAnchorHit(1, 3L));
        assertTrue(hierarchy.personAnchorHit(5L, 8L));
        assertFalse(hierarchy.personAnchorHit(5L, 3L));
    }

    @Test
    void permissionServiceHieSelfUsesEffectiveAffiliation() {
        RolePermissionRepository hieMatrix = mock(RolePermissionRepository.class);
        when(hieMatrix.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "hie:view:jrnl")));
        UserFactsAdapter userFacts = new UserFactsAdapter(mock(UserRepository.class), null, hierarchy);
        PermissionService permissions = new PermissionService(hieMatrix, authorization -> 5L, userFacts);
        UserFact employee = new UserFact(5L, Role.EMPLOYEE);
        ResourceFacts self = ResourceFacts.ownedBy(employee);

        assertTrue(permissions.can(employee, PermissionOperation.view,
                PermissionResource.jrnl, self), "有效成员本人命中 hie");

        jdbc.update("update app_user set team_id=21 where user_id=5");
        assertFalse(permissions.can(employee, PermissionOperation.view,
                        PermissionResource.jrnl, self),
                "错误部门/团队配对的本人不得命中 hie");

        jdbc.update("update app_user set team_id=11 where user_id=5");
        jdbc.update("update department set status='DISABLED' where dept_id=1");
        assertFalse(permissions.can(employee, PermissionOperation.view,
                        PermissionResource.jrnl, self),
                "停用部门中的本人不得命中 hie");
        jdbc.update("update department set status='ENABLED' where dept_id=1");

        jdbc.update("update team set status='DISABLED' where team_id=11");
        assertFalse(permissions.can(employee, PermissionOperation.view,
                        PermissionResource.jrnl, self),
                "停用团队中的本人不得命中 hie");
        jdbc.update("update team set status='ENABLED' where team_id=11");

        jdbc.update("update app_user set status='DISABLED' where user_id=5");
        assertFalse(permissions.can(employee, PermissionOperation.view,
                        PermissionResource.jrnl, self),
                "离职本人不得命中 hie");
        jdbc.update("update app_user set status='ENABLED' where user_id=5");

        // 候选池合法本人仍按有效顶层节点命中；离职候选池与错误配对不命中。
        UserFact candidate = new UserFact(11L, Role.EMPLOYEE);
        assertTrue(permissions.can(candidate, PermissionOperation.view,
                PermissionResource.jrnl, ResourceFacts.ownedBy(candidate)));
        jdbc.update("insert into app_user values "
                + "(13,'left-pool','离职候选','员工','DISABLED',NULL,NULL)");
        assertFalse(permissions.can(new UserFact(13L, Role.EMPLOYEE), PermissionOperation.view,
                PermissionResource.jrnl, ResourceFacts.ownedBy(new UserFact(13L, Role.EMPLOYEE))));
        jdbc.update("insert into app_user values "
                + "(12,'conflict','矛盾成员','员工','ENABLED',2,11)");
        assertFalse(permissions.can(new UserFact(12L, Role.EMPLOYEE), PermissionOperation.view,
                PermissionResource.jrnl, ResourceFacts.ownedBy(new UserFact(12L, Role.EMPLOYEE))));

        // slf/crt 保持独立原有语义：不因 hie 的组织有效性检查而被改写。
        RolePermissionRepository slfMatrix = mock(RolePermissionRepository.class);
        when(slfMatrix.findActive(Role.EMPLOYEE, "view", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "slf:view:jrnl")));
        PermissionService slf = new PermissionService(slfMatrix, authorization -> 5L, userFacts);
        assertTrue(slf.can(employee, PermissionOperation.view, PermissionResource.jrnl, self));
        RolePermissionRepository crtMatrix = mock(RolePermissionRepository.class);
        when(crtMatrix.findActive(Role.EMPLOYEE, "edit", "jrnl"))
                .thenReturn(Optional.of(OrganizationFixtures.config(Role.EMPLOYEE, "crt:edit:jrnl")));
        PermissionService crt = new PermissionService(crtMatrix, authorization -> 5L, userFacts);
        assertTrue(crt.can(employee, PermissionOperation.edit, PermissionResource.jrnl, self));
    }

    @Test
    void subordinateIdsUsesBoundedSnapshotQueries() {
        CountingJdbcTemplate counting = new CountingJdbcTemplate(jdbc.getDataSource());
        UserFactsAdapter adapter = new UserFactsAdapter(mock(UserRepository.class), null,
                new OrganizationHierarchy(new TaskOrganizationJdbcAdapter(counting)));

        counting.reset();
        Set<Long> before = adapter.subordinateIds(3L);
        assertEquals(Set.of(4L, 5L, 6L, 7L, 8L), before);
        assertEquals(3, counting.queries(), "人员/部门/团队各一条批量查询");

        for (int id = 20; id < 40; id++) {
            jdbc.update("insert into app_user values (?,?,?,?,?,?,?)",
                    (long) id, "u" + id, "用户" + id, "员工", "ENABLED", 1, 11);
        }
        counting.reset();
        Set<Long> after = adapter.subordinateIds(3L);
        assertEquals(25, after.size(), "新增部门成员进入同一集合事实");
        assertEquals(3, counting.queries(), "人员规模增长不得产生逐人查询");
    }

    private static final class CountingJdbcTemplate extends JdbcTemplate {
        private int queries;

        private CountingJdbcTemplate(javax.sql.DataSource dataSource) {
            super(dataSource);
        }

        private void reset() {
            queries = 0;
        }

        private int queries() {
            return queries;
        }

        @Override
        public <T> List<T> query(String sql, RowMapper<T> rowMapper) {
            queries++;
            return super.query(sql, rowMapper);
        }

        @Override
        public <T> List<T> query(String sql, RowMapper<T> rowMapper, Object... args) {
            queries++;
            return super.query(sql, rowMapper, args);
        }
    }

    private String readOnlySnapshot() {
        return jdbc.queryForList("select * from app_user order by user_id").toString()
                + "|" + jdbc.queryForList("select * from department order by dept_id")
                + "|" + jdbc.queryForList("select * from team order by team_id");
    }

    @Test
    void departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment() {
        for (long member : List.of(4L, 5L, 6L, 7L, 8L)) {
            assertTrue(hierarchy.personAnchorHit(member, 3L), "部门负责人命中本部门成员");
            assertTrue(permission.canViewPersonCalendar(3L, member));
        }
        assertFalse(hierarchy.personAnchorHit(9L, 3L));
        assertFalse(permission.canViewPersonCalendar(3L, 9L));
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.DEPARTMENT,
                hierarchy.collectionScope(3L).kind());
    }

    @Test
    void teamLeadExcludesOtherTeamEvenInSameDepartment() {
        assertTrue(hierarchy.personAnchorHit(5L, 4L));
        assertFalse(hierarchy.personAnchorHit(7L, 4L));
        assertFalse(permission.canViewPersonCalendar(4L, 7L));
        assertTrue(permission.canViewPersonCalendar(4L, 4L));
        assertEquals(Set.of(4L, 5L), Set.copyOf(
                facts.activeMemberIdsOfTeam(11)));
        assertEquals(OrganizationHierarchy.CollectionScope.Kind.TEAM,
                hierarchy.collectionScope(4L).kind());
    }

    @Test
    void founderUsesLowerPositionsWithoutOrganizationalMembership() {
        for (long person : List.of(3L, 4L, 5L, 6L, 7L, 8L, 9L, 10L, 11L)) {
            assertTrue(hierarchy.personAnchorHit(person, 2L));
        }
        assertFalse(hierarchy.personAnchorHit(1L, 2L), "根同级人员锚点不互为上级");
        assertTrue(hierarchy.personAnchorHit(11L, 1L));
        assertFalse(hierarchy.personAnchorHit(11L, 3L), "候选池不挂部门负责人");
        assertFalse(hierarchy.collectionScope(11L).allowed());
    }

    @Test
    void leadershipMembershipAndStatusChangesRevokeImmediately() {
        assertTrue(hierarchy.personAnchorHit(5L, 4L));
        jdbc.update("update app_user set status='DISABLED' where user_id=5");
        assertFalse(hierarchy.personAnchorHit(5L, 4L));
        jdbc.update("update team set status='DISABLED' where team_id=11");
        assertFalse(hierarchy.teamAnchorHit(11, 4L));
        jdbc.update("update department set status='DISABLED' where dept_id=1");
        assertFalse(hierarchy.departmentAnchorHit(1, 3L));
        assertFalse(hierarchy.personAnchorHit(5L, 3L));
    }

    @Test
    void singleAffiliationAndOrganizationStatusAreAuthoritative() {
        jdbc.update("update app_user set department_id=2, team_id=21 where user_id=8");
        assertFalse(hierarchy.personAnchorHit(8L, 3L), "A 部直属成员调往 B 部后失权");
        assertTrue(hierarchy.personAnchorHit(8L, 10L));
        jdbc.update("update app_user set status='DISABLED' where user_id=7");
        assertFalse(permission.canViewPersonCalendar(6L, 7L));
        jdbc.update("update app_user set status='ENABLED' where user_id=7");
        assertTrue(permission.canViewPersonCalendar(6L, 7L), "复职按当前事实恢复人员锚点");
    }

    @Test
    void conflictingTeamDepartmentMembershipDoesNotExpandSingleOrCollectionScope() {
        // 团队 11 属于部门 1；人员 12 的部门是 2 却挂在团队 11，属于历史非法状态。
        jdbc.update("insert into app_user values "
                + "(12,'conflict','矛盾成员','员工','ENABLED',2,11)");
        Instant at = Instant.parse("2026-10-01T00:00:00Z");

        assertEquals(List.of(4L, 5L), facts.activeMemberIdsOfTeam(11));
        assertFalse(facts.activeMemberIdsOfTeam(11).contains(12L));
        assertFalse(permission.viewScope(4L).teamMemberIds().contains(12L),
                "集合范围不得因矛盾部门/团队成员扩张");
        assertEquals(TaskPermission.TaskViewScope.Kind.TEAM,
                permission.viewScope(4L).kind());

        Task conflictingOwner = tasks.seed(111, 12L, TaskStatus.IN_PROGRESS,
                at, at.plusSeconds(3600), at, null, 1, 12L);
        assertFalse(permission.canView(4L, conflictingOwner),
                "矛盾负责人的人员锚点不能借团队范围查看单项");
        assertFalse(permission.canView(12L, conflictingOwner));
        assertFalse(permission.canEdit(12L, conflictingOwner));

        Task valid = tasks.seed(112, 5L, TaskStatus.IN_PROGRESS,
                at, at.plusSeconds(3600), at, null, 1, 5L);
        assertTrue(permission.canView(4L, valid), "有效团队成员仍正常进入范围");
    }

    @Test
    void taskViewAnchorUnionUsesCurrentOrganizationFacts() {
        Instant at = Instant.parse("2026-10-01T00:00:00Z");
        Task task = tasks.seed(101, 5L, TaskStatus.PENDING_REVIEW,
                at, at.plusSeconds(3600), at, null, 1, 5L);
        assertTrue(permission.canView(5L, task), "负责人自身");
        assertTrue(permission.canView(4L, task), "团队负责人人员锚点");
        assertTrue(permission.canView(3L, task), "部门组织锚点");
        assertTrue(permission.canView(2L, task), "根组织锚点");
        assertFalse(permission.canView(9L, task), "无关部门");
        assertEquals(4L, permission.currentReviewer(task).orElseThrow());
        assertTrue(permission.canReview(4L, task));
        assertFalse(permission.canReview(3L, task), "唯一审核人优先于更远部门负责人");
        assertFalse(permission.canEdit(4L, task), "审核人不是负责人");
    }

    @Test
    void effectiveSelfAssociationSurvivesOrganizationBoundaryButDoesNotGrantReview() {
        Instant at = Instant.parse("2026-10-01T00:00:00Z");
        Task task = tasks.seed(102, 5L, TaskStatus.IN_PROGRESS,
                at, at.plusSeconds(3600), at, null, 1, 5L);
        relations.seed(102, 8L, null);
        assertTrue(permission.canView(8L, task), "有效关联人自身查看锚点");
        assertFalse(permission.canEdit(8L, task));
        assertFalse(permission.canReview(8L, task));

        Task invalidOwner = tasks.seed(103, 9L, TaskStatus.IN_PROGRESS,
                at, at.plusSeconds(3600), at, null, 1, 9L);
        relations.seed(103, 5L, null);
        assertTrue(permission.canView(5L, invalidOwner), "有效关联人仍可查看");
        assertFalse(permission.canEdit(5L, invalidOwner));
        assertFalse(permission.canReview(5L, invalidOwner));
        assertTrue(permission.currentReviewer(invalidOwner).isEmpty(),
                "未完成非法负责人不得解析审核人");
    }

    private static List<Long> ids(List<TaskSummaryResponse> rows) {
        return rows.stream().map(TaskSummaryResponse::id).toList();
    }
}
