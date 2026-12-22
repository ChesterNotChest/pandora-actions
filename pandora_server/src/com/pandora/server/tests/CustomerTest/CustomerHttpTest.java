package com.pandora.server.tests.CustomerTest;

import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.services.CustomerService;
import com.pandora.server.services.CustomerUserService;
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
import org.springframework.jdbc.core.JdbcTemplate;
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
 * 客户 HTTP 形状：会员字段、六项统计/会员授权裁剪与退役端点。
 *
 * <p>业务、授权与迁移全部走真实 MySQL 服务；只有认证令牌使用测试替身。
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
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired jakarta.persistence.EntityManager em;

    @Test
    @DisplayName("客户会员日期返利统计手工往返")
    void 客户会员日期返利统计手工往返() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        long before = customers.page(founder, null, 0, 100).total();

        JsonNode created = body(mvc.perform(post("/api/customers")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"会员字段客户","customerType":"ENTERPRISE",
                                 "membershipExpiresOn":"2026-12-31",
                                 "benefitsReturnedAmount":"9999999999999999.99",
                                 "activityParticipationCount":12,"noWinCount":4}
                                """))
                .andExpect(status().isOk()).andReturn()).path("data");
        long customerId = created.path("id").asLong();
        assertEquals("2026-12-31", created.path("membershipExpiresOn").asText());
        assertEquals("9999999999999999.99", created.path("benefitsReturnedAmount").asText());
        assertEquals(12, created.path("activityParticipationCount").asInt());
        assertEquals(4, created.path("noWinCount").asInt());
        assertFalse(created.has("isMember"));
        assertFalse(created.has("membershipBenefits"));
        assertEquals("9999999999999999.99", jdbc.queryForObject(
                "select benefits_returned_amount from customer where id=?",
                String.class, customerId));

        JsonNode expired = body(mvc.perform(post("/api/customers")
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"过期会员客户","customerType":"PERSONAL",
                                 "membershipExpiresOn":"2020-01-01",
                                 "benefitsReturnedAmount":"0.00"}
                                """))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals("2020-01-01", expired.path("membershipExpiresOn").asText());
        assertEquals("0.00", expired.path("benefitsReturnedAmount").asText());

        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"activityParticipationCount\":2147483647}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.activityParticipationCount").value(2147483647));
        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"activityParticipationCount\":2147483648}"))
                .andExpect(status().isBadRequest());

        for (String amount : new String[]{"10000000000000000", "-1", "1.234", "1e3"}) {
            long totalBefore = customers.page(founder, null, 0, 100).total();
            mvc.perform(post("/api/customers").header("Authorization", token)
                            .contentType(MediaType.APPLICATION_JSON)
                            .content(json.writeValueAsString(Map.of(
                                    "name", "非法金额客户", "customerType", "ENTERPRISE",
                                    "benefitsReturnedAmount", amount))))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.fields.benefitsReturnedAmount").exists());
            assertEquals(totalBefore, customers.page(founder, null, 0, 100).total());
        }
        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"负次数客户","customerType":"ENTERPRISE",
                                 "activityParticipationCount":-1}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.activityParticipationCount").exists());

        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"membershipExpiresOn":null,"benefitsReturnedAmount":null}
                                """))
                .andExpect(status().isOk());
        JsonNode cleared = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", token)).andReturn()).path("data");
        assertTrue(cleared.has("membershipExpiresOn"));
        assertTrue(cleared.path("membershipExpiresOn").isNull());
        assertTrue(cleared.has("benefitsReturnedAmount"));
        assertTrue(cleared.path("benefitsReturnedAmount").isNull());

        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"benefitsReturnedAmount\":\"1.234\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.benefitsReturnedAmount").exists());
        assertEquals(before + 2, customers.page(founder, null, 0, 100).total());

        // 到期日只做展示事实：六项授权、关系数与其它客户事实不随日期自动改变。
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), true, true, true, true, true, true, null));
        CustomerDtos.UpdateRequest postpone = new CustomerDtos.UpdateRequest();
        postpone.setMembershipExpiresOn(java.time.LocalDate.parse("2099-12-31"));
        customers.patch(founder, customerId, postpone);
        Map<String, Object> flags = jdbc.queryForMap(
                "select can_view_contact,can_view_address,can_view_notes,"
                        + "can_view_membership,can_view_activity_participation_count,"
                        + "can_view_no_win_count from customer_user "
                        + "where customer_id=? and user_id=?", customerId, employee.id());
        assertEquals(Boolean.TRUE, flags.get("can_view_contact"));
        assertEquals(Boolean.TRUE, flags.get("can_view_address"));
        assertEquals(Boolean.TRUE, flags.get("can_view_notes"));
        assertEquals(Boolean.TRUE, flags.get("can_view_membership"));
        assertEquals(Boolean.TRUE, flags.get("can_view_activity_participation_count"));
        assertEquals(Boolean.TRUE, flags.get("can_view_no_win_count"));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
    }

    @Test
    @DisplayName("创始人全量且普通关联只读的HTTP状态与键裁剪")
    void 创始人全量且普通关联只读的HTTP状态与键裁剪() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        long first = create(founder, "HTTP 关联客户", "2027-06-30", "66.60", 3, 1);
        long second = create(founder, "HTTP 未关联客户", null, null, 0, 0);
        customerUsers.create(founder, first, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), false, false, false, false, false, false, null));
        String founderToken = users.authorization(founder);
        String adminToken = users.authorization(admin);

        mvc.perform(get("/api/customers").header("Authorization", adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items.length()").value(1))
                .andExpect(jsonPath("$.data.items[0].id").value(first))
                .andExpect(jsonPath("$.data.items[0].membershipExpiresOn").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].activityParticipationCount").doesNotExist());

        mvc.perform(get("/api/customers/" + first).header("Authorization", adminToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.id").value(first))
                .andExpect(jsonPath("$.data.name").value("HTTP 关联客户"))
                .andExpect(jsonPath("$.data.customerType").value("ENTERPRISE"))
                .andExpect(jsonPath("$.data.contact").doesNotExist())
                .andExpect(jsonPath("$.data.membershipExpiresOn").doesNotExist())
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
                .andExpect(jsonPath("$.data.address").exists())
                .andExpect(jsonPath("$.data.notes").exists())
                .andExpect(jsonPath("$.data.membershipExpiresOn").value("2027-06-30"))
                .andExpect(jsonPath("$.data.benefitsReturnedAmount").value("66.60"))
                .andExpect(jsonPath("$.data.activityParticipationCount").value(3))
                .andExpect(jsonPath("$.data.noWinCount").value(1))
                .andExpect(jsonPath("$.data.membershipBenefits").doesNotExist());
        mvc.perform(get("/api/customers").param("keyword", "HTTP 关联客户")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(1))
                .andExpect(jsonPath("$.data.items[0].activityParticipationCount").value(3))
                .andExpect(jsonPath("$.data.items[0].membershipExpiresOn").value("2027-06-30"))
                .andExpect(jsonPath("$.data.items[0].benefitsReturnedAmount").value("66.60"));
    }

    @Test
    @DisplayName("逐组字段含会员日期返利与统计")
    void 逐组字段含会员日期返利与统计() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = create(founder, "HTTP 投影客户", "2026-11-30", "88.00", 6, 2);
        PermissionEvaluator.UserFact contactOnly = users.create(Role.EMPLOYEE);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                contactOnly.id(), true, false, false, true, false, false, null));
        JsonNode contact = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", users.authorization(contactOnly))).andReturn())
                .path("data");

        assertTrue(contact.has("contact"));
        assertEquals("2026-11-30", contact.path("membershipExpiresOn").asText());
        assertEquals("88.00", contact.path("benefitsReturnedAmount").asText());
        assertFalse(contact.has("address"));
        assertFalse(contact.has("notes"));
        assertFalse(contact.has("activityParticipationCount"));
        assertFalse(contact.has("noWinCount"));
        assertFalse(contact.has("membershipBenefits"));
    }

    @Test
    @DisplayName("两个统计独立授权的列表搜索详情投影")
    void 两个统计独立授权的列表搜索详情投影() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = create(founder, "统计裁剪客户", null, null, 9, 5);
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, false, false, null));
        String employeeToken = users.authorization(employee);
        String founderToken = users.authorization(founder);

        for (int mask = 0; mask < 4; mask++) {
            boolean activity = (mask & 1) != 0;
            boolean noWin = (mask & 2) != 0;
            customerUsers.update(founder, customerId, employee.id(),
                    new CustomerDtos.CustomerUserWrite(false, false, false, false,
                            activity, noWin));

            JsonNode detail = body(mvc.perform(get("/api/customers/" + customerId)
                            .header("Authorization", employeeToken)).andReturn()).path("data");
            assertEquals(activity, detail.has("activityParticipationCount"), "detail mask=" + mask);
            assertEquals(noWin, detail.has("noWinCount"), "detail mask=" + mask);

            JsonNode page = body(mvc.perform(get("/api/customers")
                            .header("Authorization", employeeToken)).andReturn()).path("data");
            assertEquals(1, page.path("total").asInt(), "page total mask=" + mask);
            JsonNode pageItem = page.path("items").get(0);
            assertEquals(activity, pageItem.has("activityParticipationCount"), "page mask=" + mask);
            assertEquals(noWin, pageItem.has("noWinCount"), "page mask=" + mask);

            JsonNode search = body(mvc.perform(get("/api/customers")
                            .param("keyword", "统计裁剪")
                            .header("Authorization", employeeToken)).andReturn()).path("data");
            assertEquals(1, search.path("total").asInt(), "search total mask=" + mask);
            JsonNode searchItem = search.path("items").get(0);
            assertEquals(activity, searchItem.has("activityParticipationCount"),
                    "search mask=" + mask);
            assertEquals(noWin, searchItem.has("noWinCount"), "search mask=" + mask);
        }

        JsonNode founderDetail = body(mvc.perform(get("/api/customers/" + customerId)
                        .header("Authorization", founderToken)).andReturn()).path("data");
        assertEquals(9, founderDetail.path("activityParticipationCount").asInt());
        assertEquals(5, founderDetail.path("noWinCount").asInt());
    }

    @Test
    @DisplayName("退役会员路由返回404")
    void retiredMembershipRoutesReturnNotFound() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        long customerId = create(founder, "退役路由客户", null, null, 0, 0);

        mvc.perform(get("/api/memberships").header("Authorization", token))
                .andExpect(status().isNotFound());
        mvc.perform(post("/api/memberships").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"旧会员\",\"benefitsContent\":\"旧权益\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/customers/" + customerId + "/memberships")
                        .header("Authorization", token))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/customers/" + customerId + "/memberships/1")
                        .header("Authorization", token))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/customers/" + customerId + "/memberships/1")
                        .header("Authorization", token))
                .andExpect(status().isNotFound());
    }

    @Test
    @DisplayName("未知字段/超限/空名整单拒绝")
    void strictShapeAndUnknownFields() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        String token = users.authorization(founder);
        long customerId = create(founder, "DTO 严格客户", null, null, 0, 0);

        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"未知字段客户\",\"customerType\":\"ENTERPRISE\","
                                + "\"membershipId\":1}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.membershipId").exists());
        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"旧值创建客户\",\"customerType\":\"ORDINARY\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.customerType").exists());
        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"customerType\":\"ORDINARY\",\"notes\":\"不得写入\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.customerType").exists());
        assertEquals("Note", customers.get(founder, customerId).get("notes"));
        assertEquals("ENTERPRISE", customers.get(founder, customerId).get("customerType").toString());

        mvc.perform(put("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"canViewContact\":true,\"unknown\":1}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.unknown").exists());
    }

    @Test
    @DisplayName("普通新建与编辑拒绝 sourceOrderAt 且整单不写入")
    void sourceOrderAt普通写拒绝且导入可读() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        long customerId = create(founder, "源时间只读客户", null, null, 0, 0);
        // 普通 create 带 sourceOrderAt 整单拒绝并定位该字段
        mvc.perform(post("/api/customers").header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"携带源时间","customerType":"PERSONAL","sourceOrderAt":1790814600000}
                                """))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.sourceOrderAt").exists());
        // 普通 PATCH 带 sourceOrderAt 整单拒绝并定位该字段
        mvc.perform(patch("/api/customers/" + customerId).header("Authorization", token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"sourceOrderAt\":1790814600000}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.sourceOrderAt").exists());
        // 整单未写入：客户备注保持原值
        assertEquals("Note", customers.get(founder, customerId).get("notes"));
    }


    @Test
    @DisplayName("目录仅返回当前可见且名称匹配客户，分组计数不含隐藏客户")
    void scopesDirectoryToVisibleNames() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        String token = "HDIR" + System.nanoTime();
        long visible = create(founder, "阿明" + token, "2028-01-31", "55.00", 4, 2);
        long hidden = create(founder, "张三" + token, null, null, 0, 0);
        customerUsers.create(founder, visible, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), true, false, false, false, false, false, null));
        String founderToken = users.authorization(founder);
        String adminToken = users.authorization(admin);

        JsonNode adminView = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .header("Authorization", adminToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, adminView.path("result").path("total").asInt());
        assertEquals(1, adminView.path("sections").size());
        assertEquals("A", adminView.path("sections").get(0).path("key").asText());
        assertEquals(1, adminView.path("sections").get(0).path("count").asInt());
        assertEquals(0, adminView.path("sections").get(0).path("firstOffset").asInt());
        JsonNode adminItem = adminView.path("result").path("items").get(0);
        assertEquals(visible, adminItem.path("id").asLong());
        assertTrue(adminItem.has("contact"));
        assertFalse(adminItem.has("address"));
        assertFalse(adminItem.has("notes"));
        assertFalse(adminItem.has("membershipExpiresOn"));
        assertFalse(adminItem.has("activityParticipationCount"));
        assertFalse(adminItem.has("noWinCount"));

        JsonNode founderView = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(2, founderView.path("result").path("total").asInt());
        assertEquals("A", founderView.path("sections").get(0).path("key").asText());
        assertEquals(0, founderView.path("sections").get(0).path("firstOffset").asInt());
        assertEquals("Z", founderView.path("sections").get(1).path("key").asText());
        assertEquals(1, founderView.path("sections").get(1).path("firstOffset").asInt());
        JsonNode founderItem = founderView.path("result").path("items").get(1);
        assertEquals(hidden, founderItem.path("id").asLong());
        assertTrue(founderItem.has("contact"));
        assertTrue(founderItem.has("address"));
        assertTrue(founderItem.has("notes"));
        assertEquals("2028-01-31", founderView.path("result").path("items").get(0)
                .path("membershipExpiresOn").asText());
    }

    @Test
    @DisplayName("无客户查看权调用目录返回 FORBIDDEN 且不返回目录数据")
    void rejectsDirectoryWithoutViewPermission() throws Exception {
        PermissionEvaluator.UserFact actor = users.create(Role.TEAM_LEAD);
        String token = users.authorization(actor);
        int changed = jdbc.update(
                "update role_permission set permission_entity_name='stp:view:cust' "
                        + "where role_name=? and operation_name='view' and resource_name='cust' "
                        + "and disabled=false",
                actor.role().name());
        assertEquals(1, changed);
        em.clear();

        mvc.perform(get("/api/customers/directory")
                        .header("Authorization", token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.data").doesNotExist());
    }

    @Test
    @DisplayName("目录类型筛选与权限、关键词、分组、分页及 total 同源")
    void filtersDirectoryByTypeWithinVisibleScope() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        String token = "HTYPE" + System.nanoTime();
        long visiblePersonal = createTyped(founder, "阿明P" + token, "PERSONAL",
                null, null, 0, 0);
        long visibleEnterprise = createTyped(founder, "阿明E" + token, "ENTERPRISE",
                null, null, 0, 0);
        long hiddenPersonal = createTyped(founder, "白雪P" + token, "PERSONAL",
                null, null, 0, 0);
        long hiddenEnterprise = createTyped(founder, "白雪E" + token, "ENTERPRISE",
                null, null, 0, 0);
        customerUsers.create(founder, visiblePersonal, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), true, false, false, false, false, false, null));
        customerUsers.create(founder, visibleEnterprise, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), false, true, false, false, false, false, null));
        String founderToken = users.authorization(founder);
        String adminToken = users.authorization(admin);

        JsonNode all = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(4, all.path("result").path("total").asInt());
        assertEquals("A", all.path("sections").get(0).path("key").asText());
        assertEquals(2, all.path("sections").get(0).path("count").asInt());
        assertEquals(0, all.path("sections").get(0).path("firstOffset").asInt());
        assertEquals("B", all.path("sections").get(1).path("key").asText());
        assertEquals(2, all.path("sections").get(1).path("count").asInt());
        assertEquals(2, all.path("sections").get(1).path("firstOffset").asInt());

        JsonNode personal = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .param("customerType", "PERSONAL")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(2, personal.path("result").path("total").asInt());
        assertEquals(1, personal.path("sections").get(0).path("count").asInt());
        assertEquals(1, personal.path("sections").get(1).path("count").asInt());
        assertEquals(1, personal.path("sections").get(1).path("firstOffset").asInt());
        assertEquals(java.util.List.of(visiblePersonal, hiddenPersonal),
                items(personal));
        assertEquals("PERSONAL", personal.path("result").path("items").get(0)
                .path("customerType").asText());

        JsonNode enterprise = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .param("customerType", "ENTERPRISE")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(2, enterprise.path("result").path("total").asInt());
        assertEquals(java.util.List.of(visibleEnterprise, hiddenEnterprise),
                items(enterprise));

        JsonNode keywordAndType = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", "P" + token)
                        .param("customerType", "PERSONAL")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(2, keywordAndType.path("result").path("total").asInt());
        assertEquals(java.util.List.of(visiblePersonal, hiddenPersonal),
                items(keywordAndType));
        mvc.perform(get("/api/customers/directory")
                        .param("keyword", "P" + token)
                        .param("customerType", "ENTERPRISE")
                        .header("Authorization", founderToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.result.total").value(0))
                .andExpect(jsonPath("$.data.sections").isEmpty());

        JsonNode adminPersonal = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .param("customerType", "PERSONAL")
                        .header("Authorization", adminToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, adminPersonal.path("result").path("total").asInt());
        assertEquals(java.util.List.of(visiblePersonal), items(adminPersonal));
        JsonNode adminItem = adminPersonal.path("result").path("items").get(0);
        assertTrue(adminItem.has("contact"));
        assertFalse(adminItem.has("address"));
        assertFalse(adminItem.has("notes"));
        assertFalse(adminItem.has("membershipExpiresOn"));
        assertFalse(adminItem.has("activityParticipationCount"));
        assertFalse(adminItem.has("noWinCount"));

        JsonNode adminEnterprise = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", token)
                        .param("customerType", "ENTERPRISE")
                        .header("Authorization", adminToken))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(1, adminEnterprise.path("result").path("total").asInt());
        assertEquals(java.util.List.of(visibleEnterprise), items(adminEnterprise));

        for (String invalid : new String[]{"ORDINARY", "BAD", "personal"}) {
            mvc.perform(get("/api/customers/directory")
                            .param("keyword", token)
                            .param("customerType", invalid)
                            .header("Authorization", founderToken))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                    .andExpect(jsonPath("$.error.fields.customerType").exists())
                    .andExpect(jsonPath("$.data").doesNotExist());
        }
    }

    @Test
    @DisplayName("目录返回全局位置与默认分页，分页参数非法拒绝且原列表契约不变")
    void returnsGlobalOffsetsAndValidatesPaging() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        String token = users.authorization(founder);
        String keyword = "HPAGE" + System.nanoTime();
        create(founder, "阿明" + keyword, null, null, 0, 0);
        create(founder, "白雪A" + keyword, null, null, 0, 0);
        create(founder, "白雪B" + keyword, null, null, 0, 0);
        create(founder, "张三" + keyword, null, null, 0, 0);
        create(founder, "3号" + keyword, null, null, 0, 0);

        JsonNode first = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", keyword)
                        .header("Authorization", token))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(5, first.path("result").path("total").asInt());
        assertEquals(0, first.path("result").path("page").asInt());
        assertEquals(20, first.path("result").path("size").asInt());
        assertEquals(4, first.path("sections").size());
        assertEquals("A", first.path("sections").get(0).path("key").asText());
        assertEquals(0, first.path("sections").get(0).path("firstOffset").asInt());
        assertEquals("B", first.path("sections").get(1).path("key").asText());
        assertEquals(2, first.path("sections").get(1).path("count").asInt());
        assertEquals(1, first.path("sections").get(1).path("firstOffset").asInt());
        assertEquals("Z", first.path("sections").get(2).path("key").asText());
        assertEquals(3, first.path("sections").get(2).path("firstOffset").asInt());
        assertEquals("#", first.path("sections").get(3).path("key").asText());
        assertEquals(4, first.path("sections").get(3).path("firstOffset").asInt());
        long sectionSum = 0;
        for (JsonNode section : first.path("sections")) {
            sectionSum += section.path("count").asLong();
        }
        assertEquals(5, sectionSum);

        int[] sizes = {2, 2, 1};
        for (int page = 0; page < sizes.length; page++) {
            JsonNode view = body(mvc.perform(get("/api/customers/directory")
                            .param("keyword", keyword)
                            .param("page", String.valueOf(page))
                            .param("size", "2")
                            .header("Authorization", token))
                    .andExpect(status().isOk()).andReturn()).path("data");
            assertEquals(first.path("sections"), view.path("sections"));
            assertEquals(5, view.path("result").path("total").asInt());
            assertEquals(sizes[page], view.path("result").path("items").size());
            assertEquals(page, view.path("result").path("page").asInt());
        }

        JsonNode empty = body(mvc.perform(get("/api/customers/directory")
                        .param("keyword", keyword + "-NONE")
                        .header("Authorization", token))
                .andExpect(status().isOk()).andReturn()).path("data");
        assertEquals(0, empty.path("result").path("total").asInt());
        assertEquals(0, empty.path("sections").size());
        assertEquals(0, empty.path("result").path("items").size());

        mvc.perform(get("/api/customers/directory").param("keyword", keyword)
                        .param("page", "-1").header("Authorization", token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.page").exists());
        for (String size : new String[]{"0", "101"}) {
            mvc.perform(get("/api/customers/directory").param("keyword", keyword)
                            .param("size", size).header("Authorization", token))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.error.fields.size").exists());
        }

        mvc.perform(get("/api/customers").param("keyword", keyword)
                        .param("page", "0").param("size", "2")
                        .header("Authorization", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items.length()").value(2))
                .andExpect(jsonPath("$.data.page").value(0))
                .andExpect(jsonPath("$.data.size").value(2))
                .andExpect(jsonPath("$.data.total").value(5))
                .andExpect(jsonPath("$.data.sections").doesNotExist());
    }

    private long create(PermissionEvaluator.UserFact actor, String name, String expiresOn,
                        String amount, int activityCount, int noWinCount) {
        return createTyped(actor, name, "ENTERPRISE", expiresOn, amount, activityCount, noWinCount);
    }

    private long createTyped(PermissionEvaluator.UserFact actor, String name, String customerType,
                             String expiresOn, String amount, int activityCount, int noWinCount) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", name);
        body.put("customerType", customerType);
        body.put("contactName", "Alice");
        body.put("contactPhone", "13800000000");
        body.put("address", "Road");
        body.put("notes", "Note");
        body.put("membershipExpiresOn", expiresOn);
        body.put("benefitsReturnedAmount", amount);
        body.put("activityParticipationCount", activityCount);
        body.put("noWinCount", noWinCount);
        try {
            return ((Number) customers.create(actor, json.readValue(
                    json.writeValueAsString(body), CustomerDtos.CreateRequest.class)).get("id"))
                    .longValue();
        } catch (Exception ex) {
            throw new IllegalStateException(ex);
        }
    }

    private static java.util.List<Long> items(JsonNode directory) {
        java.util.List<Long> ids = new java.util.ArrayList<>();
        for (JsonNode item : directory.path("result").path("items")) {
            ids.add(item.path("id").asLong());
        }
        return ids;
    }

    private JsonNode body(MvcResult result) {
        return json.readTree(result.getResponse().getContentAsByteArray());
    }
}
