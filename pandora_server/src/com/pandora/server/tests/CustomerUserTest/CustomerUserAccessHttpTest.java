package com.pandora.server.tests.CustomerUserTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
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

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 授权名单的读取边界：创始人按客户读有效名单，员工不能列举。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Import(ModuleTestConfiguration.class)
public class CustomerUserAccessHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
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
    @Timeout(60)
    @DisplayName("创始人按客户读名单且员工不能列举")
    void founderReadsListAndEmployeeCannotEnumerate() throws Exception {
        Fixture fixture = fixture();
        String founderToken = users.authorization(fixture.founder());
        String employeeToken = users.authorization(fixture.employee());

        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items[0].userId")
                        .value(fixture.employee().id()));

        // 员工读名单 403。
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", employeeToken))
                .andExpect(status().isForbidden());
    }

    @Test
    @Timeout(60)
    @DisplayName("名单只含有效关系且普通员工不能列举")
    void listShowsOnlyActiveRelationsAndRejectsNonManagers() throws Exception {
        Fixture fixture = fixture();
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        userIds.add(admin.id());
        String adminToken = users.authorization(admin);
        String employeeToken = users.authorization(fixture.employee());
        String founderToken = users.authorization(fixture.founder());

        // 管理员与员工读名单都 403。
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", adminToken))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", employeeToken))
                .andExpect(status().isForbidden());

        // 人工收回后名单为空，不提供任何历史或撤销名单入口。
        customerUsers.remove(fixture.founder(), fixture.customerId(), fixture.employee().id());
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", adminToken))
                .andExpect(status().isForbidden());
    }

    @Test
    @Timeout(60)
    @DisplayName("统计权限默认关闭与分别维护")
    void 统计权限默认关闭与分别维护() throws Exception {
        Fixture fixture = fixture();
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        userIds.add(admin.id());
        PermissionEvaluator.UserFact newcomer = users.create(Role.EMPLOYEE);
        userIds.add(newcomer.id());
        String founderToken = users.authorization(fixture.founder());
        String employeeToken = users.authorization(fixture.employee());
        String adminToken = users.authorization(admin);

        // 已有关系与新建关系的两项统计权限都默认 false。
        mvc.perform(get("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].canViewActivityParticipationCount")
                        .value(false))
                .andExpect(jsonPath("$.data.items[0].canViewNoWinCount").value(false));
        mvc.perform(post("/api/customers/" + fixture.customerId() + "/users")
                        .header("Authorization", founderToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"userId\":" + newcomer.id() + "}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.canViewActivityParticipationCount").value(false))
                .andExpect(jsonPath("$.data.canViewNoWinCount").value(false));

        String revokeAt = "2027-01-01T00:00:00Z";
        String formattedRevokeAt = com.pandora.server.services.shared.BusinessTime.formatInstant(
                java.time.Instant.parse(revokeAt));
        mvc.perform(put("/api/customers/" + fixture.customerId() + "/users/"
                        + fixture.employee().id())
                        .header("Authorization", founderToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"canViewContact":true,"canViewAddress":true,
                                 "canViewNotes":true,"canViewMembership":true,
                                 "canViewActivityParticipationCount":true,
                                 "canViewNoWinCount":false,"revokeAt":"%s"}
                                """.formatted(revokeAt)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.canViewContact").value(true))
                .andExpect(jsonPath("$.data.canViewAddress").value(true))
                .andExpect(jsonPath("$.data.canViewNotes").value(true))
                .andExpect(jsonPath("$.data.canViewMembership").value(true))
                .andExpect(jsonPath("$.data.canViewActivityParticipationCount").value(true))
                .andExpect(jsonPath("$.data.canViewNoWinCount").value(false))
                .andExpect(jsonPath("$.data.revokeAt").value(formattedRevokeAt));

        mvc.perform(put("/api/customers/" + fixture.customerId() + "/users/"
                        + fixture.employee().id())
                        .header("Authorization", founderToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"canViewContact":true,"canViewAddress":true,
                                 "canViewNotes":true,"canViewMembership":true,
                                 "canViewActivityParticipationCount":false,
                                 "canViewNoWinCount":true}
                                """))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.canViewContact").value(true))
                .andExpect(jsonPath("$.data.canViewAddress").value(true))
                .andExpect(jsonPath("$.data.canViewNotes").value(true))
                .andExpect(jsonPath("$.data.canViewMembership").value(true))
                .andExpect(jsonPath("$.data.canViewActivityParticipationCount").value(false))
                .andExpect(jsonPath("$.data.canViewNoWinCount").value(true))
                .andExpect(jsonPath("$.data.revokeAt").value(formattedRevokeAt));

        String denied = "{\"canViewActivityParticipationCount\":true,\"canViewNoWinCount\":true}";
        for (String token : new String[]{employeeToken, adminToken}) {
            mvc.perform(put("/api/customers/" + fixture.customerId() + "/users/"
                            + fixture.employee().id())
                            .header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(denied))
                    .andExpect(status().isForbidden());
        }
    }

    private Fixture fixture() {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        userIds.add(founder.id());
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        userIds.add(employee.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "名单边界客户", "ENTERPRISE", null, null, null, null)).get("id")).longValue();
        customerIds.add(customerId);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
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
