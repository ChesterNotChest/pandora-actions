package com.pandora.server.tests.CustomerMembershipTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.MembershipDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerMembershipService;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
import com.pandora.server.services.MembershipService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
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
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 当前会员关系的 HTTP 形状：稳定第二页、详情内嵌首批、无合同/日期字段、
 * 无权组完全不存在，以及 PUT/DELETE 无请求体的直接增删。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerMembershipHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerMembershipService customerMemberships;
    @Autowired MembershipService memberships;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("当前关系第二页与JSON无合同日期")
    void currentRelationSecondPageAndJsonShape() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "HTTP 当前关系客户");
        List<MembershipDtos.View> definitions = createMemberships(founder, 21);
        for (int i = 0; i < 21; i++) {
            customerMemberships.add(founder, customerId, definitions.get(i).id());
            jdbc.update("update customer_membership set updated_at=? where customer_id=? "
                            + "and membership_id=?",
                    Timestamp.from(Instant.parse("2026-02-01T00:00:00Z").plusSeconds(i)),
                    customerId, definitions.get(i).id());
        }

        JsonNode first = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "0").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(20, first.path("items").size());
        assertEquals(21, first.path("total").asLong());
        assertEquals(0, first.path("page").asInt());
        assertEquals(20, first.path("size").asInt());
        assertFalse(first.path("last").asBoolean());
        assertRelationItem(first.path("items").get(0), "HTTP 会员 20");
        JsonNode second = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, second.path("items").size());
        assertEquals(21, second.path("total").asLong());
        assertTrue(second.path("last").asBoolean());
        assertEquals("HTTP 会员 0", second.path("items").get(0).path("name").asText());
        assertTrue(first.path("items").get(0).path("relationId").asLong()
                > first.path("items").get(1).path("relationId").asLong());
    }

    @Test
    @DisplayName("仅有会员权益bool员工读取第二页白名单")
    void employeeWithMembershipBoolReadsWhitelistedSecondPage() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "HTTP 员工分页客户");
        List<MembershipDtos.View> definitions = createMemberships(founder, 21);
        for (MembershipDtos.View definition : definitions) {
            customerMemberships.add(founder, customerId, definition.id());
        }
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(employee.id(), false, false, false, true, null));

        JsonNode page = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", users.authorization(employee))
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, page.path("items").size());
        assertEquals(21, page.path("total").asLong());
        JsonNode item = page.path("items").get(0);
        assertTrue(item.has("relationId"));
        assertTrue(item.has("membershipId"));
        assertTrue(item.has("name"));
        assertTrue(item.has("benefitsContent"));
        assertTrue(item.has("updatedAt"));
        assertFalse(item.has("contractNo"));
        assertFalse(item.has("signedOn"));
        assertFalse(item.has("startsOn"));
        assertFalse(item.has("endsOn"));
        assertFalse(item.has("disabledAt"));
        assertFalse(item.has("status"));
    }

    @Test
    @DisplayName("有客户关系无会员bool详情200键不存在列表403")
    void detailWithoutMembershipBoolKeepsKeyAbsentAndListForbidden() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "HTTP 无会员bool客户");
        MembershipDtos.View definition = memberships.create(founder,
                new MembershipDtos.Write("HTTP 无bool会员", "权益"));
        customerMemberships.add(founder, customerId, definition.id());
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(employee.id(), true, false, false, false, null));

        JsonNode detail = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(customerId, detail.path("id").asLong());
        assertTrue(detail.has("contact"));
        assertFalse(detail.has("membershipBenefits"));
        assertFalse(detail.has("membershipContracts"));

        JsonNode error = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isForbidden()).andReturn());
        assertFalse(error.path("data").isObject());
        assertFalse(error.has("total"));
    }

    @Test
    @DisplayName("无客户关系详情403")
    void detailWithoutCustomerRelationIsForbidden() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "HTTP 无关系客户");
        mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("详情内嵌首批20条与分页元信息")
    void detailEmbedsFirstTwentyCurrentRelations() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "HTTP 详情客户");
        List<MembershipDtos.View> definitions = createMemberships(founder, 21);
        for (MembershipDtos.View definition : definitions) {
            customerMemberships.add(founder, customerId, definition.id());
        }

        JsonNode detail = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn()).path("data");
        JsonNode group = detail.path("membershipBenefits");
        assertEquals(20, group.path("items").size());
        assertEquals(21, group.path("total").asLong());
        assertEquals(0, group.path("page").asInt());
        assertEquals(20, group.path("size").asInt());
        assertFalse(detail.has("membershipContracts"));
        assertRelationItem(group.path("items").get(0), null);
    }

    @Test
    @DisplayName("PUT/DELETE直接增删且无请求体")
    void putAndDeleteManageCurrentRelationWithoutBody() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "HTTP 增删客户");
        MembershipDtos.View definition = memberships.create(founder,
                new MembershipDtos.Write("HTTP 增删会员", "权益正文"));
        String founderToken = users.authorization(founder);

        JsonNode created = body(mvc.perform(put("/api/customers/" + customerId
                                + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(definition.id(), created.path("membershipId").asLong());
        assertEquals("HTTP 增删会员", created.path("name").asText());
        assertTrue(created.has("relationId"));
        assertTrue(created.has("updatedAt"));

        JsonNode repeated = body(mvc.perform(put("/api/customers/" + customerId
                                + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(created.path("relationId").asLong(), repeated.path("relationId").asLong());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, customerId, definition.id()));

        mvc.perform(delete("/api/customers/" + customerId + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isOk());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=? and membership_id=?",
                Integer.class, customerId, definition.id()));

        // 再次删除不存在的组合仍幂等成功。
        mvc.perform(delete("/api/customers/" + customerId + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isOk());

        long missingCustomer = Long.MAX_VALUE - 41;
        long missingMembership = Long.MAX_VALUE - 42;
        mvc.perform(put("/api/customers/" + missingCustomer + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/customers/" + customerId + "/memberships/" + missingMembership)
                        .header("Authorization", founderToken))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/customers/" + missingCustomer + "/memberships/" + definition.id())
                        .header("Authorization", founderToken))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/customers/" + customerId + "/memberships/" + missingMembership)
                        .header("Authorization", founderToken))
                .andExpect(status().isNotFound());

        String employeeToken = users.authorization(employee);
        mvc.perform(put("/api/customers/" + customerId + "/memberships/" + definition.id())
                        .header("Authorization", employeeToken))
                .andExpect(status().isForbidden());
        mvc.perform(delete("/api/customers/" + customerId + "/memberships/" + definition.id())
                        .header("Authorization", employeeToken))
                .andExpect(status().isForbidden());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_membership where customer_id=?",
                Integer.class, customerId));
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", "Alice", "13800000000", "Road", "Note"))
                .get("id")).longValue();
    }

    private List<MembershipDtos.View> createMemberships(PermissionEvaluator.UserFact founder,
                                                        int count) {
        return java.util.stream.IntStream.range(0, count)
                .mapToObj(i -> memberships.create(founder,
                        new MembershipDtos.Write("HTTP 会员 " + i, "HTTP 权益 " + i)))
                .toList();
    }

    private static void assertRelationItem(JsonNode item, String expectedName) {
        if (expectedName != null) {
            assertEquals(expectedName, item.path("name").asText());
        }
        assertTrue(item.has("relationId"));
        assertTrue(item.has("membershipId"));
        assertTrue(item.has("name"));
        assertTrue(item.has("benefitsContent"));
        assertTrue(item.has("updatedAt"));
        assertFalse(item.has("contractNo"));
        assertFalse(item.has("signedOn"));
        assertFalse(item.has("startsOn"));
        assertFalse(item.has("endsOn"));
    }

    private JsonNode body(MvcResult result) {
        return json.readTree(result.getResponse().getContentAsByteArray());
    }
}
