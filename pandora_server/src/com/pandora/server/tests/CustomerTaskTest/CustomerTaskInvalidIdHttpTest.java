package com.pandora.server.tests.CustomerTaskTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 任务客户写入的非法标识契约：负/零 taskId、customerId 返回字段级 400，
 * 且失败审计在原事务回滚后独立落库。
 *
 * <p>类不加测试事务：失败审计只会在业务事务 afterCompletion 后写，外层测试事务
 * 会拖延到用例结束才回滚，无法断言“原错误已返回时审计已存在”。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerTaskInvalidIdHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired TaskService tasks;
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
    @DisplayName("负/零 taskId 与 customerId 的字段错误及失败审计")
    void invalidIdsReturnFieldErrorsAndFailureAudit() throws Exception {
        PermissionEvaluator.UserFact founder = user(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = user(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = user(Role.DEPARTMENT_HEAD);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "非法标识客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        customerUsers.set(founder, customerId, owner.id(),
                new CustomerDtos.CustomerUserWrite(true, true, true, true, true));
        users.subordinate(reviewer.id(), owner.id());
        TaskCreateRequest request = users.inDepartment(owner.id(),
                TaskFixture.createRequest("非法标识任务", TaskFixture.at(1), TaskFixture.at(5),
                        List.of()));
        TaskSubmissionResponse created = tasks.create(owner.id(), request);
        long taskId = created.task().id();
        String token = users.authorization(owner);

        mvc.perform(put("/api/tasks/0/customers/" + customerId).header("Authorization", token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.taskId").exists());
        assertAudit("CUSTOMER_TASK_BIND", owner.id(), customerId, null, null);

        mvc.perform(put("/api/tasks/-1/customers/" + customerId).header("Authorization", token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.taskId").exists());
        assertAudit("CUSTOMER_TASK_BIND", owner.id(), customerId, null, null);

        mvc.perform(put("/api/tasks/" + taskId + "/customers/0").header("Authorization", token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.customerId").exists());
        assertAudit("CUSTOMER_TASK_BIND", owner.id(), null, "TASK", taskId);

        mvc.perform(delete("/api/tasks/" + taskId + "/customers/-2").header("Authorization", token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.customerId").exists());
        assertAudit("CUSTOMER_TASK_UNBIND", owner.id(), null, "TASK", taskId);

        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_task where task_id=?", Long.class, taskId));
    }

    private void assertAudit(String action, long actorId, Long targetId,
                             String relatedType, Long relatedId) {
        Map<String, Object> row = jdbc.queryForMap(
                "select success,error_code,target_type,target_id,related_type,related_id "
                        + "from business_audit_log where action_code=? and actor_user_id=?"
                        + " order by id desc limit 1", action, actorId);
        assertEquals(false, row.get("success"));
        assertEquals("VALIDATION_FAILED", row.get("error_code"));
        assertEquals("CUSTOMER", row.get("target_type"));
        if (targetId == null) {
            assertNull(row.get("target_id"));
        } else {
            assertEquals(targetId, ((Number) row.get("target_id")).longValue());
        }
        if (relatedType == null) {
            assertNull(row.get("related_type"));
            assertNull(row.get("related_id"));
        } else {
            assertEquals(relatedType, row.get("related_type"));
            assertEquals(relatedId, ((Number) row.get("related_id")).longValue());
        }
    }

    private PermissionEvaluator.UserFact user(Role role) {
        PermissionEvaluator.UserFact user = users.create(role);
        userIds.add(user.id());
        return user;
    }

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }
}
