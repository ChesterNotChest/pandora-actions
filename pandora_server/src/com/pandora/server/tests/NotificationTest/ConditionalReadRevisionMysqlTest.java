package com.pandora.server.tests.NotificationTest;

import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.UserService;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import com.pandora.server.services.shared.ConditionalReadRevisions.Scope;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = "spring.config.import=")
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class ConditionalReadRevisionMysqlTest {

    @Autowired JdbcTemplate jdbc;
    @Autowired UserService userService;
    @Autowired ConditionalReadRevisions revisions;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @MockitoBean EmployeeContractAttachments attachments;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    @Test void coalescesScopesAndRollsBackAcrossInstances() {
        var env = System.getenv();
        var source = new DriverManagerDataSource(
                "jdbc:mysql://" + env.getOrDefault("DB_HOST", "localhost") + ":"
                        + env.getOrDefault("DB_PORT", "3306") + "/"
                        + env.getOrDefault("DB_NAME", "pandora_test")
                        + "?sslMode=DISABLED&allowPublicKeyRetrieval=true",
                env.getOrDefault("DB_USER", "root"), env.getOrDefault("DB_PASSWORD", ""));
        var writer = new ConditionalReadRevisions(new JdbcTemplate(source));
        var reader = new ConditionalReadRevisions(new JdbcTemplate(source));
        var transaction = new TransactionTemplate(new DataSourceTransactionManager(source));
        var before = reader.snapshot();
        transaction.executeWithoutResult(status -> {
            writer.mark(Scope.TASKS, Scope.AUTHORIZATION);
            writer.mark(Scope.TASKS);
        });
        var committed = reader.snapshot();
        assertEquals(before.get("tasks") + 1, committed.get("tasks"));
        assertEquals(before.get("authorization") + 1, committed.get("authorization"));
        assertEquals(before.get("notifications"), committed.get("notifications"));
        transaction.executeWithoutResult(status -> {
            writer.mark(Scope.TASKS, Scope.NOTIFICATIONS);
            status.setRollbackOnly();
        });
        assertEquals(committed, reader.snapshot());
        assertThrows(IllegalStateException.class, () -> writer.mark(Scope.TASKS));
    }

    @Test
    void userCreateAdvancesAuthorizationRevisionAtCommit() {
        var admin = users.create(Role.ADMIN);
        String adminUsername = "revision-admin-" + admin.id() + "-" + UUID.randomUUID();
        TestDatabaseFixtures.upsertUser(jdbc, admin.id(), adminUsername, "修订管理员", "管理员");
        String username = "revision-user-" + UUID.randomUUID();
        Map<String, Long> before = revisions.snapshot();
        try {
            UserDtos.InitialPasswordDelivered delivered = userService.create(admin,
                    OnboardingContractTestSupport.createUserRequest(
                            username, "修订用户", com.pandora.server.tests.UserTest.TestIdCards.next(),
                            null, null, null));
            assertTrue(delivered.userId() > 0);
            Map<String, Long> after = revisions.snapshot();
            assertEquals(before.get("authorization") + 1, after.get("authorization"));
            assertEquals(before.get("tasks"), after.get("tasks"));
            assertEquals(before.get("notifications"), after.get("notifications"));
        } finally {
            jdbc.update("delete from business_audit_log where action_code='EMPLOYEE_CONTRACT_CREATE' "
                    + "and target_type='EMPLOYEE_CONTRACT' and target_id in "
                    + "(select contract_id from employee_contract where user_id in "
                    + "(select user_id from app_user where username=?))", username);
            jdbc.update("delete from business_audit_log where target_id in "
                    + "(select user_id from app_user where username=?)", username);
            jdbc.update("delete from business_audit_log where actor_user_id=?", admin.id());
            jdbc.update("delete from employee_contract where user_id in "
                    + "(select user_id from app_user where username=?)", username);
            jdbc.update("delete from app_user where username=?", username);
            jdbc.update("delete from app_user where user_id=?", admin.id());
            users.clearActor();
        }
    }
}
