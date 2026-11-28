package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.services.AdminAuditLogModule.AuditActorFactsPort;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.ErrorCode;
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
import static org.junit.jupiter.api.Assertions.assertThrows;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;

/**
 * 没有有效上级及创始人兜底时，创建请求明确失败，不能写入待审核任务或通知。
 * 测试身份事实刻意不提供任何角色候选，覆盖审核人解析失败的真实事务路径。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(NoEligibleProcessorNotificationMysqlTest.NoEligibleProcessorConfig.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class NoEligibleProcessorNotificationMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class NoEligibleProcessorConfig {
        @Bean
        @Primary
        NoEligibleProcessorUsers users(JdbcTemplate jdbc,
                com.pandora.server.services.RolePermissionModule.OrganizationHierarchy hierarchy) {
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

    /** 不提供角色候选，因此创始人兜底也不可用。 */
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
    void creationWithoutReviewerRejectsWithoutTaskOrNotificationWrites() {
        // 真实组织查询不能由身份替身的空候选覆盖；隔离既有创始人并在结束时恢复。
        List<Long> existingFounders = jdbc.queryForList(
                "select user_id from app_user where position_name='创始人'", Long.class);
        try {
            for (long id : existingFounders) {
                jdbc.update("update app_user set position_name='员工' where user_id=?", id);
            }
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from app_user where position_name='创始人'", Integer.class));
            var owner = users.create(Role.EMPLOYEE);
            String name = "no-reviewer-" + UUID.randomUUID();
            var request = users.inDepartment(owner.id(), TaskFixture.createRequest(
                    name, TaskFixture.at(1), TaskFixture.at(5)));
            Long notificationsBefore = jdbc.queryForObject(
                    "select count(*) from notification", Long.class);
            Long recipientsBefore = jdbc.queryForObject(
                    "select count(*) from notification_user", Long.class);

            ApiException failure = assertThrows(ApiException.class,
                    () -> tasks.create(owner.id(), request));

            assertEquals(ErrorCode.STATE_CONFLICT, failure.getCode());
            assertEquals(0, jdbc.queryForObject(
                    "select count(*) from task where name=?", Integer.class, name));
            assertEquals(notificationsBefore, jdbc.queryForObject(
                    "select count(*) from notification", Long.class));
            assertEquals(recipientsBefore, jdbc.queryForObject(
                    "select count(*) from notification_user", Long.class));
        } finally {
            for (long id : existingFounders) {
                jdbc.update("update app_user set position_name='创始人' where user_id=?", id);
            }
        }
    }
}
