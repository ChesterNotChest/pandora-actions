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
import java.util.HashSet;
import java.util.Set;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@ActiveProfiles("test")
@AutoConfigureMockMvc
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
@Transactional
@Import(ModuleTestConfiguration.class)
public class CustomerLiaisonPositionHttpTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired JdbcTemplate jdbc;
    @Autowired ModuleTestConfiguration.TestUsers users;

    @Test
    @DisplayName("单条定位与状态可见")
    void singleVisibility() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        var colleague = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "单条定位可见性客户");
        grant(founder, customerId, author);
        grant(founder, customerId, colleague);

        long pendingId = createPending(author, customerId, "2026-12-10T00:00:00Z", "本人待审");
        long rejectedId = createPending(author, customerId, "2026-12-09T00:00:00Z", "本人拒绝");
        mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review", customerId, rejectedId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"REJECT\"}"))
                .andExpect(status().isOk());
        long approvedId = createPending(author, customerId, "2026-12-08T00:00:00Z", "已通过");
        mvc.perform(post("/api/customers/{id}/liaisons/{liaisonId}/review", customerId, approvedId)
                        .header("Authorization", users.authorization(founder))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"decision\":\"ACCEPT\"}"))
                .andExpect(status().isOk());

        JsonNode founderPending = read(founder, customerId, pendingId);
        JsonNode founderRejected = read(founder, customerId, rejectedId);
        JsonNode founderApproved = read(founder, customerId, approvedId);
        assertEquals("PENDING", founderPending.path("status").asText());
        assertEquals("REJECTED", founderRejected.path("status").asText());
        assertEquals("APPROVED", founderApproved.path("status").asText());
        assertEquals(listItem(founder, customerId, pendingId), founderPending);
        assertEquals(listItem(founder, customerId, rejectedId), founderRejected);
        assertEquals(listItem(founder, customerId, approvedId), founderApproved);

        assertEquals(listItem(author, customerId, pendingId), read(author, customerId, pendingId));
        assertEquals(listItem(author, customerId, rejectedId), read(author, customerId, rejectedId));
        assertEquals(listItem(colleague, customerId, approvedId), read(colleague, customerId, approvedId));

        assertMissing(colleague, customerId, pendingId);
        assertMissing(colleague, customerId, rejectedId);
        assertMissing(colleague, customerId, Long.MAX_VALUE);
        assertTrue(propertyNames(read(founder, customerId, approvedId)).containsAll(
                Set.of("id", "customerId", "authorUserId", "authorName", "liaisonAt",
                        "content", "status", "reviewerUserId", "reviewedAt")));
        assertFalse(propertyNames(read(founder, customerId, approvedId)).contains("positionPage"));
        assertFalse(propertyNames(read(founder, customerId, approvedId)).contains("positionIndex"));
        // positionSize 请求返回同一投影并附带位置字段（该项是最新，页内首条）。
        JsonNode withPosition = data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, pendingId)
                        .param("positionSize", "20")
                        .header("Authorization", users.authorization(author)))
                .andExpect(status().isOk()).andReturn());
        assertEquals("PENDING", withPosition.path("status").asText());
        assertEquals(0, withPosition.path("positionPage").asInt());
        assertEquals(0, withPosition.path("positionIndex").asInt());
    }

    @Test
    @DisplayName("越权或不存在不泄露")
    void deniedAndMissing() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var unrelated = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "越权与不存在客户");
        long liaisonId = insert(customerId, founder.id(), Instant.parse("2026-12-01T00:00:00Z"),
                "隐藏正文", "APPROVED");
        MvcResult deniedExisting = mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, liaisonId)
                        .param("positionSize", "20")
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn();
        MvcResult deniedMissing = mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, Long.MAX_VALUE)
                        .param("positionSize", "20")
                        .header("Authorization", users.authorization(unrelated)))
                .andExpect(status().isForbidden()).andReturn();
        JsonNode existing = body(deniedExisting);
        JsonNode missing = body(deniedMissing);
        assertEquals(existing.path("error"), missing.path("error"));
        assertTrue(existing.path("data").isNull());
        assertTrue(missing.path("data").isNull());
        assertFalse(json.writeValueAsString(existing).contains("隐藏正文"));
        assertFalse(json.writeValueAsString(missing).contains("隐藏正文"));
        assertFalse(json.writeValueAsString(existing).contains("positionPage"));

        JsonNode founderMissing = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, Long.MAX_VALUE)
                        .param("positionSize", "20")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isNotFound()).andReturn());
        assertEquals("NOT_FOUND", founderMissing.path("error").path("code").asText());
        assertTrue(founderMissing.path("data").isNull());
        assertFalse(json.writeValueAsString(founderMissing).contains("positionIndex"));
        assertMissing(founder, customerId, Long.MAX_VALUE);
    }

    @Test
    @DisplayName("跨客户记录标识按不存在处理")
    void wrongCustomer() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long visibleCustomer = createCustomer(founder, "可见客户A");
        long otherCustomer = createCustomer(founder, "其他客户B");
        grant(founder, visibleCustomer, employee);
        long liaisonId = insert(otherCustomer, founder.id(), Instant.parse("2026-12-01T00:00:00Z"),
                "客户B的私密正文", "APPROVED");
        var beforeLiaison = jdbc.queryForMap("select * from liaison where id=?", liaisonId);
        Integer beforeAudit = jdbc.queryForObject("select count(*) from business_audit_log where target_id in (?,?)"
                + " and action_code like 'CUSTOMER_LIAISON_%'", Integer.class, visibleCustomer, otherCustomer);
        Integer beforeGrants = jdbc.queryForObject("select count(*) from customer_user where customer_id in (?,?)",
                Integer.class, visibleCustomer, otherCustomer);

        JsonNode wrong = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                visibleCustomer, liaisonId)
                        .param("positionSize", "20")
                        .header("Authorization", users.authorization(employee)))
                .andExpect(status().isNotFound()).andReturn());
        assertEquals("NOT_FOUND", wrong.path("error").path("code").asText());
        assertTrue(wrong.path("data").isNull());
        String text = json.writeValueAsString(wrong);
        assertFalse(text.contains(String.valueOf(liaisonId)));
        assertFalse(text.contains("客户B的私密正文"));
        assertFalse(text.contains("authorName"));
        assertFalse(text.contains("positionPage"));
        assertEquals(beforeLiaison, jdbc.queryForMap("select * from liaison where id=?", liaisonId));
        assertEquals(beforeAudit, jdbc.queryForObject(
                "select count(*) from business_audit_log where target_id in (?,?)"
                        + " and action_code like 'CUSTOMER_LIAISON_%'", Integer.class,
                visibleCustomer, otherCustomer));
        assertEquals(beforeGrants, jdbc.queryForObject(
                "select count(*) from customer_user where customer_id in (?,?)",
                Integer.class, visibleCustomer, otherCustomer));
        // 同一记录在该客户 B 路径下由其有权查看者读取仍成功。
        JsonNode onOwner = data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                otherCustomer, liaisonId)
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals("客户B的私密正文", onOwner.path("content").asText());
    }

    @Test
    @DisplayName("可见位置与分页一致")
    void visibleRankMatchesPage() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        var colleague = users.create(Role.EMPLOYEE);
        var otherAuthor = users.create(Role.EMPLOYEE);
        long customerId = createCustomer(founder, "位置与分页客户");
        grant(founder, customerId, author);
        grant(founder, customerId, colleague);

        Instant targetAt = Instant.parse("2026-12-15T00:00:00.000Z");
        long targetId = insert(customerId, author.id(), targetAt, "目标记录", "APPROVED");
        // 两条与目标同一时刻但 id 更大的可见记录，按 id DESC 排在目标之前。
        insert(customerId, author.id(), targetAt, "同时间较大id-1", "APPROVED");
        insert(customerId, author.id(), targetAt, "同时间较大id-2", "APPROVED");
        // 39 条时间更新的可见记录，共 41 条可见前序。
        for (int i = 0; i < 39; i++) {
            insert(customerId, author.id(), targetAt.plusSeconds(60L + i), "更新记录-" + i, "APPROVED");
        }
        // 5 条他人待审隐藏项：对作者/同事不可见，对创始人可见，不应计入其排名。
        for (int i = 0; i < 5; i++) {
            insert(customerId, otherAuthor.id(), targetAt.plusSeconds(120L + i),
                    "隐藏待审-" + i, "PENDING");
        }
        // 目标之后的旧记录，包含首尾边界。
        insert(customerId, author.id(), targetAt.minusSeconds(10), "旧记录-1", "APPROVED");
        insert(customerId, author.id(), targetAt.minusSeconds(20), "旧记录-2", "APPROVED");
        insert(customerId, author.id(), targetAt.minusSeconds(30), "最旧记录", "APPROVED");

        var targetBefore = jdbc.queryForMap("select * from liaison where id=?", targetId);
        assertPosition(author, customerId, targetId, 2, 1, 20);
        assertPosition(colleague, customerId, targetId, 2, 1, 20);
        assertPosition(founder, customerId, targetId, 2, 6, 20);
        assertPosition(author, customerId, targetId, 0, 41, 100);

        // 首尾边界与真实列表页顺序一致。
        long newestId = jdbc.queryForObject("select id from liaison where customer_id=? "
                + "and status='APPROVED' order by liaison_at desc, id desc limit 1",
                Long.class, customerId);
        long oldestId = jdbc.queryForObject("select id from liaison where customer_id=? "
                + "and status='APPROVED' order by liaison_at asc, id asc limit 1",
                Long.class, customerId);
        assertPosition(author, customerId, newestId, 0, 0, 20);
        assertPosition(author, customerId, oldestId, 2, 4, 20);
        assertPosition(founder, customerId, oldestId, 2, 9, 20);
        // 隐藏项不参与作者排名；目标对隐藏记录作者不可见时保持单条错误且不返回位置。
        var hiddenId = jdbc.queryForObject("select id from liaison where customer_id=? "
                + "and status='PENDING' order by id limit 1", Long.class, customerId);
        JsonNode hiddenDenied = assertMissing(author, customerId, hiddenId);
        assertFalse(hiddenDenied.path("error").has("positionPage"));
        assertEquals(targetBefore, jdbc.queryForMap("select * from liaison where id=?", targetId));
    }

    @Test
    @DisplayName("定位参数与旧客户端")
    void sizeContract() throws Exception {
        var founder = users.create(Role.FOUNDER);
        long customerId = createCustomer(founder, "定位参数客户");
        long firstId = insert(customerId, founder.id(), Instant.parse("2026-12-02T00:00:00Z"),
                "较新记录", "APPROVED");
        long targetId = insert(customerId, founder.id(), Instant.parse("2026-12-01T00:00:00Z"),
                "目标记录", "APPROVED");
        JsonNode omitted = read(founder, customerId, targetId);
        assertFalse(propertyNames(omitted).contains("positionPage"));
        assertFalse(propertyNames(omitted).contains("positionIndex"));
        assertEquals("目标记录", omitted.path("content").asText());

        JsonNode sizeOne = data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, targetId)
                        .param("positionSize", "1")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(1, sizeOne.path("positionPage").asInt());
        assertEquals(0, sizeOne.path("positionIndex").asInt());
        JsonNode sizeHundred = data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, firstId)
                        .param("positionSize", "100")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(0, sizeHundred.path("positionPage").asInt());
        assertEquals(0, sizeHundred.path("positionIndex").asInt());

        for (String invalid : new String[]{"0", "101", "abc", "-1"}) {
            JsonNode response = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                    customerId, targetId)
                            .param("positionSize", invalid)
                            .header("Authorization", users.authorization(founder)))
                    .andExpect(status().isBadRequest()).andReturn());
            assertEquals("VALIDATION_FAILED", response.path("error").path("code").asText(), invalid);
            assertTrue(response.path("error").path("fields").has("positionSize"), invalid);
            assertTrue(response.path("data").isNull(), invalid);
        }
    }

    private void assertPosition(PermissionEvaluator.UserFact reader, long customerId,
                                long liaisonId, int expectedPage, int expectedIndex,
                                int positionSize) throws Exception {
        JsonNode item = data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, liaisonId)
                        .param("positionSize", String.valueOf(positionSize))
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn());
        assertEquals(expectedPage, item.path("positionPage").asInt());
        assertEquals(expectedIndex, item.path("positionIndex").asInt());
        JsonNode page = data(mvc.perform(get("/api/customers/{id}/liaisons", customerId)
                        .param("page", String.valueOf(expectedPage))
                        .param("size", String.valueOf(positionSize))
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn());
        JsonNode items = page.path("items");
        assertTrue(expectedIndex < items.size(), "index out of page");
        assertEquals(liaisonId, items.get(expectedIndex).path("id").asLong());
        assertEquals(item.path("id").asLong(), items.get(expectedIndex).path("id").asLong());
        assertEquals(item.path("content").asText(), items.get(expectedIndex).path("content").asText());
    }

    private void grant(PermissionEvaluator.UserFact founder, long customerId,
                       PermissionEvaluator.UserFact employee) {
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
    }

    private long createCustomer(PermissionEvaluator.UserFact founder, String name) {
        return ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                name, "ENTERPRISE", null, null, null, null)).get("id")).longValue();
    }

    private long createPending(PermissionEvaluator.UserFact author, long customerId,
                               String at, String content) throws Exception {
        return data(mvc.perform(post("/api/customers/{id}/liaisons", customerId)
                        .header("Authorization", users.authorization(author))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"liaisonAt\":\"" + at + "\",\"content\":\"" + content + "\"}"))
                .andExpect(status().isOk()).andReturn()).path("id").asLong();
    }

    private long insert(long customerId, long authorUserId, Instant at, String content,
                        String status) {
        jdbc.update("insert into liaison(customer_id, author_user_id, liaison_at, content, status) "
                        + "values (?,?,?,?,?)",
                customerId, authorUserId, Timestamp.from(at), content, status);
        return jdbc.queryForObject(
                "select id from liaison where customer_id=? order by id desc limit 1",
                Long.class, customerId);
    }

    private JsonNode read(PermissionEvaluator.UserFact reader, long customerId, long liaisonId)
            throws Exception {
        return data(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}", customerId, liaisonId)
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn());
    }

    private JsonNode listItem(PermissionEvaluator.UserFact reader, long customerId, long liaisonId)
            throws Exception {
        JsonNode page = data(mvc.perform(get("/api/customers/{id}/liaisons", customerId)
                        .param("page", "0").param("size", "100")
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isOk()).andReturn());
        for (JsonNode item : page.path("items")) {
            if (item.path("id").asLong() == liaisonId) return item;
        }
        throw new AssertionError("liaison " + liaisonId + " missing from visible list");
    }

    private JsonNode assertMissing(PermissionEvaluator.UserFact reader, long customerId,
                                   long liaisonId) throws Exception {
        JsonNode response = body(mvc.perform(get("/api/customers/{id}/liaisons/{liaisonId}",
                                customerId, liaisonId)
                        .header("Authorization", users.authorization(reader)))
                .andExpect(status().isNotFound()).andReturn());
        assertEquals("NOT_FOUND", response.path("error").path("code").asText());
        assertTrue(response.path("data").isNull());
        return response;
    }

    private JsonNode data(MvcResult result) {
        return body(result).path("data");
    }

    private JsonNode body(MvcResult result) {
        try {
            return json.readTree(result.getResponse().getContentAsByteArray());
        } catch (Exception ex) {
            throw new AssertionError(ex);
        }
    }

    private static Set<String> propertyNames(JsonNode node) {
        Set<String> names = new HashSet<>();
        node.propertyNames().forEach(names::add);
        return names;
    }
}
