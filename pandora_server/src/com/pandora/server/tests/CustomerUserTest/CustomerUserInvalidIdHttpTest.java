package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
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
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 客户授权路径的负/零 userId：稳定字段 400，且失败审计在原事务回滚后独立落库。
 *
 * <p>不加测试事务：失败审计只在业务事务 afterCompletion 后写，外层测试事务会拖延
 * 到用例结束，无法断言“400 已返回时审计已存在”。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserInvalidIdHttpTest {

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
    @DisplayName("负/零 userId 的授权写入与撤销返回字段错误并记录失败审计")
    void invalidUserIdsReturnFieldErrorsAndFailureAudit() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "非法用户客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        String token = users.authorization(founder);

        for (String userId : new String[]{"0", "-1"}) {
            mvc.perform(put("/api/customers/" + customerId + "/users/" + userId)
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.userId").exists());
            assertAudit("CUSTOMER_USER_SET", founder.id());
        }

        for (String userId : new String[]{"0", "-2"}) {
            mvc.perform(delete("/api/customers/" + customerId + "/users/" + userId)
                            .header("Authorization", token))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.fields.userId").exists());
            assertAudit("CUSTOMER_USER_REMOVE", founder.id());
        }

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=?", Long.class, customerId));
    }

    private void assertAudit(String action, long actorId) {
        Map<String, Object> row = jdbc.queryForMap(
                "select success,error_code,target_type,target_id,related_type,related_id "
                        + "from business_audit_log where action_code=? and actor_user_id=?"
                        + " order by id desc limit 1", action, actorId);
        assertEquals(false, row.get("success"));
        assertEquals("VALIDATION_FAILED", row.get("error_code"));
        assertEquals("CUSTOMER_USER", row.get("target_type"));
        assertNull(row.get("target_id"));
        assertNull(row.get("related_type"));
        assertNull(row.get("related_id"));
    }

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }
}
