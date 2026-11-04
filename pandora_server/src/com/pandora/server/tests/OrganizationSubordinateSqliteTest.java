package com.pandora.server.tests;

import com.pandora.server.adapters.UserFactsAdapter;
import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

/** Production JPQL on isolated SQLite; never connects to development/business data. */
@DataJpaTest(properties = {"spring.config.import=", "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect"})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team", "DROP TABLE IF EXISTS user_department",
        "DROP TABLE IF EXISTS team", "DROP TABLE IF EXISTS department",
        "CREATE TABLE department (dept_id INTEGER PRIMARY KEY, dept_name TEXT, leader_id BIGINT, status TEXT)",
        "CREATE TABLE team (team_id INTEGER PRIMARY KEY, team_name TEXT, dept_id INTEGER, leader_id BIGINT, status TEXT)",
        "CREATE TABLE user_department (id INTEGER PRIMARY KEY, user_id BIGINT, dept_id INTEGER, status TEXT)",
        "CREATE TABLE user_team (id INTEGER PRIMARY KEY, user_id BIGINT, team_id INTEGER, disabled BOOLEAN)",
        "DROP TABLE IF EXISTS app_user",
        "CREATE TABLE app_user ("
                + "user_id INTEGER PRIMARY KEY AUTOINCREMENT, "
                + "username VARCHAR(64) NOT NULL, "
                + "password_hash VARCHAR(100) NOT NULL, "
                + "real_name VARCHAR(64) NOT NULL, "
                + "id_card VARCHAR(18), email VARCHAR(128), birthday DATE, "
                + "position_name VARCHAR(16) NOT NULL, "
                + "phone VARCHAR(32), "
                + "mbti VARCHAR(4), avatar_path VARCHAR(255), "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP, updated_at TIMESTAMP, "
                + "UNIQUE (username))"
})
class OrganizationSubordinateSqliteTest {
    private static final String URL = "jdbc:sqlite:file:org-scope-" + UUID.randomUUID() + "?mode=memory&cache=shared";
    @DynamicPropertySource static void database(DynamicPropertyRegistry r) {
        r.add("spring.datasource.url", () -> URL);
        r.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }
    @Autowired EntityManager em;
    @Autowired UserRepository users;
    UserFactsAdapter facts;
    TaskPermission tasks;
    FakeTaskUserRepository relations;
    JournalAccess journals;
    @BeforeEach void seed() {
        String[] positions = {"管理员", "创始人", "部门老总", "团队长", "员工", "团队长", "员工", "员工", "员工", "部门老总"};
        for (int i = 0; i < positions.length; i++) {
            em.createNativeQuery("insert into app_user(user_id,username,password_hash,real_name,position_name,status) values (:id,:name,'unused',:name,:position,'ENABLED')")
                    .setParameter("id", i+1).setParameter("name", "scope"+(i+1)).setParameter("position",positions[i]).executeUpdate();
        }
        sql("insert into department values (1,'A',3,'ENABLED'),(2,'B',10,'ENABLED')");
        sql("insert into team values (11,'A1',1,4,'ENABLED'),(12,'A2',1,6,'ENABLED'),(21,'B1',2,6,'ENABLED')");
        // 团队 21 的负责人 6 必须同时属于部门 2；补上这条有效关系，避免构造生产路径不可产生的负责人缺部门状态。
        sql("insert into user_department values (1,4,1,'ENABLED'),(2,5,1,'ENABLED'),(3,6,1,'ENABLED'),(4,7,1,'ENABLED'),(5,8,1,'ENABLED'),(6,9,2,'ENABLED'),(7,6,2,'ENABLED')");
        sql("insert into user_team values (1,5,11,false),(2,7,12,false),(3,9,21,false)");
        facts = new UserFactsAdapter(users,em);
        var matrix = org.mockito.Mockito.mock(com.pandora.server.repositories.RolePermissionRepository.class);
        org.mockito.Mockito.when(matrix.findActive(org.mockito.ArgumentMatchers.any(),
                org.mockito.ArgumentMatchers.eq("view"), org.mockito.ArgumentMatchers.eq("jrnl")))
                .thenAnswer(call -> Optional.of(new RolePermission() {
                    @Override public String getPermissionEntityName() {
                        return (call.getArgument(0) == Role.ADMIN ? "mng" : "hie") + ":view:jrnl";
                    }
                }));
        var permissions = new PermissionService(matrix, auth -> 3L, facts);
        journals = new JournalAccess(permissions,facts);
        relations = new FakeTaskUserRepository(new FakeTaskRepository());
        tasks = new TaskPermission(new UserTaskActorFacts(facts), FakePermissionCriteria.authoritativeMatrix(), relations);
    }
    void sql(String statement) { em.createNativeQuery(statement).executeUpdate(); em.clear(); }
    @Test void departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment() {
        assertEquals(Set.of(4L,5L,6L,7L,8L), facts.subordinateIds(3));
        for (long target : List.of(4L,5L,6L,7L,8L)) {
            assertTrue(journals.can(facts.findFresh(3).orElseThrow(),facts.findFresh(target).orElseThrow(),PermissionOperation.view));
            assertTrue(tasks.canView(3,100,target));
            assertTrue(tasks.canReview(3,target));
            assertTrue(tasks.canViewPersonCalendar(3,target));
            assertTrue(tasks.viewScope(3).creatorIds().contains(target));
        }
        assertFalse(journals.can(facts.findFresh(3).orElseThrow(),facts.findFresh(9).orElseThrow(),PermissionOperation.view));
        assertFalse(tasks.canView(3,100,9));
        assertFalse(tasks.canReview(3,9));
        assertFalse(tasks.canViewPersonCalendar(3,9));
        assertFalse(tasks.viewScope(3).creatorIds().contains(9L));
    }
    @Test void teamLeadExcludesOtherTeamEvenInSameDepartment() {
        assertEquals(Set.of(5L),facts.subordinateIds(4));
        assertTrue(tasks.canView(4,100,5));
        assertTrue(tasks.canReview(4,5));
        assertFalse(tasks.canView(4,100,7));
        assertFalse(tasks.canViewPersonCalendar(4,7));
        assertTrue(tasks.canViewPersonCalendar(4,4));
        assertFalse(tasks.canReview(4,7));
        assertFalse(journals.can(facts.findFresh(4).orElseThrow(),facts.findFresh(7).orElseThrow(),PermissionOperation.view));
    }
    @Test void founderUsesLowerPositionsWithoutOrganizationalMembership() {
        assertEquals(Set.of(3L,4L,5L,6L,7L,8L,9L,10L),facts.subordinateIds(2));
        assertTrue(tasks.canView(2,100,9));
        assertTrue(tasks.canReview(2,10));
        assertFalse(tasks.canReview(2,1));
        assertTrue(journals.can(facts.findFresh(2).orElseThrow(),facts.findFresh(9).orElseThrow(),PermissionOperation.view));
    }
    @Test void leadershipMembershipAndStatusChangesRevokeImmediately() {
        assertTrue(facts.subordinateIds(4).contains(5L));
        sql("update team set leader_id=6 where team_id=11");
        assertTrue(facts.subordinateIds(4).isEmpty());
        assertEquals(Set.of(5L,7L,9L),facts.subordinateIds(6));
        sql("update user_team set disabled=true where user_id=5");
        assertEquals(Set.of(7L,9L),facts.subordinateIds(6));
        sql("update team set status='DISABLED' where team_id=12");
        assertEquals(Set.of(9L),facts.subordinateIds(6));
        sql("update department set status='DISABLED' where dept_id=2");
        assertTrue(facts.subordinateIds(6).isEmpty());
    }
    @Test void multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize() {
        sql("update department set leader_id=3 where dept_id=2");
        assertTrue(facts.subordinateIds(3).contains(9L));
        sql("update user_department set status='DISABLED' where user_id=9");
        assertFalse(facts.subordinateIds(3).contains(9L));
        sql("update app_user set status='DISABLED' where user_id=8");
        assertFalse(facts.subordinateIds(3).contains(8L));
        sql("update department set leader_id=10 where dept_id=1");
        sql("update department set leader_id=10 where dept_id=2");
        assertTrue(facts.subordinateIds(3).isEmpty());
    }
    @Test void commentsAndTagsInheritCurrentTargetViewScope() {
        var targetEntities = org.mockito.Mockito.mock(EntityManager.class);
        var now = java.time.Instant.parse("2026-11-02T00:00:00Z");
        for (long id : List.of(5L,7L)) {
            org.mockito.Mockito.when(targetEntities.find(Task.class,id))
                    .thenReturn(Task.create("scope","body",id,now,now,TaskStatus.IN_PROGRESS,now));
            org.mockito.Mockito.when(targetEntities.find(Journal.class,id))
                    .thenReturn(new Journal("body",id,java.time.LocalDate.of(2026,11,2)));
        }
        var access = new TargetAccess(targetEntities,tasks,journals,facts,TestBusinessDate.configured());
        var lead = facts.findFresh(4).orElseThrow();
        for (var type : TargetType.values()) {
            assertTrue(access.canView(lead,type,5L));
            assertFalse(access.canView(lead,type,7L));
            assertFalse(access.canView(lead,type,999L));
            assertDoesNotThrow(() -> access.require(lead,type,5L,false,false));
            assertThrows(BusinessException.class,() -> access.require(lead,type,7L,false,false));
        }
        sql("update team set leader_id=6 where team_id=11");
        assertFalse(access.canView(lead,TargetType.TASK,5L));
        assertFalse(access.canView(lead,TargetType.JOURNAL,5L));
        assertThrows(BusinessException.class,() -> access.require(lead,TargetType.TASK,5L,false,false));
        assertThrows(BusinessException.class,() -> access.require(lead,TargetType.JOURNAL,5L,false,false));
    }
    @Test void effectiveSelfAssociationSurvivesOrganizationBoundaryButDoesNotGrantReview() {
        assertFalse(tasks.canView(4,100,9));
        var relation = relations.save(TaskUser.create(100L,4L));
        assertTrue(tasks.canView(4,100,9));
        assertFalse(tasks.canReview(4,9));
        relation.disable();
        assertFalse(tasks.canView(4,100,9));
    }

}
