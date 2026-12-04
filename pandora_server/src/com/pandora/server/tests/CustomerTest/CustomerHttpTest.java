package com.pandora.server.tests.CustomerTest;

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

import java.util.LinkedHashMap;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 客户 HTTP 形状：手机号严格规则、字段边界、四组键的权限裁剪与 16 种 bool 组合。
 *
 * <p>业务、关系、权限全部走真实 MySQL 服务；只有认证令牌使用测试替身。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerMembershipService customerMemberships;
    @Autowired MembershipService memberships;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("未知字段/超限/空名整单拒绝，PATCH 缺省保持且空白清 null")
    void strictShapeAndPatchSemantics() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        long before = customers.page(founder, null, 0, 100).total();

        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"未知字段客户\",\"customerType\":\"ENTERPRISE\","
                                + "\"membershipId\":1}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.membershipId").exists());
        assertEquals(before, customers.page(founder, null, 0, 100).total());

        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"" + "客".repeat(129)
                                + "\",\"customerType\":\"ENTERPRISE\",\"contactPhone\":\"111\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.name").exists());

        for (String invalidPhone : new String[]{"111", "138000000001", "12800000000"}) {
            mvc.perform(post("/api/customers").header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"name\":\"非法手机号\",\"customerType\":\"ENTERPRISE\","
                                    + "\"contactPhone\":\"" + invalidPhone + "\"}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.fields.contactPhone").exists());
        }
        assertEquals(before, customers.page(founder, null, 0, 100).total());

        JsonNode created = body(mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Patch 客户\",\"customerType\":\"ENTERPRISE\","
                                + "\"contactName\":\"Alice\",\"contactPhone\":\" 13800000000 \","
                                + "\"address\":\"Road\",\"notes\":\"Note\"}"))
                .andExpect(status().isOk()).andReturn()).path("data");
        long id = created.get("id").asLong();
        assertEquals("13800000000", created.path("contact").path("contactPhone").asText());

        mvc.perform(patch("/api/customers/" + id).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":null,\"contactPhone\":\"999\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.name").exists());
        assertEquals("13800000000", body(mvc.perform(get("/api/customers/" + id)
                        .header("Authorization", token)).andReturn())
                .path("data").path("contact").path("contactPhone").asText());

        mvc.perform(patch("/api/customers/" + id).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"currentMembershipId\":3}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.currentMembershipId").exists());

        mvc.perform(patch("/api/customers/" + id).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"contactName\":\"   \",\"address\":null}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.name").value("Patch 客户"));
        JsonNode cleared = body(mvc.perform(get("/api/customers/" + id)
                        .header("Authorization", token)).andReturn()).path("data");
        assertTrue(cleared.path("contact").has("contactName"));
        assertTrue(cleared.path("contact").path("contactName").isNull());
        assertTrue(cleared.has("address"));
        assertTrue(cleared.path("address").isNull());
        assertEquals("13800000000", cleared.path("contact").path("contactPhone").asText());

        mvc.perform(patch("/api/customers/" + id).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"contactPhone\":\"   \"}"))
                .andExpect(status().isOk());
        JsonNode phoneCleared = body(mvc.perform(get("/api/customers/" + id)
                        .header("Authorization", token)).andReturn()).path("data");
        assertTrue(phoneCleared.path("contact").has("contactPhone"));
        assertTrue(phoneCleared.path("contact").path("contactPhone").isNull());
        assertEquals("Patch 客户", customers.get(founder, id).get("name"));
    }

    @Test
    @DisplayName("全部新写DTO本地拒绝未知字段")
    void everyWriteDtoRejectsUnknownFields() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(founder);
        long customerId = create(founder, "DTO 严格客户");

        mvc.perform(post("/api/memberships").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"DTO 会员\",\"benefitsContent\":\"权益\","
                                + "\"unknown\":1}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.unknown").exists());

        mvc.perform(put("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewContact\":true,\"unknown\":1}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.unknown").exists());

        mvc.perform(post("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"membershipId\":1}"))
                .andExpect(status().isMethodNotAllowed());
    }

    @Test
    @DisplayName("创始人全量且普通关联只读的HTTP状态与键裁剪")
    void founderAndRelatedAdminHttp() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        long first = create(founder, "HTTP 关联客户");
        long second = create(founder, "HTTP 未关联客户");
        customerUsers.create(founder, first, new CustomerDtos.CustomerUserCreateRequest(admin.id(), false, false, false, false, null));
        String founderToken = users.authorization(founder);
        String adminToken = users.authorization(admin);

        mvc.perform(get("/api/customers").header("Authorization", adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items.length()").value(1))
                .andExpect(jsonPath("$.data.items[0].id").value(first));

        mvc.perform(get("/api/customers/" + first).header("Authorization", adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(first))
                .andExpect(jsonPath("$.data.contact").doesNotExist())
                .andExpect(jsonPath("$.data.membershipBenefits").doesNotExist());
        mvc.perform(get("/api/customers/" + second).header("Authorization", adminToken))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + (Long.MAX_VALUE - 9))
                        .header("Authorization", adminToken))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers/" + (Long.MAX_VALUE - 9))
                        .header("Authorization", founderToken))
                .andExpect(status().isNotFound());

        mvc.perform(patch("/api/customers/" + first).header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"contactName\":\"不能写\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/customers").header("Authorization", adminToken)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"管理员不能建\",\"customerType\":\"ENTERPRISE\"}"))
                .andExpect(status().isForbidden());

        mvc.perform(get("/api/customers/" + first).header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.contact").exists())
                .andExpect(jsonPath("$.data.membershipBenefits.total").value(0))
                .andExpect(jsonPath("$.data.membershipContracts").doesNotExist());
    }

    @Test
    @DisplayName("逐组字段不泄露的HTTP状态与键裁剪")
    void hiddenGroupsAreAbsentFromJson() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = create(founder, "HTTP 投影客户");
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("HTTP 金卡", "HTTP 权益正文"));
        customerMemberships.add(founder, customerId, membership.id());

        PermissionEvaluator.UserFact contactOnly = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(contactOnly.id(), true, false, false, false, null));
        JsonNode contact = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(contactOnly))).andReturn())
                .path("data");
        assertTrue(contact.has("contact"));
        assertFalse(contact.has("address"));
        assertFalse(contact.has("notes"));
        assertFalse(contact.has("membershipBenefits"));
        assertFalse(contact.has("membershipContracts"));

        PermissionEvaluator.UserFact benefitOnly = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(benefitOnly.id(), false, false, false, true, null));
        JsonNode benefit = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(benefitOnly))).andReturn())
                .path("data");
        assertFalse(benefit.has("contact"));
        assertFalse(benefit.has("address"));
        assertFalse(benefit.has("notes"));
        assertFalse(benefit.has("membershipContracts"));
        JsonNode benefitItem = benefit.path("membershipBenefits").path("items").get(0);
        assertEquals("HTTP 金卡", benefitItem.path("name").asText());
        assertEquals("HTTP 权益正文", benefitItem.path("benefitsContent").asText());
        assertEquals(membership.id(), benefitItem.path("membershipId").asLong());
        assertTrue(benefitItem.has("updatedAt"));
        assertFalse(benefitItem.has("contractNo"));
        assertFalse(benefitItem.has("signedOn"));
        assertFalse(benefitItem.has("startsOn"));
        assertFalse(benefitItem.has("endsOn"));
        assertEquals(1, benefit.path("membershipBenefits").path("total").asLong());
    }

    @Test
    @DisplayName("16 种四项 bool 组合的 HTTP 键存在性一致")
    void allSixteenBooleanCombinations() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = create(founder, "HTTP 组合客户");
        MembershipDtos.View membership = memberships.create(founder,
                new MembershipDtos.Write("组合会员", "组合权益"));
        customerMemberships.add(founder, customerId, membership.id());
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        String founderToken = users.authorization(founder);
        String employeeToken = users.authorization(employee);
        mvc.perform(post("/api/customers/" + customerId + "/users")
                .header("Authorization", founderToken)
                .contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsString(java.util.Map.of("userId", employee.id()))))
                .andExpect(status().isOk());

        for (int mask = 0; mask < 16; mask++) {
            Map<String, Object> flags = new LinkedHashMap<>();
            flags.put("canViewContact", (mask & 1) != 0);
            flags.put("canViewAddress", (mask & 2) != 0);
            flags.put("canViewNotes", (mask & 4) != 0);
            flags.put("canViewMembership", (mask & 8) != 0);
            mvc.perform(put("/api/customers/" + customerId + "/users/" + employee.id())
                            .header("Authorization", founderToken)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(flags)))
                    .andExpect(status().isOk());

            JsonNode data = body(mvc.perform(get("/api/customers/" + customerId)
                            .header("Authorization", employeeToken)).andReturn()).path("data");
            assertEquals((mask & 1) != 0, data.has("contact"), "contact mask=" + mask);
            assertEquals((mask & 2) != 0, data.has("address"), "address mask=" + mask);
            assertEquals((mask & 4) != 0, data.has("notes"), "notes mask=" + mask);
            assertEquals((mask & 8) != 0, data.has("membershipBenefits"),
                    "benefits mask=" + mask);
            assertFalse(data.has("membershipContracts"), "contracts mask=" + mask);
            if ((mask & 8) != 0) {
                assertTrue(data.path("membershipBenefits").has("total"));
                assertEquals(1, data.path("membershipBenefits").path("total").asLong());
            }
        }
    }

    @Test
    @DisplayName("撤销后分页与详情一致的HTTP状态与键裁剪")
    void revocationOverHttp() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = create(founder, "HTTP 撤销客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(employee.id(), true, true, true, true, null));
        String token = users.authorization(employee);

        mvc.perform(get("/api/customers/" + customerId).header("Authorization", token))
                .andExpect(status().isOk());
        mvc.perform(delete("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk());
        mvc.perform(get("/api/customers/" + customerId).header("Authorization", token))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/customers").header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(0));
        mvc.perform(delete("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk());
    }

    private long create(PermissionEvaluator.UserFact actor, String name) {
        return ((Number) customers.create(actor, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", "Alice", "13800000000", "Road", "Note"))
                .get("id")).longValue();
    }

    private JsonNode body(MvcResult result) {
        return json.readTree(result.getResponse().getContentAsByteArray());
    }
}
