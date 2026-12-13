package com.pandora.server.tests.CustomerLiaisonTest;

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

import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 对接记录 HTTP 契约：沿用客户详情授权、作者投影、稳定分页、UTC 毫秒和统一错误边界。
 *
 * <p>只有认证令牌是测试替身；客户、授权、对接记录和错误响应都走真实 MySQL 与
 * 真实控制器。{@code customer_user} 的有效性由 {@code revoke_at} 表达：
 * 人工收回物理删除，到期由共用有效谓词即时拒绝，无需等待清理任务。
 */
@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerLiaisonHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("创始人与普通关联读取")
    void founderAndRelatedEmployeeRead() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact admin = users.create(Role.ADMIN);
        PermissionEvaluator.UserFact unrelated = users.create(Role.EMPLOYEE);
        long first = createCustomer(founder, "授权客户甲");
        long second = createCustomer(founder, "授权客户乙");
        insert(first, unrelated.id(), Instant.parse("2026-11-01T00:00:00.000Z"), "甲记录一");
        insert(first, admin.id(), Instant.parse("2026-11-01T00:00:01.000Z"), "甲记录二");
        insert(second, founder.id(), Instant.parse("2026-11-01T00:00:02.000Z"), "乙记录");
        customerUsers.create(founder, first, new CustomerDtos.CustomerUserCreateRequest(
                admin.id(), false, false, false, false, null));

        JsonNode founderFirst = data(mvc.perform(get("/api/customers/" + first + "/liaisons")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(2, founderFirst.path("total").asLong());
        assertEquals(2, founderFirst.path("items").size());
        for (JsonNode item : founderFirst.path("items")) {
            assertEquals(first, item.path("customerId").asLong());
            long authorId = item.path("authorUserId").asLong();
            assertTrue(authorId == unrelated.id() || authorId == admin.id());
            assertEquals(authorName(authorId), item.path("authorName").asText());
            assertEquals(Set.of("id", "customerId", "authorUserId", "authorName",
                    "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt"), propertyNames(item));
        }

        JsonNode founderSecond = data(mvc.perform(get("/api/customers/" + second + "/liaisons")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(1, founderSecond.path("total").asLong());
        assertEquals("乙记录", founderSecond.path("items").get(0).path("content").asText());
        assertEquals(founder.id(), founderSecond.path("items").get(0)
                .path("authorUserId").asLong());
        assertEquals(authorName(founder.id()), founderSecond.path("items").get(0)
                .path("authorName").asText());

        JsonNode adminFirst = data(mvc.perform(get("/api/customers/" + first + "/liaisons")
                        .header("Authorization", users.authorization(admin)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(2, adminFirst.path("total").asLong());
        for (JsonNode item : adminFirst.path("items")) {
            assertEquals(Set.of("id", "customerId", "authorUserId", "authorName",
                    "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt"), propertyNames(item));
        }

        mvc.perform(get("/api/customers/" + second + "/liaisons")
                        .header("Authorization", users.authorization(admin)))
                .andExpect(status().isForbidden());
        // unrelated 是甲客户一条记录的作者，但没有 customer_user 关系：作者身份不授予读取权。
        mvc.perform(get("/api/customers/" + first + "/liaisons")
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, first, unrelated.id()));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, second, admin.id()));
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, first, founder.id()));
    }

    @Test
    @DisplayName("授权撤销或到期即时拒绝")
    void revokedGrantIsRejectedImmediately() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "撤销客户");
        insert(customerId, employee.id(), Instant.parse("2026-11-02T00:00:00.000Z"),
                "撤销前可见");
        customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(employee.id(),
                        false, false, false, false, null));

        JsonNode visible = data(mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(employee.id(), visible.path("items").get(0)
                .path("authorUserId").asLong());
        assertEquals(authorName(employee.id()), visible.path("items").get(0)
                .path("authorName").asText());
        mvc.perform(delete("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk());

        MvcResult rejected = mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isForbidden()).andReturn();
        JsonNode body = body(rejected);
        assertTrue(body.path("data").isNull());
        assertFalse(body.has("items"));
        assertFalse(json.writeValueAsString(body).contains("撤销前可见"));

        // 人工收回按统一物理删除合同移除关系行，不保留撤销状态。
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));

        // 定时到期即时失权：到期前可读；把收回时刻设为创建时刻（合法过去时刻）
        // 后立即 403，无需等待后台清理，关系行仍在。
        customerUsers.create(founder, customerId,
                new CustomerDtos.CustomerUserCreateRequest(employee.id(),
                        false, false, false, false,
                        Instant.now().plusSeconds(3600)));
        mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isOk());

        CustomerDtos.CustomerUserWrite expired = new CustomerDtos.CustomerUserWrite(
                false, false, false, false);
        expired.setRevokeAt(jdbc.queryForObject(
                "select created_at from customer_user where customer_id=? and user_id=?",
                Timestamp.class, customerId, employee.id()).toInstant());
        customerUsers.update(founder, customerId, employee.id(), expired);
        MvcResult expiredBody = mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isForbidden()).andReturn();
        assertFalse(json.writeValueAsString(body(expiredBody)).contains("撤销前可见"));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, employee.id()));
    }

    @Test
    @DisplayName("越权与不存在不泄露")
    void unrelatedAndMissingCustomerDoNotLeak() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact unrelated = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "不泄露客户");
        insert(customerId, unrelated.id(), Instant.parse("2026-11-03T00:00:00.000Z"),
                "不泄露正文");

        JsonNode existingHidden = body(mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn());
        long missingId = Long.MAX_VALUE - 9;
        JsonNode missingHidden = body(mvc.perform(get("/api/customers/" + missingId + "/liaisons")
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn());
        assertEquals(existingHidden.get("error"), missingHidden.get("error"));
        assertTrue(existingHidden.path("data").isNull());
        assertTrue(missingHidden.path("data").isNull());
        assertFalse(json.writeValueAsString(existingHidden).contains("不泄露客户"));
        assertFalse(json.writeValueAsString(missingHidden).contains("不泄露客户"));

        JsonNode founderMissing = body(mvc.perform(get("/api/customers/" + missingId + "/liaisons")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isNotFound()).andReturn());
        assertEquals("NOT_FOUND", founderMissing.path("error").path("code").asText());
        assertTrue(founderMissing.path("data").isNull());
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id=? and user_id=?",
                Integer.class, customerId, unrelated.id()));
    }

    @Test
    @DisplayName("分页与排序")
    void pagingOrderingAndParameterBounds() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "分页客户");
        Instant base = Instant.parse("2026-11-04T00:00:00.000Z");
        List<Row> rows = new ArrayList<>();
        for (int i = 0; i < 21; i++) {
            Instant at = base.plusMillis(i / 3);
            rows.add(new Row(insert(customerId, founder.id(), at, "分页正文-" + i), at));
        }
        List<Long> expected = rows.stream()
                .sorted(Comparator.comparing(Row::at).reversed()
                        .thenComparing(Row::id, Comparator.reverseOrder()))
                .map(Row::id).toList();

        JsonNode first = data(mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(0, first.path("page").asInt());
        assertEquals(20, first.path("size").asInt());
        assertEquals(21, first.path("total").asLong());
        assertEquals(20, first.path("items").size());
        assertFalse(first.path("last").asBoolean());

        JsonNode second = data(mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "1").param("size", "20"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(1, second.path("page").asInt());
        assertEquals(20, second.path("size").asInt());
        assertEquals(21, second.path("total").asLong());
        assertEquals(1, second.path("items").size());
        assertTrue(second.path("last").asBoolean());

        List<Long> actual = new ArrayList<>();
        first.path("items").forEach(item -> actual.add(item.path("id").asLong()));
        second.path("items").forEach(item -> actual.add(item.path("id").asLong()));
        assertEquals(expected, actual);
        assertEquals(21, new HashSet<>(actual).size());
        for (JsonNode item : first.path("items")) {
            assertEquals(customerId, item.path("customerId").asLong());
            assertEquals(founder.id(), item.path("authorUserId").asLong());
            assertEquals(authorName(founder.id()), item.path("authorName").asText());
            assertTrue(item.path("liaisonAt").asText()
                    .matches("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}\\.\\d{3}Z$"));
            assertEquals(Set.of("id", "customerId", "authorUserId", "authorName",
                    "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt"), propertyNames(item));
        }

        JsonNode max = data(mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("size", "100"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(100, max.path("size").asInt());
        assertEquals(21, max.path("items").size());
        assertTrue(max.path("last").asBoolean());

        mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("size", "101"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("size")));
        mvc.perform(get("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "-1"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("page")));
    }

    @Test
    @DisplayName("空集合与末页")
    void emptyAndBeyondLastPage() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        long empty = createCustomer(founder, "空记录客户");
        long other = createCustomer(founder, "他客户");
        insert(other, founder.id(), Instant.parse("2026-11-05T00:00:00.000Z"), "他客户记录一");
        insert(other, founder.id(), Instant.parse("2026-11-05T00:00:01.000Z"), "他客户记录二");
        insert(empty, founder.id(), Instant.parse("2026-11-05T00:00:02.000Z"), "目标记录一");
        insert(empty, founder.id(), Instant.parse("2026-11-05T00:00:03.000Z"), "目标记录二");
        insert(empty, founder.id(), Instant.parse("2026-11-05T00:00:04.000Z"), "目标记录三");

        long noRecords = createCustomer(founder, "真正空客户");
        JsonNode none = data(mvc.perform(get("/api/customers/" + noRecords + "/liaisons")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(0, none.path("total").asLong());
        assertEquals(0, none.path("items").size());
        assertEquals(0, none.path("page").asInt());
        assertEquals(20, none.path("size").asInt());
        assertTrue(none.path("last").asBoolean());

        JsonNode beyond = data(mvc.perform(get("/api/customers/" + empty + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "5").param("size", "20"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(3, beyond.path("total").asLong());
        assertEquals(0, beyond.path("items").size());
        assertEquals(5, beyond.path("page").asInt());
        assertEquals(20, beyond.path("size").asInt());
        assertTrue(beyond.path("last").asBoolean());

        // 合法页码的 int 上限也必须按 long 计算 consumed，不能先溢出成负的 last=false。
        JsonNode maxPage = data(mvc.perform(get("/api/customers/" + empty + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", String.valueOf(Integer.MAX_VALUE))
                        .param("size", "20"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(3, maxPage.path("total").asLong());
        assertEquals(0, maxPage.path("items").size());
        assertEquals(Integer.MAX_VALUE, maxPage.path("page").asInt());
        assertEquals(20, maxPage.path("size").asInt());
        assertTrue(maxPage.path("last").asBoolean());

        JsonNode secondPage = data(mvc.perform(get("/api/customers/" + empty + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "1").param("size", "2"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(3, secondPage.path("total").asLong());
        assertEquals(1, secondPage.path("items").size());
        assertEquals(1, secondPage.path("page").asInt());
        assertEquals(2, secondPage.path("size").asInt());
        assertTrue(secondPage.path("last").asBoolean());
        JsonNode firstPage = data(mvc.perform(get("/api/customers/" + empty + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .param("page", "0").param("size", "2"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(3, firstPage.path("total").asLong());
        assertEquals(2, firstPage.path("items").size());
        assertEquals("目标记录三", firstPage.path("items").get(0).path("content").asText());
        assertEquals("目标记录二", firstPage.path("items").get(1).path("content").asText());
        assertEquals("目标记录一", secondPage.path("items").get(0).path("content").asText());
        for (JsonNode item : firstPage.path("items")) {
            assertTrue(item.path("content").asText().startsWith("目标记录"));
            assertEquals(empty, item.path("customerId").asLong());
        }
        assertTrue(secondPage.path("items").get(0).path("content").asText()
                .startsWith("目标记录"));
    }

    @Test
    @DisplayName("新增对接记录：权限、失权、作者防伪、字段边界与成功回显")
    void createLiaisonContract() throws Exception {
        PermissionEvaluator.UserFact founder = users.create(Role.FOUNDER);
        PermissionEvaluator.UserFact employee = users.create(Role.EMPLOYEE);
        PermissionEvaluator.UserFact unrelated = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "新增记录客户");
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));

        // 成功回显：创始人创建，正文 trim，作者固定为认证操作者。
        String liaisonAt = "2026-12-01T10:20:30.123Z";
        JsonNode created = data(mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt + "\",\"content\":\"  第一条正文  \"}"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(Set.of("id", "customerId", "authorUserId", "authorName",
                "liaisonAt", "content", "status", "reviewerUserId", "reviewedAt"), propertyNames(created));
        assertEquals(customerId, created.path("customerId").asLong());
        assertEquals(founder.id(), created.path("authorUserId").asLong());
        assertEquals(authorName(founder.id()), created.path("authorName").asText());
        assertEquals(liaisonAt, created.path("liaisonAt").asText());
        assertEquals("第一条正文", created.path("content").asText());
        assertEquals("APPROVED", created.path("status").asText());
        assertEquals(founder.id(), created.path("reviewerUserId").asLong());
        assertFalse(created.path("reviewedAt").isNull());
        assertTrue(created.path("reviewComment").isMissingNode());
        assertTrue(created.path("id").asLong() > 0);

        // 作者防伪：请求体携带 authorUserId/id 被忽略，作者仍是关联员工本人。
        JsonNode authored = data(mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt
                                + "\",\"content\":\"员工记录\",\"authorUserId\":"
                                + founder.id() + ",\"id\":999999}"))
                .andExpect(status().isOk()).andReturn());
        assertEquals(employee.id(), authored.path("authorUserId").asLong());
        assertEquals(authorName(employee.id()), authored.path("authorName").asText());
        assertEquals("员工记录", authored.path("content").asText());
        assertEquals("PENDING", authored.path("status").asText());
        assertTrue(authored.path("reviewerUserId").isNull());
        assertTrue(authored.path("reviewedAt").isNull());
        assertTrue(authored.path("id").asLong() > 0);
        assertTrue(authored.path("id").asLong() != 999999);

        // 权限：无关系的员工即使能解析客户也不可新增。
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(unrelated))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt + "\",\"content\":\"越权\"}"))
                .andExpect(status().isForbidden());

        // 失权：撤销后即时拒绝。
        mvc.perform(delete("/api/customers/" + customerId + "/users/" + employee.id())
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk());
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(employee))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt + "\",\"content\":\"已失权\"}"))
                .andExpect(status().isForbidden());

        // 字段边界：liaisonAt 缺失、内容空、超 4000 码点、亚毫秒时刻均拒绝。
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"content\":\"缺时间\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("liaisonAt")));
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt + "\",\"content\":\"   \"}"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("content")));
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + liaisonAt + "\",\"content\":\""
                                + "x".repeat(4001) + "\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("content")));
        mvc.perform(post("/api/customers/" + customerId + "/liaisons")
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"2026-12-01T10:20:30.1234Z\",\"content\":\"亚毫秒\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(result -> assertTrue(propertyNames(
                        body(result).path("error").path("fields")).contains("body")));
    }

    @Test
    void createByNonFounderPendingAndHiddenFromOthers() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        var colleague = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "待审权限客户");
        grantLiaisonAccess(founder, customerId, author);
        grantLiaisonAccess(founder, customerId, colleague);

        JsonNode created = createPendingLiaison(author, customerId);
        long liaisonId = created.path("id").asLong();
        assertTrue(liaisonId > 0);
        assertEquals("PENDING", created.path("status").asText());
        assertTrue(created.path("reviewerUserId").isNull());
        assertTrue(created.path("reviewedAt").isNull());
        assertEquals(created, listFirstLiaison(founder, customerId));
        assertEquals(created, listFirstLiaison(author, customerId));
        JsonNode colleaguePage = data(mvc.perform(get("/api/customers/{id}/liaisons", customerId)
                        .header("Authorization", users.authorization(colleague)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(0, colleaguePage.path("total").asInt());
        assertEquals(0, colleaguePage.path("items").size());
        assertEquals(1, jdbc.queryForObject("select count(*) from business_audit_log"
                        + " where target_id=? and actor_user_id=? and action_code='CUSTOMER_LIAISON_CREATE' and success=true",
                Integer.class, customerId, author.id()));
    }

    @Test
    void singleReadLocateAndStatusVisibility() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        var colleague = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "单条读取客户");
        grantLiaisonAccess(founder, customerId, author);
        grantLiaisonAccess(founder, customerId, colleague);
        long liaisonId = createPendingLiaison(author, customerId).path("id").asLong();
        assertEquals(listFirstLiaison(founder, customerId), readLiaison(founder, customerId, liaisonId));
        assertEquals(listFirstLiaison(author, customerId), readLiaison(author, customerId, liaisonId));
        assertLiaisonMissing(colleague, customerId, liaisonId);

        JsonNode reviewed = data(mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review",
                                customerId, liaisonId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"REJECT\",\"reviewComment\":\"请补正\"}"))
                .andExpect(status().isOk()).andReturn());
        assertEquals("REJECTED", reviewed.path("status").asText());
        assertEquals(founder.id(), reviewed.path("reviewerUserId").asLong());
        assertEquals("请补正", reviewed.path("reviewComment").asText());
        assertEquals(listFirstLiaison(author, customerId), readLiaison(author, customerId, liaisonId));
        assertEquals(listFirstLiaison(founder, customerId), readLiaison(founder, customerId, liaisonId));
        assertLiaisonMissing(colleague, customerId, liaisonId);

        long secondId = createPendingLiaison(author, customerId).path("id").asLong();
        JsonNode approved = data(mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review",
                                customerId, secondId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"ACCEPT\"}"))
                .andExpect(status().isOk()).andReturn());
        assertEquals("APPROVED", approved.path("status").asText());
        assertEquals(approved, readLiaison(colleague, customerId, secondId));
        assertEquals(approved, listFirstLiaison(colleague, customerId));
    }

    @Test
    void singleReadUnauthorizedOrMissingNoLeak() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var unrelated = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "不可见单条客户");
        long liaisonId = insert(customerId, founder.id(), Instant.parse("2026-12-01T00:00:00Z"), "私密正文");
        JsonNode existing = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, liaisonId)
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn());
        JsonNode missing = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, Long.MAX_VALUE)
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn());
        assertEquals(existing.path("error"), missing.path("error"));
        assertTrue(existing.path("data").isNull());
        assertTrue(missing.path("data").isNull());
        assertFalse(json.writeValueAsString(existing).contains("私密正文"));
        assertLiaisonMissing(founder, customerId, Long.MAX_VALUE);
    }

    @Test
    void singleReadCrossCustomerLiaisonIdIsNotFound() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long visibleCustomer = createCustomer(founder, "可见路径客户");
        long otherCustomer = createCustomer(founder, "另一客户");
        grantLiaisonAccess(founder, visibleCustomer, employee);
        long liaisonId = insert(otherCustomer, founder.id(), Instant.parse("2026-12-01T00:00:00Z"), "另一客户正文");
        var before = jdbc.queryForMap("select * from liaison where id=?", liaisonId);
        Integer auditCount = jdbc.queryForObject("select count(*) from business_audit_log where target_id in (?,?)"
                + " and action_code like 'CUSTOMER_LIAISON_%'", Integer.class, visibleCustomer, otherCustomer);

        assertEquals(assertLiaisonMissing(employee, visibleCustomer, Long.MAX_VALUE).path("error"),
                assertLiaisonMissing(employee, visibleCustomer, liaisonId).path("error"));
        assertEquals(before, jdbc.queryForMap("select * from liaison where id=?", liaisonId));
        assertEquals(auditCount, jdbc.queryForObject("select count(*) from business_audit_log where target_id in (?,?)"
                + " and action_code like 'CUSTOMER_LIAISON_%'", Integer.class, visibleCustomer, otherCustomer));
        assertEquals("另一客户正文", readLiaison(founder, otherCustomer, liaisonId).path("content").asText());
    }

    @Test
    void reviewContract() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "审核契约客户");
        grantLiaisonAccess(founder, customerId, author);
        long liaisonId = createPendingLiaison(author, customerId).path("id").asLong();
        mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review", customerId, liaisonId)
                        .header("Authorization", users.authorization(author))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"ACCEPT\"}"))
                .andExpect(status().isForbidden());
        assertEquals("PENDING", readLiaison(author, customerId, liaisonId).path("status").asText());

        JsonNode approved = data(mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review",
                                customerId, liaisonId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"ACCEPT\",\"reviewComment\":\"  \"}"))
                .andExpect(status().isOk()).andReturn());
        assertEquals("APPROVED", approved.path("status").asText());
        assertEquals(founder.id(), approved.path("reviewerUserId").asLong());
        assertTrue(approved.path("reviewedAt").isTextual());
        assertTrue(approved.path("reviewComment").isMissingNode());
        assertEquals(0, jdbc.queryForObject("select count(*) from liaison where id=? and review_comment is not null",
                Integer.class, liaisonId));
        mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review", customerId, liaisonId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"REJECT\"}"))
                .andExpect(status().isConflict());
        assertEquals(approved, readLiaison(author, customerId, liaisonId));
    }

    private void grantLiaisonAccess(PermissionEvaluator.UserFact founder, long customerId,
                                    PermissionEvaluator.UserFact employee) {
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
    }

    private JsonNode createPendingLiaison(PermissionEvaluator.UserFact author, long customerId) throws Exception {
        return data(mvc.perform(post("/api/customers/{id}/liaisons", customerId)
                        .header("Authorization", users.authorization(author))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"2026-12-01T00:00:00Z\",\"content\":\"待审正文\"}"))
                .andExpect(status().isOk()).andReturn());
    }

    private JsonNode listFirstLiaison(PermissionEvaluator.UserFact reader, long customerId) throws Exception {
        return data(mvc.perform(get("/api/customers/{id}/liaisons", customerId)
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn()).path("items").get(0);
    }

    private JsonNode readLiaison(PermissionEvaluator.UserFact reader, long customerId, long liaisonId)
            throws Exception {
        return data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, liaisonId)
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn());
    }

    private JsonNode assertLiaisonMissing(PermissionEvaluator.UserFact reader, long customerId, long liaisonId)
            throws Exception {
        JsonNode response = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, liaisonId)
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isNotFound()).andReturn());
        assertEquals("NOT_FOUND", response.path("error").path("code").asText());
        assertTrue(response.path("data").isNull());
        assertFalse(json.writeValueAsString(response).contains("另一客户正文"));
        return response;
    }

    private JsonNode data(MvcResult result) {
        return body(result).path("data");
    }

    private JsonNode body(MvcResult result) {
        return json.readTree(result.getResponse().getContentAsByteArray());
    }

    private static Set<String> propertyNames(JsonNode node) {
        Set<String> names = new HashSet<>();
        node.propertyNames().forEach(names::add);
        return names;
    }

    private String authorName(long userId) {
        return jdbc.queryForObject("select real_name from app_user where user_id=?",
                String.class, userId);
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private long insert(long customerId, long authorUserId, Instant at, String content) {
        jdbc.update("insert into liaison(customer_id, author_user_id, liaison_at, content) "
                        + "values (?,?,?,?)",
                customerId, authorUserId, Timestamp.from(at), content);
        return jdbc.queryForObject(
                "select id from liaison where customer_id=? order by id desc limit 1",
                Long.class, customerId);
    }

    private record Row(long id, Instant at) {
    }
}
