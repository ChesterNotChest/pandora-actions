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
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 三种客户会员投影的 HTTP 第二页、total、last 与隐藏键完全不存在。
 *
 * <p>重点不是重复 service 断言，而是 JSON 形状：无权组不能留下 null 或 total 占位。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerMembershipHttpTest {

    @Autowired
    MockMvc mvc;
    @Autowired
    ObjectMapper json;
    @Autowired
    CustomerService customers;
    @Autowired
    CustomerUserService customerUsers;
    @Autowired
    CustomerMembershipService customerMemberships;
    @Autowired
    MembershipService memberships;
    @Autowired
    ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("三种投影第二页权限与JSON裁剪")
    void threeProjectionsSecondPageAndJsonShape() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "HTTP 跨页客户", "ENTERPRISE", "Alice", "138", "Road", "Note")).get("id")).longValue();
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("HTTP 跨页会员", "HTTP 跨页权益"));
        for (int i = 0; i < 21; i++) {
            customerMemberships.create(founder, customerId,
                    new CustomerDtos.CustomerMembershipWrite(membership.id(), "HTTP-PAGE-" + i,
                            "2025-01-01", "2025-01-01", "2025-12-31"));
        }
        PermissionEvaluator.UserFact contractOnly = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact benefitOnly = users.create(Role.EMPLOYEE);
        customerUsers.set(founder, customerId, contractOnly.id(),
                new CustomerDtos.CustomerUserWrite(true, false, false, false, true));
        customerUsers.set(founder, customerId, benefitOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));
        String founderToken = users.authorization(founder);
        String contractToken = users.authorization(contractOnly);
        String benefitToken = users.authorization(benefitOnly);

        JsonNode management0 = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", founderToken)
                        .param("projection", "management")
                        .param("page", "0").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(20, management0.path("items").size());
        assertEquals(21, management0.path("total").asLong());
        assertEquals(0, management0.path("page").asInt());
        assertEquals(20, management0.path("size").asInt());
        assertFalse(management0.path("last").asBoolean());

        JsonNode management1 = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", founderToken)
                        .param("projection", "management")
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, management1.path("items").size());
        assertEquals(21, management1.path("total").asLong());
        assertTrue(management1.path("last").asBoolean());
        assertTrue(management0.path("items").get(0).path("relationId").asLong()
                > management1.path("items").get(0).path("relationId").asLong());

        JsonNode benefits = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", benefitToken)
                        .param("projection", "benefits")
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, benefits.path("items").size());
        assertEquals(21, benefits.path("total").asLong());
        assertTrue(benefits.path("last").asBoolean());
        JsonNode benefitItem = benefits.path("items").get(0);
        assertTrue(benefitItem.has("relationId"));
        assertTrue(benefitItem.has("name"));
        assertTrue(benefitItem.has("benefitsContent"));
        assertTrue(benefitItem.has("startsOn"));
        assertTrue(benefitItem.has("endsOn"));
        assertFalse(benefitItem.has("contractNo"));
        assertFalse(benefitItem.has("signedOn"));

        JsonNode contracts = body(mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", contractToken)
                        .param("projection", "contracts")
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, contracts.path("items").size());
        assertEquals(21, contracts.path("total").asLong());
        JsonNode contractItem = contracts.path("items").get(0);
        assertTrue(contractItem.has("relationId"));
        assertTrue(contractItem.has("contractNo"));
        assertTrue(contractItem.has("signedOn"));
        assertFalse(contractItem.has("name"));
        assertFalse(contractItem.has("benefitsContent"));
        assertFalse(contractItem.has("startsOn"));
        assertFalse(contractItem.has("endsOn"));

        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", benefitToken)
                        .param("projection", "management"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", benefitToken)
                        .param("projection", "contracts"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", contractToken)
                        .param("projection", "benefits"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", founderToken)
                        .param("projection", "unknown"))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", benefitToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"membershipId\":" + membership.id()
                                + ",\"contractNo\":\"NO\",\"signedOn\":\"2025-01-01\","
                                + "\"startsOn\":\"2025-01-01\",\"endsOn\":\"2025-12-31\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(patch("/api/customers/" + customerId + "/memberships/"
                        + management0.path("items").get(0).path("relationId").asLong())
                        .header("Authorization", contractToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"membershipId\":" + membership.id()
                                + ",\"contractNo\":\"NO\",\"signedOn\":\"2025-01-01\","
                                + "\"startsOn\":\"2025-01-01\",\"endsOn\":\"2025-12-31\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    @DisplayName("详情内嵌首批20条、分页元信息与无权组total不存在")
    void detailEmbedsFirstTwentyAndOmitsHiddenGroups() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "HTTP 详情客户", "ENTERPRISE", "Alice", "138", "Road", "Note")).get("id")).longValue();
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("HTTP 详情会员", "HTTP 详情权益"));
        for (int i = 0; i < 21; i++) {
            customerMemberships.create(founder, customerId,
                    new CustomerDtos.CustomerMembershipWrite(membership.id(), "DETAIL-" + i,
                            "2025-01-01", "2025-01-01", "2025-12-31"));
        }
        PermissionEvaluator.UserFact benefitsOnly = users.create(Role.EMPLOYEE);
        customerUsers.set(founder, customerId, benefitsOnly.id(),
                new CustomerDtos.CustomerUserWrite(false, false, false, true, false));

        JsonNode founderDetail = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(founder))).andReturn())
                .path("data");
        JsonNode founderBenefits = founderDetail.path("membershipBenefits");
        assertEquals(20, founderBenefits.path("items").size());
        assertEquals(21, founderBenefits.path("total").asLong());
        assertEquals(0, founderBenefits.path("page").asInt());
        assertEquals(20, founderBenefits.path("size").asInt());
        JsonNode founderContracts = founderDetail.path("membershipContracts");
        assertEquals(20, founderContracts.path("items").size());
        assertEquals(21, founderContracts.path("total").asLong());

        JsonNode employeeDetail = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(benefitsOnly))).andReturn())
                .path("data");
        assertEquals(20, employeeDetail.path("membershipBenefits").path("items").size());
        assertEquals(21, employeeDetail.path("membershipBenefits").path("total").asLong());
        assertFalse(employeeDetail.has("membershipContracts"));
        assertFalse(employeeDetail.has("contact"));
        assertFalse(employeeDetail.has("address"));
        assertFalse(employeeDetail.has("notes"));
    }

    private JsonNode body(MvcResult result) {
        return json.readTree(result.getResponse().getContentAsByteArray());
    }
}