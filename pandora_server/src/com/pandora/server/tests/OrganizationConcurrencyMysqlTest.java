package com.pandora.server.tests;

import com.pandora.server.repositories.UserDepartmentRepository;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.requests.CreateUserDepartmentRequest;
import com.pandora.server.requests.UpdateTeamRequest;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.EnumSource;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.Optional;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicReference;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.*;

/** Real transactions and membership facts: a waiting remover must see the committed dependency. */
@SpringBootTest
@ActiveProfiles("test")
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class OrganizationConcurrencyMysqlTest {
    @org.springframework.test.context.DynamicPropertySource
    static void testDatabase(org.springframework.test.context.DynamicPropertyRegistry registry) {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test");
        if (!name.contains("test") && !name.startsWith("pandora_ci")) {
            throw new IllegalStateException("需要专用测试库: " + name);
        }
        registry.add("spring.datasource.url", () -> "jdbc:mysql://"
                + System.getenv().getOrDefault("DB_HOST", "127.0.0.1") + ":"
                + System.getenv().getOrDefault("DB_PORT", "3306") + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=Asia/Shanghai&sslMode=DISABLED&allowPublicKeyRetrieval=true");
    }
    private static final long TARGET = 920001L;
    private static final long OTHER = 920002L;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager manager;
    @Autowired UserDepartmentRepository relations;
    @Autowired UserDepartmentService departments;
    @Autowired TeamService teams;
    @Autowired UserTeamService members;
    @MockitoBean CurrentOperatorProvider operator;
    @MockitoBean UserFacts users;
    @MockitoBean TaskActorFacts actors;
    @MockitoSpyBean PermissionService permissions;

    @BeforeEach void facts() {
        when(operator.currentOperator()).thenReturn(new UserFact(1L, Role.ADMIN));
        when(users.exists(any())).thenReturn(true);
        when(users.findUserFact(any())).thenReturn(Optional.of(new UserFact(OTHER, Role.EMPLOYEE)));
        when(users.realNameOf(any())).thenReturn(Optional.of("Test"));
        when(actors.roleOf(anyLong())).thenReturn(Role.ADMIN);
    }

    enum Dependency { CREATE_TEAM, ASSIGN_LEADER, ADD_MEMBER }

    @ParameterizedTest
    @EnumSource(Dependency.class)
    void removalSeesDependencyCommittedAfterItsInitialReads(Dependency dependency) throws Exception {
        int dept = createDepartment();
        relationsIn(dept);
        int team = dependency == Dependency.CREATE_TEAM ? 0 :
                teams.createTeam(new CreateTeamRequest("Concurrent team", dept, OTHER)).teamId();
        CountDownLatch locked = new CountDownLatch(1);
        CountDownLatch removalRead = new CountDownLatch(1);
        AtomicReference<Thread> removerThread = new AtomicReference<>();
        doAnswer(call -> {
            Object result = call.callRealMethod();
            if (Thread.currentThread() == removerThread.get()) removalRead.countDown();
            return result;
        }).when(permissions).require(any(), any(), any(), any());
        ExecutorService pool = Executors.newFixedThreadPool(2);
        try {
            Future<?> writer = pool.submit(() -> new TransactionTemplate(manager).executeWithoutResult(status -> {
                assertTrue(relations.findByUserIdAndDeptIdForUpdate(TARGET, dept).isPresent());
                locked.countDown();
                await(removalRead);
                switch (dependency) {
                    case CREATE_TEAM -> teams.createTeam(new CreateTeamRequest("Concurrent new team", dept, TARGET));
                    case ASSIGN_LEADER -> teams.updateTeam(team, new UpdateTeamRequest("Reassigned", TARGET, null));
                    case ADD_MEMBER -> members.addMember(1L, team, TARGET);
                }
            }));
            assertTrue(locked.await(15, TimeUnit.SECONDS));
            Future<?> remover = pool.submit(() -> {
                removerThread.set(Thread.currentThread());
                BusinessException error = assertThrows(BusinessException.class, () -> departments.remove(TARGET, dept));
                assertEquals("VALIDATION_FAILED", error.code());
            });
            writer.get(20, TimeUnit.SECONDS);
            remover.get(20, TimeUnit.SECONDS);
            assertEquals("ENABLED", jdbc.queryForObject(
                    "select status from user_department where user_id=? and dept_id=?", String.class, TARGET, dept));
        } finally {
            pool.shutdownNow();
            clean(dept);
        }
    }

    @Test void concurrentFirstDepartmentAddsKeepOneEnabledRow() throws Exception {
        int dept = createDepartment();
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            Callable<Void> add = () -> { await(start); departments.add(new CreateUserDepartmentRequest(TARGET, dept)); return null; };
            Future<Void> first = pool.submit(add), second = pool.submit(add);
            start.countDown();
            first.get(20, TimeUnit.SECONDS); second.get(20, TimeUnit.SECONDS);
            assertEquals(1, jdbc.queryForObject("select count(*) from user_department where user_id=? and dept_id=? and status='ENABLED'", Integer.class, TARGET, dept));
        } finally { pool.shutdownNow(); clean(dept); }
    }

    private int createDepartment() {
        String name = "Concurrency-" + java.util.UUID.randomUUID();
        jdbc.update("insert into department (dept_name,status) values (?,'ENABLED')", name);
        return jdbc.queryForObject("select dept_id from department where dept_name=?", Integer.class, name);
    }
    private void relationsIn(int dept) {
        new TransactionTemplate(manager).executeWithoutResult(status -> {
            relations.upsert(TARGET, dept); relations.upsert(OTHER, dept);
        });
    }
    private void clean(int dept) {
        jdbc.update("delete from user_team where team_id in (select team_id from team where dept_id=?)", dept);
        jdbc.update("delete from team where dept_id=?", dept);
        jdbc.update("delete from user_department where dept_id=?", dept);
        jdbc.update("delete from department where dept_id=?", dept);
    }
    private static void await(CountDownLatch latch) {
        try { assertTrue(latch.await(15, TimeUnit.SECONDS)); }
        catch (InterruptedException interrupted) { Thread.currentThread().interrupt(); throw new AssertionError(interrupted); }
    }
}
