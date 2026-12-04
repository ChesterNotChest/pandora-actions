package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.HashSet;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 收回时间的 HTTP 契约：输入带显式偏移可解析、超过 3 位小数被拒、
 * 输出固定 UTC Z 毫秒；请求体三态（缺键保持、显式 null 清空、非空设置）。
 *
 * <p>不加测试事务：撤销后的行内断言要看到已提交事实，且失败审计独立落库。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserRevokeAtHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired CustomerService customers;
    @Autowired JdbcTemplate jdbc;

    private final Set<Long> userIds = new HashSet<>();
    private final Set<Long> customerIds = new HashSet<>();

    @AfterEach
    void cleanup() {
        if (!customerIds.isEmpty()) {
            Object[] ids = customerIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from customer_task where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_user where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer_membership where customer_id in (" + in + ")", ids);
            jdbc.update("delete from customer where id in (" + in + ")", ids);
        }
        if (!userIds.isEmpty()) {
            Object[] ids = userIds.toArray();
            String in = placeholders(ids.length);
            jdbc.update("delete from business_audit_log where actor_user_id in (" + in + ")", ids);
        }
        users.cleanupDatabase();
        userIds.clear();
        customerIds.clear();
    }

    @Test
    @Timeout(60)
    @DisplayName("输入带显式偏移可解析且输出 UTC Z 毫秒；超过 3 位小数被拒")
    void offsetInputAndMillisOutput() throws Exception {
        Fixture fixture = fixture("偏移客户");
        String token = users.authorization(fixture.founder());

        // 显式 +08:00 偏移换算为同一瞬时；输出固定 UTC Z + 3 位小数。
        java.time.Instant future = java.time.Instant.now()
                .truncatedTo(java.time.temporal.ChronoUnit.MILLIS).plusSeconds(86400);
        mvc.perform(post("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + fixture.employee().id()
                                + ",\"revokeAt\":\""
                                + future.atOffset(java.time.ZoneOffset.ofHours(8)) + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.revokeAt")
                        .value(com.pandora.server.services.shared.BusinessTime
                                .formatInstant(future)));

        // 超过 3 位小数被明确拒绝，不静默截断。
        PermissionEvaluator.UserFact extra = users.create(Role.EMPLOYEE);
        userIds.add(extra.id());
        mvc.perform(post("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + extra.id()
                                + ",\"revokeAt\":\"2026-05-06T07:08:09.1234Z\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.body").exists());

        // 无偏移的本地时间同样被拒。
        mvc.perform(put("/api/customers/" + fixture.customerId() + "/users/"
                        + fixture.employee().id())
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"revokeAt\":\"2026-05-06T07:08:09\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.body").exists());
    }

    @Test
    @Timeout(60)
    @DisplayName("请求体三态：缺键保持、显式 null 清空、非空设置；撤销行清空仍撤销")
    void requestBodyThreeStates() throws Exception {
        Fixture fixture = fixture("三态客户");
        PermissionEvaluator.UserFact founder = fixture.founder();
        long employeeId = fixture.employee().id();
        long customerId = fixture.customerId();
        String token = users.authorization(founder);

        // 创建省略 revokeAt：长期有效。
        mvc.perform(post("/api/customers/" + customerId + "/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + employeeId + "}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.active").value(true))
                .andExpect(jsonPath("$.data.revokeAt").isEmpty());

        // 创建显式 null：同为长期有效。
        PermissionEvaluator.UserFact second = users.create(Role.EMPLOYEE);
        userIds.add(second.id());
        mvc.perform(post("/api/customers/" + customerId + "/users")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + second.id() + ",\"revokeAt\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.revokeAt").isEmpty());

        // 更新缺键：保持原值。
        java.time.Instant scheduled = java.time.Instant.now()
                .truncatedTo(java.time.temporal.ChronoUnit.MILLIS).plusSeconds(86400);
        mvc.perform(put("/api/customers/" + customerId + "/users/" + employeeId)
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewContact\":true,\"revokeAt\":\""
                                + scheduled + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.revokeAt").exists());
        assertNotNull(dbRevokeAt(customerId, employeeId));

        mvc.perform(put("/api/customers/" + customerId + "/users/" + employeeId)
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewNotes\":true}"))
                .andExpect(status().isOk());
        assertEquals(dbRevokeAt(customerId, employeeId),
                jdbc.queryForObject(
                        "select revoke_at from customer_user where customer_id=? and user_id=?",
                        java.sql.Timestamp.class, customerId, employeeId),
                "缺键必须保持原值");

        // 更新显式 null：清空为长期有效，且不改写撤销状态。
        mvc.perform(put("/api/customers/" + customerId + "/users/" + employeeId)
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewNotes\":false,\"revokeAt\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.active").value(true))
                .andExpect(jsonPath("$.data.revokeAt").isEmpty());
        assertNull(dbRevokeAt(customerId, employeeId));
        assertNull(jdbc.queryForObject(
                "select disabled_at from customer_user where customer_id=? and user_id=?",
                java.sql.Timestamp.class, customerId, employeeId));

        // 已人工撤销行清空收回时间后仍是撤销状态：清空不恢复、不删除。
        mvc.perform(delete("/api/customers/" + customerId + "/users/" + employeeId)
                        .header("Authorization", token))
                .andExpect(status().isOk());
        java.sql.Timestamp disabledAt = jdbc.queryForObject(
                "select disabled_at from customer_user where customer_id=? and user_id=?",
                java.sql.Timestamp.class, customerId, employeeId);
        mvc.perform(put("/api/customers/" + customerId + "/users/" + employeeId)
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewContact\":true,\"revokeAt\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.active").value(false));
        assertEquals(disabledAt, jdbc.queryForObject(
                "select disabled_at from customer_user where customer_id=? and user_id=?",
                java.sql.Timestamp.class, customerId, employeeId));
        assertNull(dbRevokeAt(customerId, employeeId));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Long.class, customerId, employeeId));
    }

    private java.sql.Timestamp dbRevokeAt(long customerId, long userId) {
        return jdbc.queryForObject(
                "select revoke_at from customer_user where customer_id=? and user_id=?",
                java.sql.Timestamp.class, customerId, userId);
    }

    private Fixture fixture(String name) {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        userIds.add(employee.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        return new Fixture(founder, employee, customerId);
    }

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }

    private record Fixture(PermissionEvaluator.UserFact founder,
                           PermissionEvaluator.UserFact employee,
                           long customerId) {
    }
}
