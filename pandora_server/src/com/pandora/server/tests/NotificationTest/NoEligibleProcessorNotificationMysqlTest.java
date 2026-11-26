package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.ModuleTestConfiguration;
import com.pandora.server.tests.TaskFixture;

import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.TaskService;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

/**
 * A real task creation transaction with no eligible reviewer. The test identity
 * facts deliberately expose no role candidates, so notification recipient
 * enumeration is empty without weakening the production permission rules.
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(NoEligibleProcessorNotificationMysqlTest.NoEligibleProcessorConfig.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class NoEligibleProcessorNotificationMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class NoEligibleProcessorConfig {
        @Bean
        @Primary
        NoEligibleProcessorUsers users(JdbcTemplate jdbc,
                com.pandora.server.services.OrganizationHierarchy hierarchy) {
            var users = new NoEligibleProcessorUsers();
            users.useDatabaseFacts(jdbc, hierarchy);
            return users;
        }

        @Bean
        @Primary
        AuditActorFactsPort auditActorFacts(NoEligibleProcessorUsers users, JdbcTemplate jdbc) {
            return id -> {
                List<AuditActorFactsPort.Snapshot> rows = jdbc.query(
                        "select real_name, position_name from app_user where user_id=?",
                        (rs, row) -> new AuditActorFactsPort.Snapshot(
                                id, rs.getString("real_name"), rs.getString("position_name")),
                        id);
                if (!rows.isEmpty()) return Optional.of(rows.get(0));
                return users.find(id).map(fact -> new AuditActorFactsPort.Snapshot(
                        id, "测试用户" + id, fact.role().name()));
            };
        }
    }

    /** Shared test identities, except that request-candidate enumeration is empty. */
    static class NoEligibleProcessorUsers extends ModuleTestConfiguration.TestUsers {
        @Override
        public Set<Long> idsWithRoles(Set<Role> roles) {
            return Set.of();
        }
    }

    @Autowired TaskService tasks;
    @Autowired NoEligibleProcessorUsers users;
    @Autowired JdbcTemplate jdbc;

    @Test
    void creationWithoutEligibleProcessorWaitsWithoutRecipientsOrAutoApproval() {
        var owner = users.create(Role.EMPLOYEE);

        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest(
                "no-reviewer-" + UUID.randomUUID(), TaskFixture.at(1), TaskFixture.at(5)))).task().id();

        assertEquals(TaskStatus.PENDING_REVIEW,
                tasks.detail(owner.id(), task).status());
        Long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?",
                Long.class, task);
        assertNotNull(request, "空收件人也要保留可追溯的 OPEN 请求事件");
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=?",
                Integer.class, request));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from notification where target_id=? and event_type='TASK_REVIEW_APPROVED'",
                Integer.class, task));
        assertEquals("OPEN", jdbc.queryForObject(
                "select resolution_state from notification where id=?",
                String.class, request));
    }
}
