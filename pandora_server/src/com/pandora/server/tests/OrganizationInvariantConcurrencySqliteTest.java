package com.pandora.server.tests;

import com.pandora.server.ports.CurrentActorPort;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.ports.UserLifecycleLockPort;
import com.pandora.server.repositories.DepartmentRepository;
import com.pandora.server.repositories.RolePermissionRepository;
import com.pandora.server.repositories.TeamRepository;
import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.repositories.UserTeamRepository;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.TeamDetail;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.schema.Department;
import com.pandora.server.schema.Team;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.RecordStatus;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.RolePermission;
import com.pandora.server.schema.UserDepartment;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.DepartmentService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RelationLifecycleService;
import com.pandora.server.services.TeamMemberFacts;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.UserDepartmentService;
import com.pandora.server.services.UserFacts;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.data.jpa.test.autoconfigure.DataJpaTest;
import org.springframework.boot.jdbc.test.autoconfigure.AutoConfigureTestDatabase;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 用户—部门关系移除与团队创建/负责人变更的真实并发交错。
 *
 * <p>两路径都在数据库部门行上取锁：先完成的路径提交后，后进入者必须看到新的
 * 已提交关系，不能留下「团队负责人不属于其所在部门」。测试用文件 SQLite 的
 * 真实事务与写锁执行；不连接开发库、业务库或任何外部数据库。MySQL 方言与
 * READ_COMMITTED 行锁行为无法在本机执行，见最终验证限制说明。
 */
@DataJpaTest(properties = {
        "spring.config.import=",
        "spring.flyway.enabled=false",
        "spring.jpa.hibernate.ddl-auto=none",
        "spring.jpa.database-platform=org.hibernate.community.dialect.SQLiteDialect",
        "spring.datasource.hikari.maximum-pool-size=2",
        "spring.datasource.hikari.minimum-idle=1"
})
@AutoConfigureTestDatabase(replace = AutoConfigureTestDatabase.Replace.NONE)
@Transactional(propagation = Propagation.NOT_SUPPORTED)
@Sql(statements = {
        "DROP TABLE IF EXISTS user_team",
        "DROP TABLE IF EXISTS user_department",
        "DROP TABLE IF EXISTS team",
        "DROP TABLE IF EXISTS department",
        "CREATE TABLE department ("
                + "dept_id INTEGER PRIMARY KEY AUTOINCREMENT, dept_name VARCHAR(64) NOT NULL, "
                + "leader_id BIGINT, status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)",
        "CREATE TABLE team ("
                + "team_id INTEGER PRIMARY KEY AUTOINCREMENT, team_name VARCHAR(64) NOT NULL, "
                + "dept_id INTEGER NOT NULL, leader_id BIGINT, "
                + "status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP)",
        "CREATE TABLE user_department ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "dept_id INTEGER NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'ENABLED', "
                + "created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP, "
                + "UNIQUE (user_id, dept_id))",
        "CREATE TABLE user_team ("
                + "id INTEGER PRIMARY KEY AUTOINCREMENT, user_id BIGINT NOT NULL, "
                + "team_id INTEGER NOT NULL, disabled BOOLEAN NOT NULL DEFAULT 0, "
                + "UNIQUE (user_id, team_id))"
})
class OrganizationInvariantConcurrencySqliteTest {

    private static final long ADMIN_ID = 100L;
    private static final long TEAM_LEAD_ID = 77L;
    private static final int DEPARTMENT_ID = 1;

    private static final Path DATABASE_FILE = temporaryDatabase();

    @DynamicPropertySource
    static void sqliteDatabase(DynamicPropertyRegistry registry) {
        registry.add("spring.datasource.url", () -> "jdbc:sqlite:"
                + DATABASE_FILE.toString().replace('\\', '/') + "?busy_timeout=10000");
        registry.add("spring.datasource.driver-class-name", () -> "org.sqlite.JDBC");
    }

    @Autowired
    private DepartmentRepository departmentRepository;

    @Autowired
    private TeamRepository teamRepository;

    @Autowired
    private UserDepartmentRepository userDepartmentRepository;

    @Autowired
    private UserTeamRepository userTeamRepository;

    @Autowired
    private PlatformTransactionManager transactionManager;

