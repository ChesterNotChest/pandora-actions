package com.pandora.server.tests.CustomerTaskTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskSubmissionResponse;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerTaskService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskService;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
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
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 任务客户 HTTP 形状：字面候选路径、认证、状态、空体写入与字段裁剪。
 *
 * <p>业务、关系与权限走真实 MySQL 服务；测试事务在用例结束回滚。类型化 OpenAPI
 * 与生成客户端留到阶段 5.1。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerTaskHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerTaskService customerTasks;
    @Autowired TaskService tasks;
    @Autowired JdbcTemplate jdbc;

    @Test
    @DisplayName("字面候选路径不被客户id解析，并返回过滤后的候选")
    void candidateLiteralPathIsNotCustomerId() throws Exception {
        Fixture fixture = fixture();

        mvc.perform(get("/api/customers/task-candidates")
                        .header("Authorization", fixture.ownerToken())
                        .param("taskId", String.valueOf(fixture.taskId()))
                        .param("keyword", "HTTP 客户"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items[0].id").value(fixture.customerId()));
    }

    @Test
    @DisplayName("四个端点都要求认证，PUT/DELETE 不要求请求体")
    void endpointsRequireAuthenticationAndBodylessWritesWork() throws Exception {
        Fixture fixture = fixture();
        String taskPath = "/api/tasks/" + fixture.taskId() + "/customers";

        mvc.perform(get("/api/customers/task-candidates")
                        .param("taskId", String.valueOf(fixture.taskId())))
                .andExpect(status().isUnauthorized());
        mvc.perform(get(taskPath)).andExpect(status().isUnauthorized());
        mvc.perform(put(taskPath + "/" + fixture.customerId()))
                .andExpect(status().isUnauthorized());
        mvc.perform(delete(taskPath + "/" + fixture.customerId()))
                .andExpect(status().isUnauthorized());

        mvc.perform(put(taskPath + "/" + fixture.customerId())
                        .header("Authorization", fixture.ownerToken()))
                .andExpect(status().isOk());
        mvc.perform(get(taskPath).header("Authorization", fixture.ownerToken()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1));
        mvc.perform(delete(taskPath + "/" + fixture.customerId())
                        .header("Authorization", fixture.ownerToken()))
                .andExpect(status().isOk());
        mvc.perform(get(taskPath).header("Authorization", fixture.ownerToken()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));
    }

    @Test
    @DisplayName("审核人可见任务但客户集合为空，写入被拒")
    void reviewerSeesEmptyCustomerListAndCannotWrite() throws Exception {
        Fixture fixture = fixture();
        customerTasks.bind(fixture.owner().id(), fixture.taskId(), fixture.customerId());
        String taskPath = "/api/tasks/" + fixture.taskId() + "/customers";

        mvc.perform(get(taskPath).header("Authorization", fixture.reviewerToken()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0))
                .andExpect(jsonPath("$.data.items.length()").value(0));
        mvc.perform(put(taskPath + "/" + fixture.customerId())
                        .header("Authorization", fixture.reviewerToken()))
                .andExpect(status().isForbidden());
        mvc.perform(delete(taskPath + "/" + fixture.customerId())
                        .header("Authorization", fixture.reviewerToken()))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("任务客户集合按本人bool裁剪，隐藏组键不存在")
    void customerProjectionHidesUnauthorizedGroups() throws Exception {
        Fixture fixture = fixture();
        customerUsers.update(fixture.founder(), fixture.customerId(), fixture.owner().id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, false));
        customerTasks.bind(fixture.owner().id(), fixture.taskId(), fixture.customerId());

        mvc.perform(get("/api/tasks/" + fixture.taskId() + "/customers")
                        .header("Authorization", fixture.ownerToken()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items[0].id").value(fixture.customerId()))
                .andExpect(jsonPath("$.data.items[0].contact.contactName").value("Alice"))
                .andExpect(jsonPath("$.data.items[0].address").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].notes").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].membershipBenefits").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].membershipExpiresOn").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].activityParticipationCount").doesNotExist());
    }

    @Test
    @DisplayName("创建前候选创始人只含本人授权")
    void creationCandidateEndpointsUseFounderOwnGrants() throws Exception {
        Fixture fixture = fixture();
        customerUsers.create(fixture.founder(), fixture.customerId(), new CustomerDtos.CustomerUserCreateRequest(fixture.founder().id(), true, true, true, true, null));
        long outside = ((Number) customers.create(fixture.founder(),
                new CustomerDtos.CreateRequest("HTTP 目录客户", "ENTERPRISE", null, null, null,
                        null)).get("id")).longValue();

        mvc.perform(get("/api/customers/task-create-candidates")
                        .header("Authorization", users.authorization(fixture.founder())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items.length()").value(1))
                .andExpect(jsonPath("$.data.items[0].id").value(fixture.customerId()));
        assertNotNull(outside);
    }

    @Test
    @DisplayName("创建前候选无创建资格返回403")
    void creationCandidateEndpointRejectsWithoutCreatePermission() throws Exception {
        PermissionEvaluator.UserFact withoutDepartment = users.create(Role.EMPLOYEE);
        jdbc.update("update app_user set department_id=null, team_id=null where user_id=?",
                withoutDepartment.id());

        mvc.perform(get("/api/customers/task-create-candidates")
                        .header("Authorization", users.authorization(withoutDepartment)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.data").doesNotExist())
                .andExpect(jsonPath("$.error.fields").isEmpty());
    }

    @Test
    @DisplayName("不存在任务404，128关键词可查，129关键词定位keyword")
    void taskLookupAndKeywordBoundary() throws Exception {
        Fixture fixture = fixture();
        String missing = String.valueOf(Long.MAX_VALUE - 31);

        mvc.perform(get("/api/customers/task-candidates")
                        .header("Authorization", fixture.ownerToken())
                        .param("taskId", missing))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/tasks/" + missing + "/customers")
                        .header("Authorization", fixture.ownerToken()))
                .andExpect(status().isNotFound());

        mvc.perform(get("/api/customers/task-candidates")
                        .header("Authorization", fixture.ownerToken())
                        .param("taskId", String.valueOf(fixture.taskId()))
                        .param("keyword", "客".repeat(128)))
                .andExpect(status().isOk());
        mvc.perform(get("/api/customers/task-candidates")
                        .header("Authorization", fixture.ownerToken())
                        .param("taskId", String.valueOf(fixture.taskId()))
                        .param("keyword", "客".repeat(129)))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.keyword").exists());
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact owner = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact reviewer = users.create(Role.DEPARTMENT_HEAD);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "HTTP 客户", "ENTERPRISE", "Alice", "13800000000", "Road", "Note"))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(owner.id(), true, true, true, true, null));
        users.subordinate(reviewer.id(), owner.id());
        TaskCreateRequest request = users.inDepartment(owner.id(),
                TaskFixture.createRequest("HTTP 任务", TaskFixture.at(1), TaskFixture.at(5),
                        List.of()));
        TaskSubmissionResponse created = tasks.create(owner.id(), request);
        assertNotNull(created);
        return new Fixture(founder, owner, reviewer, customerId, created.task().id(),
                users.authorization(owner), users.authorization(reviewer));
    }

    private record Fixture(PermissionEvaluator.UserFact founder,
                           PermissionEvaluator.UserFact owner,
                           PermissionEvaluator.UserFact reviewer,
                           long customerId,
                           long taskId,
                           String ownerToken,
                           String reviewerToken) {
    }
}
