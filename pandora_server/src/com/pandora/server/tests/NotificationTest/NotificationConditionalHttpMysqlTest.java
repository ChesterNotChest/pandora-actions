package com.pandora.server.tests.NotificationTest;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.OrganizationPersonnelService;
import com.pandora.server.services.TeamService;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import com.pandora.server.requests.CreateTeamRequest;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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
import jakarta.persistence.EntityManagerFactory;
import org.hibernate.SessionFactory;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 通知列表条件读取的真实 HTTP 合同：ETag 来自当前授权、可见关系、筛选、
 * total 与分页完成后的实际正文；未变化返回 304 无正文，内容/读态/处理态/
 * 可见范围变化返回 200 新正文；跨账号和认证失败不得复用旧 ETag。
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class NotificationConditionalHttpMysqlTest {

    @Autowired MockMvc http;
    @Autowired TaskService tasks;
    @Autowired OrganizationPersonnelService personnel;
    @Autowired TeamService teams;
    @Autowired PermissionService permissions;
    @Autowired ConditionalReadRevisions revisions;
    @Autowired org.springframework.transaction.PlatformTransactionManager transactions;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired EntityManagerFactory entityManagerFactory;

    @BeforeEach void enableDatabaseIdentities() { users.enableDatabaseIdentities(jdbc); }
    @AfterEach void cleanupDatabaseIdentities() { users.cleanupDatabase(); }

    private long task(long owner) {
        return tasks.create(owner, users.inDepartment(owner,
                TaskFixture.createRequest("conditional-notice-" + UUID.randomUUID(),
                        TaskFixture.at(1), TaskFixture.at(5)))).task().id();
    }

    private long request(long task) {
        return jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
    }

    private long revision(String scope) {
        return jdbc.queryForObject("select revision from conditional_read_revision where scope=?", Long.class, scope);
    }

    @Test
    @DisplayName("任务和通知真实写入同事务推进对应修订，重复标读不推进")
    void businessWritesAdvanceRevisions() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long beforeTask = revision("tasks");
        long beforeNotification = revision("notifications");
        long notification = request(task(owner.id()));
        assertEquals(beforeTask + 1, revision("tasks"));
        assertEquals(beforeNotification + 1, revision("notifications"));
        String auth = users.authorization(reviewer);
        http.perform(put("/api/notifications/" + notification + "/read").header("Authorization", auth))
                .andExpect(status().isOk());
        long afterRead = revision("notifications");
        assertEquals(beforeNotification + 2, afterRead);
        http.perform(put("/api/notifications/" + notification + "/read").header("Authorization", auth))
                .andExpect(status().isOk());
        assertEquals(afterRead, revision("notifications"));
    }

    @Test
    @DisplayName("人员状态变化递增授权修订，重复操作不递增")
    void personnelChangesAdvanceAuthorizationRevision() {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        long before = revision("authorization");
        personnel.disable(admin, employee.id());
        assertEquals(before + 1, revision("authorization"));
        personnel.disable(admin, employee.id());
        assertEquals(before + 1, revision("authorization"));
        personnel.restore(admin, employee.id());
        assertEquals(before + 2, revision("authorization"));
    }

    @Test
    void departmentLeaderAppointmentAdvancesAuthorizationOncePerChange() {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        Integer department = jdbc.queryForObject("select department_id from app_user where user_id=?", Integer.class, employee.id());
        long before = revision("authorization");
        personnel.appointDepartmentLeader(admin, department, employee.id());
        assertEquals(before + 1, revision("authorization"));
        personnel.appointDepartmentLeader(admin, department, employee.id());
        assertEquals(before + 1, revision("authorization"));
        personnel.clearDepartmentLeader(admin, department);
        assertEquals(before + 2, revision("authorization"));
    }

    @Test
    void teamAssignmentAdvancesAuthorizationOncePerChange() {
        var admin = users.create(Role.ADMIN);
        var employee = users.create(Role.EMPLOYEE);
        users.actAs(admin);
        Integer department = jdbc.queryForObject("select department_id from app_user where user_id=?", Integer.class, employee.id());
        var team = teams.createTeam(new CreateTeamRequest("test-team-" + UUID.randomUUID(), department));
        long before = revision("authorization");
        personnel.assignTeam(admin, employee.id(), team.teamId());
        assertEquals(before + 1, revision("authorization"));
        personnel.assignTeam(admin, employee.id(), team.teamId());
        assertEquals(before + 1, revision("authorization"));
        personnel.clearTeam(admin, employee.id());
        assertEquals(before + 2, revision("authorization"));
    }

    @Test
    void permissionConfigurationAdvancesAuthorizationAndRemainsIdempotent() {
        String entity = "stp:edit:cust";
        int existing = jdbc.queryForObject("select count(*) from role_permission where role_name='EMPLOYEE' and operation_name='edit' and resource_name='cust'", Integer.class);
        org.junit.jupiter.api.Assumptions.assumeTrue(existing == 0, "需要未配置该权限的隔离测试库");
        long before = revision("authorization");
        try {
            permissions.configure(Role.EMPLOYEE, entity);
            assertEquals(before + 1, revision("authorization"));
            permissions.configure(Role.EMPLOYEE, entity);
            assertTrue(revision("authorization") >= before + 1);
            assertEquals(1, jdbc.queryForObject("select count(*) from role_permission where role_name='EMPLOYEE' and permission_entity_name=?", Integer.class, entity));
        } finally {
            new org.springframework.transaction.support.TransactionTemplate(transactions).executeWithoutResult(status -> {
                int deleted = jdbc.update("delete from role_permission where role_name='EMPLOYEE' and permission_entity_name=?", entity);
                if (deleted > 0) revisions.mark(ConditionalReadRevisions.Scope.AUTHORIZATION);
            });
        }
    }

    private MvcResult page(String authorization, String ifNoneMatch) throws Exception {
        var request = get("/api/notifications?page=0&size=20");
        if (authorization != null) request.header("Authorization", authorization);
        if (ifNoneMatch != null) request.header("If-None-Match", ifNoneMatch);
        return http.perform(request).andReturn();
    }

    private static String etag(MvcResult result) {
        String etag = result.getResponse().getHeader("ETag");
        assertNotNull(etag, "2xx 通知分页必须返回 ETag");
        assertTrue(etag.startsWith("\"") && etag.endsWith("\""), "必须是强 ETag: " + etag);
        return etag;
    }

    private void assertRevalidated(MvcResult result, String etag) throws Exception {
        assertEquals(304, result.getResponse().getStatus());
        assertEquals(etag, result.getResponse().getHeader("ETag"));
        assertEquals("", result.getResponse().getContentAsString());
        assertTrue(result.getResponse().getHeader("Cache-Control").contains("private"));
        assertTrue(result.getResponse().getHeader("Cache-Control").contains("no-cache"));
        assertVary(result);
    }

    private static void assertVary(MvcResult result) {
        assertTrue(result.getResponse().getHeaders("Vary").stream()
                        .anyMatch(value -> value.toLowerCase().contains("authorization")),
                "Vary 必须包含 Authorization，实际：" + result.getResponse().getHeaders("Vary"));
    }

    @Test
    @DisplayName("同表示返回304无正文并复用Spring弱比较、列表与星号匹配")
    void sameRepresentationReturns304WithoutBodyAndRevalidates() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long notification = request(task(owner.id()));
        String auth = users.authorization(reviewer);

        var statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.setStatisticsEnabled(true);
        statistics.clear();
        MvcResult first = page(auth, null);
        assertEquals(200, first.getResponse().getStatus());
        assertEquals(1, first.getResponse().getContentAsString().split("\"id\":" + notification).length - 1,
                "真实正文应包含当前收件关系");
        assertTrue(first.getResponse().getHeader("Cache-Control").contains("private"));
        assertTrue(first.getResponse().getHeader("Cache-Control").contains("no-cache"));
        assertVary(first);
        String etag = etag(first);
        assertTrue(statistics.getQueryStatistics(NotificationRepository.INBOX_COUNT).getExecutionCount() > 0,
                "首次读取必须记录通知列表查询");
        statistics.clear();

        MvcResult exact = page(auth, etag);
        assertRevalidated(exact, etag);
        assertEquals(0, statistics.getQueryStatistics(NotificationRepository.INBOX_COUNT).getExecutionCount(),
                "稳定命中不得再次执行完整通知列表查询");

        MvcResult weakList = page(auth, "\"not-current\", W/" + etag);
        assertRevalidated(weakList, etag);

        MvcResult star = page(auth, "*");
        assertRevalidated(star, etag);

        MvcResult invalid = page(auth, "not-an-etag");
        assertEquals(200, invalid.getResponse().getStatus());
        assertEquals(etag(invalid), etag, "非法条件不匹配时仍返回当前表示");
        assertFalse(invalid.getResponse().getContentAsString().isEmpty());
    }

    @Test
    void newAndDeletedNotificationsUpdateTotalAndOrder() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long older = request(task(owner.id()));
        String auth = users.authorization(reviewer);
        MvcResult first = page(auth, null);
        assertEquals(1, jsonPathTotal(first));
        String firstEtag = etag(first);
        long newer = request(task(owner.id()));
        MvcResult added = page(auth, firstEtag);
        assertEquals(200, added.getResponse().getStatus());
        assertNotEquals(firstEtag, etag(added));
        assertEquals(2, jsonPathTotal(added));
        java.util.List<Number> ids = com.jayway.jsonpath.JsonPath.read(
                added.getResponse().getContentAsString(), "$.data.items[*].id");
        assertEquals(java.util.List.of(newer, older), ids.stream().map(Number::longValue).toList());
        http.perform(delete("/api/notifications/" + newer).header("Authorization", auth))
                .andExpect(status().isOk());
        MvcResult deleted = page(auth, etag(added));
        assertEquals(200, deleted.getResponse().getStatus());
        assertEquals(1, jsonPathTotal(deleted));
        java.util.List<Number> remaining = com.jayway.jsonpath.JsonPath.read(
                deleted.getResponse().getContentAsString(), "$.data.items[*].id");
        assertEquals(java.util.List.of(older), remaining.stream().map(Number::longValue).toList());
    }

    @Test
    void personalDeleteChangesTotalAndInvalidatesOldEtag() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long notification = request(task(owner.id()));
        String auth = users.authorization(reviewer);
        MvcResult first = page(auth, null);
        String before = etag(first);
        assertEquals(1, jsonPathTotal(first));
        http.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete(
                "/api/notifications/" + notification).header("Authorization", auth))
                .andExpect(status().isOk());
        MvcResult changed = page(auth, before);
        assertEquals(200, changed.getResponse().getStatus());
        assertNotEquals(before, etag(changed));
        assertEquals(0, jsonPathTotal(changed));
    }

    @Test
    void unrelatedTaskWriteRecomputesUnchangedNotificationRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        users.create(Role.FOUNDER);
        var other = users.create(Role.EMPLOYEE);
        String auth = users.authorization(owner);
        String before = etag(page(auth, null));
        var statistics = entityManagerFactory.unwrap(SessionFactory.class).getStatistics();
        statistics.setStatisticsEnabled(true);
        task(other.id());
        statistics.clear();
        MvcResult unchanged = page(auth, before);
        assertRevalidated(unchanged, before);
        assertTrue(statistics.getQueryStatistics(NotificationRepository.INBOX_COUNT).getExecutionCount() > 0,
                "无关任务写入后应重新计算通知表示");
    }

    @Test
    @DisplayName("本人已读状态变化返回200新ETag与新正文")
    void readStateChangeReturns200WithUpdatedRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long notification = request(task(owner.id()));
        String auth = users.authorization(reviewer);

        MvcResult first = page(auth, null);
        String beforeEtag = etag(first);
        String beforeBody = first.getResponse().getContentAsString();

        http.perform(put("/api/notifications/" + notification + "/read")
                        .header("Authorization", auth))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.readAt").exists());

        MvcResult changed = page(auth, beforeEtag);
        assertEquals(200, changed.getResponse().getStatus());
        String afterEtag = etag(changed);
        assertNotEquals(beforeEtag, afterEtag);
        String afterBody = changed.getResponse().getContentAsString();
        assertNotEquals(beforeBody, afterBody);
        assertTrue(afterBody.contains("\"readAt\""));
    }

    @Test
    @DisplayName("通知处理状态变化返回200新ETag与新正文")
    void processedStateChangeReturns200WithUpdatedRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long task = task(owner.id());
        request(task);
        String auth = users.authorization(reviewer);

        MvcResult first = page(auth, null);
        String beforeEtag = etag(first);
        String beforeBody = first.getResponse().getContentAsString();

        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT);

        MvcResult changed = page(auth, beforeEtag);
        assertEquals(200, changed.getResponse().getStatus());
        String afterEtag = etag(changed);
        assertNotEquals(beforeEtag, afterEtag);
        assertNotEquals(beforeBody, changed.getResponse().getContentAsString());
    }

    @Test
    @DisplayName("当前可见范围变化返回200新ETag且清除旧正文")
    void visibilityChangeReturns200WithNewRepresentation() throws Exception {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        var admin = users.create(Role.ADMIN);
        long task = task(owner.id());
        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT);
        String auth = users.authorization(owner);

        MvcResult first = page(auth, null);
        assertEquals(200, first.getResponse().getStatus());
        assertTrue(first.getResponse().getContentAsString().contains("\"total\":1"));
        String beforeEtag = etag(first);

        Integer department = jdbc.queryForObject("select department_id from task where id=?", Integer.class, task);
        personnel.archiveDepartment(admin, department);
        try {
            MvcResult changed = page(auth, beforeEtag);
            assertEquals(200, changed.getResponse().getStatus());
            assertNotEquals(beforeEtag, etag(changed));
            assertEquals(0, jsonPathTotal(changed));
            assertFalse(changed.getResponse().getContentAsString().contains("\"items\":[{"));
        } finally {
            jdbc.update("update department set status='ENABLED' "
                    + "where dept_id=(select department_id from task where id=?)", task);
        }
    }

    @Test
    @DisplayName("跨账号不复用旧ETag，认证失败优先于条件匹配")
    void accountIsolationAndAuthorizationPrecedeConditionalMatch() throws Exception {
        var reviewer = users.create(Role.FOUNDER);
        var ownerA = users.create(Role.EMPLOYEE);
        var ownerB = users.create(Role.EMPLOYEE);
        long taskA = task(ownerA.id());
        long taskB = task(ownerB.id());
        tasks.review(reviewer.id(), taskA, ReviewDecision.ACCEPT);
        tasks.review(reviewer.id(), taskB, ReviewDecision.ACCEPT);

        String authA = users.authorization(ownerA);
        String authB = users.authorization(ownerB);

        MvcResult a = page(authA, null);
        String etagA = etag(a);
        assertEquals(1, jsonPathTotal(a));

        MvcResult b = page(authB, etagA);
        assertEquals(200, b.getResponse().getStatus());
        String etagB = etag(b);
        assertNotEquals(etagA, etagB, "其他账号必须得到自己的表示而不是旧账号的304");

        MvcResult anonymous = page(null, etagA);
        assertEquals(401, anonymous.getResponse().getStatus());
        assertNull(anonymous.getResponse().getHeader("ETag"));
        assertNotEquals("", anonymous.getResponse().getContentAsString());

        users.remove(ownerA.id());
        MvcResult revoked = page(authA, etagA);
        assertEquals(401, revoked.getResponse().getStatus());
        assertNull(revoked.getResponse().getHeader("ETag"));
        assertNotEquals(304, revoked.getResponse().getStatus());
    }

    private static int jsonPathTotal(MvcResult result) throws Exception {
        String body = result.getResponse().getContentAsString();
        int at = body.indexOf("\"total\":");
        assertTrue(at >= 0, "分页正文必须包含 total: " + body);
        int start = at + "\"total\":".length();
        int end = start;
        while (end < body.length() && Character.isDigit(body.charAt(end))) end++;
        return Integer.parseInt(body.substring(start, end));
    }
}