    @Autowired
    private EntityManager entityManager;

    private static Path temporaryDatabase() {
        try {
            Path path = Files.createTempFile("pandora-invariant-", ".db");
            path.toFile().deleteOnExit();
            return path;
        } catch (IOException ex) {
            throw new IllegalStateException("无法创建隔离 SQLite 测试库", ex);
        }
    }

    private TransactionTemplate transaction() {
        return new TransactionTemplate(transactionManager);
    }

    private void seed() {
        transaction().executeWithoutResult(status -> {
            departmentRepository.save(new Department("研发部", ADMIN_ID));
            userDepartmentRepository.save(new UserDepartment(TEAM_LEAD_ID, DEPARTMENT_ID));
            userDepartmentRepository.save(new UserDepartment(88L, DEPARTMENT_ID));
        });
    }

    private Harness harness() {
        return harness(ADMIN_ID);
    }

    private Harness harness(long actorId) {
        FakeUserFacts users = new FakeUserFacts(actorId);
        PermissionService permissions = new PermissionService(
                new AdminMatrix(), authorization -> ADMIN_ID, new UserFactsPort() {
                    @Override
                    public Optional<UserFact> find(long id) {
                        return users.findUserFact(id);
                    }

                    @Override
                    public Set<Long> idsWithRoles(Set<Role> roles) {
                        return Set.of();
                    }
                });
        UserLifecycleLockPort userLocks = id -> {
        };
        RelationLifecycleService relationLifecycle =
                org.mockito.Mockito.mock(RelationLifecycleService.class);
        DepartmentService departments = new DepartmentService(
                departmentRepository, teamRepository, users, permissions, users::actor,
                userLocks, entityManager, relationLifecycle,
                org.mockito.Mockito.mock(com.pandora.server.services.TaskTopOrderCleaner.class));
        FakeTeamMemberFacts facts = new FakeTeamMemberFacts(teamRepository, userTeamRepository);
        UserDepartmentService userDepartments = new UserDepartmentService(
                userDepartmentRepository, departments, facts, users, permissions, users::actor,
                userLocks);
        TeamService teams = new TeamService(
                teamRepository, departments, userDepartments, users, permissions, users::actor,
                userLocks, relationLifecycle);
        return new Harness(teams, userDepartments, facts, users);
    }

    private boolean teamExists() {
        return !transaction().execute(status ->
                teamRepository.findByDeptIdAndStatus(DEPARTMENT_ID, RecordStatus.ENABLED).isEmpty());
    }

    private boolean relationEnabled() {
        return transaction().execute(status -> userDepartmentRepository
                .findByUserIdAndDeptId(TEAM_LEAD_ID, DEPARTMENT_ID)
                .map(relation -> relation.getStatus() == RecordStatus.ENABLED)
                .orElse(false));
    }

    @Test
    @DisplayName("并发交错：移除先持锁→创建等待并看到已移除关系，最终无团队")
    void removeHoldingLockForcesCreateToSeeRemovedRelation() throws Exception {
        seed();
        Harness harness = harness();
        CountDownLatch removeLocked = new CountDownLatch(1);
        CountDownLatch releaseRemove = new CountDownLatch(1);
        harness.facts.blockAfterDepartmentLock(removeLocked, releaseRemove);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<?> remove = pool.submit(() -> transaction().executeWithoutResult(status ->
                    harness.userDepartments.remove(TEAM_LEAD_ID, DEPARTMENT_ID)));
            assertTrue(removeLocked.await(10, TimeUnit.SECONDS));

            Future<TeamDetail> create = pool.submit(() -> transaction().execute(status ->
                    harness.teams.createTeam(new CreateTeamRequest("平台组", DEPARTMENT_ID, TEAM_LEAD_ID))));
            Thread.sleep(300);
            assertFalse(create.isDone(), "创建必须等待同一部门锁，不能越过移除持锁段");

            releaseRemove.countDown();
            remove.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> create.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("VALIDATION_FAILED", ((BusinessException) failure.getCause()).code());
            assertEquals("leaderId", ((BusinessException) failure.getCause()).fields().keySet().iterator().next());
        } finally {
            releaseRemove.countDown();
            pool.shutdownNow();
        }

        assertFalse(teamExists());
        assertFalse(relationEnabled());
    }

    @Test
    @DisplayName("并发交错：创建先持锁→移除等待并看到团队负责人，最终保留关系且拒绝移除")
    void createHoldingLockForcesRemoveToSeeLeader() throws Exception {
        seed();
        Harness harness = harness();
        CountDownLatch createLocked = new CountDownLatch(1);
        CountDownLatch releaseCreate = new CountDownLatch(1);
        harness.users.blockAfterDepartmentLock(TEAM_LEAD_ID, createLocked, releaseCreate);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<TeamDetail> create = pool.submit(() -> transaction().execute(status ->
                    harness.teams.createTeam(new CreateTeamRequest("平台组", DEPARTMENT_ID, TEAM_LEAD_ID))));
            assertTrue(createLocked.await(10, TimeUnit.SECONDS));

            Future<?> remove = pool.submit(() -> transaction().executeWithoutResult(status ->
                    harness.userDepartments.remove(TEAM_LEAD_ID, DEPARTMENT_ID)));
            Thread.sleep(300);
            assertFalse(remove.isDone(), "移除必须等待同一部门锁，不能越过创建持锁段");

            releaseCreate.countDown();
            create.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> remove.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("VALIDATION_FAILED", ((BusinessException) failure.getCause()).code());
        } finally {
            releaseCreate.countDown();
            pool.shutdownNow();
        }

        assertTrue(teamExists());
        assertTrue(relationEnabled());
    }

    @Test
    @DisplayName("真实 JPA：等待部门锁期间负责人变更，锁后不得用旧对象授权或覆盖")
    void updateUsesPostLockFreshTeam() throws Exception {
        seed();
        Integer teamId = transaction().execute(status ->
                teamRepository.save(new Team("平台组", DEPARTMENT_ID, TEAM_LEAD_ID)).getTeamId());
        Harness admin = harness(ADMIN_ID);
        Harness oldLeader = harness(TEAM_LEAD_ID);
        CountDownLatch adminLocked = new CountDownLatch(1);
        CountDownLatch releaseAdmin = new CountDownLatch(1);
        admin.users.blockAfterDepartmentLock(88L, adminLocked, releaseAdmin);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<TeamDetail> adminUpdate = pool.submit(() -> transaction().execute(status ->
                    admin.teams.updateTeam(teamId, new UpdateTeamRequest("B改名", 88L, null))));
            assertTrue(adminLocked.await(10, TimeUnit.SECONDS));

            Future<TeamDetail> staleLeaderUpdate = pool.submit(() -> transaction().execute(status ->
                    oldLeader.teams.updateTeam(teamId,
                            new UpdateTeamRequest("A改名", TEAM_LEAD_ID, null))));
            Thread.sleep(300);
            assertFalse(staleLeaderUpdate.isDone(), "旧负责人必须等待同一部门锁，不能提前用旧对象放行");

            releaseAdmin.countDown();
            adminUpdate.get(20, TimeUnit.SECONDS);
            ExecutionException failure = assertThrows(ExecutionException.class,
                    () -> staleLeaderUpdate.get(20, TimeUnit.SECONDS));
            assertTrue(failure.getCause() instanceof BusinessException);
            assertEquals("FORBIDDEN", ((BusinessException) failure.getCause()).code());
        } finally {
            releaseAdmin.countDown();
            pool.shutdownNow();
        }

        Team finalTeam = transaction().execute(status ->
                teamRepository.findByTeamIdAndStatus(teamId, RecordStatus.ENABLED).orElseThrow());
        assertEquals("B改名", finalTeam.getTeamName());
        assertEquals(88L, finalTeam.getLeaderId());
    }

    private record Harness(TeamService teams,
                           UserDepartmentService userDepartments,
                           FakeTeamMemberFacts facts,
                           FakeUserFacts users) {
    }

    /** 与权威矩阵同形的测试配置：管理员 mng，团队长 crt。 */
    private static final class AdminMatrix implements RolePermissionRepository {
        private static final Map<String, RolePermission> CONFIG = Map.of(
                "ADMIN:team", OrganizationFixtures.config(Role.ADMIN, "mng:edit:team"),
                "ADMIN:dept", OrganizationFixtures.config(Role.ADMIN, "mng:edit:dept"),
                "TEAM_LEAD:team", OrganizationFixtures.config(Role.TEAM_LEAD, "crt:edit:team"));

        @Override
        public Optional<RolePermission> findActive(Role role, String operation, String resource) {
            if (!"edit".equals(operation)) {
                return Optional.empty();
            }
            return Optional.ofNullable(CONFIG.get(role.name() + ":" + resource));
        }

        @Override
        public int insertIfAbsent(String role, String entity, String operation, String resource) {
            throw new UnsupportedOperationException("测试替身不写矩阵");
        }
    }

    /** 用户事实替身；可在锁住部门后暂停，制造确定性的等待交错。 */
    private static final class FakeUserFacts implements UserFacts {
        private final Map<Long, UserFact> users = Map.of(
                ADMIN_ID, new UserFact(ADMIN_ID, Role.ADMIN),
                TEAM_LEAD_ID, new UserFact(TEAM_LEAD_ID, Role.TEAM_LEAD),
                88L, new UserFact(88L, Role.TEAM_LEAD));
        private final long actingId;
        private final AtomicBoolean blocked = new AtomicBoolean();
        private CountDownLatch locked;
        private CountDownLatch release;
        private long blockedUserId;

        FakeUserFacts(long actingId) {
            this.actingId = actingId;
        }

        void blockAfterDepartmentLock(long userId, CountDownLatch locked, CountDownLatch release) {
            this.blockedUserId = userId;
            this.locked = locked;
            this.release = release;
        }

        UserFact actor() {
            return users.get(actingId);
        }

        @Override
        public boolean exists(Long userId) {
            return userId != null && users.containsKey(userId);
        }

        @Override
        public Optional<UserFact> findUserFact(Long userId) {
            if (locked != null && userId != null && userId == blockedUserId && blocked.compareAndSet(false, true)) {
                locked.countDown();
                try {
                    release.await(10, TimeUnit.SECONDS);
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                }
            }
            return Optional.ofNullable(users.get(userId));
        }

        @Override
        public Optional<String> realNameOf(Long userId) {
            return Optional.of("用户" + userId);
        }

        @Override
        public Map<Long, String> realNamesOf(Collection<Long> userIds) {
            return Map.of();
        }
    }

    /** 团队成员事实替身：真实读写两张关系表，并按需暂停在部门锁之后。 */
    private static final class FakeTeamMemberFacts implements TeamMemberFacts {
        private final TeamRepository teams;
        private final UserTeamRepository memberships;
        private CountDownLatch locked;
        private CountDownLatch release;

        FakeTeamMemberFacts(TeamRepository teams, UserTeamRepository memberships) {
            this.teams = teams;
            this.memberships = memberships;
        }

        void blockAfterDepartmentLock(CountDownLatch locked, CountDownLatch release) {
            this.locked = locked;
            this.release = release;
        }

        private void pauseIfNeeded() {
            if (locked != null) {
                locked.countDown();
                try {
                    release.await(10, TimeUnit.SECONDS);
                } catch (InterruptedException ex) {
                    Thread.currentThread().interrupt();
                }
            }
        }

        @Override
        public boolean userInvolvedInDepartmentTeams(Long userId, Integer deptId) {
            if (teams.existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED)) {
                return true;
            }
            List<Integer> teamIds = teams.findByDeptIdAndStatus(deptId, RecordStatus.ENABLED)
                    .stream().map(team -> team.getTeamId()).toList();
            return !teamIds.isEmpty()
                    && memberships.existsByUserIdAndTeamIdInAndDisabledFalse(userId, teamIds);
        }

        @Override
        public boolean userLeadsTeamOfDepartment(Long userId, Integer deptId) {
            return teams.existsByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED);
        }

        @Override
        public boolean lockInvolvementInDepartmentTeams(Long userId, Integer deptId) {
            pauseIfNeeded();
            if (teams.lockByLeaderIdAndDeptIdAndStatus(userId, deptId, RecordStatus.ENABLED) > 0) {
                return true;
            }
            return memberships.lockActiveByUserIdAndDepartmentId(userId, deptId) > 0;
        }
    }
}
