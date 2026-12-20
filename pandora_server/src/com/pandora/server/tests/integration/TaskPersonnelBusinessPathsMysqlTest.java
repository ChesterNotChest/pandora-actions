package com.pandora.server.tests.integration;
import com.pandora.server.tests.UserTest.TestIdCards;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import com.pandora.server.tests.shared.TestDatabaseFixtures;



import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestInstance;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.nio.charset.StandardCharsets;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 真实会话、真实 HTTP、真实 MySQL 的人员—组织—任务基础业务路径。
 *
 * <p>本类不导入 {@code ModuleTestConfiguration}，也不替换认证、组织、审核、
 * 顺延、版本或通知端口：root 管理员与创始人只做一次性身份引导，其余部门、团队、
 * 人员、任务、任免、离职、审核和通知全部经真实 HTTP 业务入口完成。
 * SQL 只用于补充持久化断言与清理本类随机后缀 fixture。
 *
 * <p>第一批覆盖“创建待审 → 离职 / 跨部门 / 同部门换组 / 出组 / 回池 / 任免审核人”
 * 的完整业务链；一条用例可以同时对应多个 SPEC Scenario，不把同一链拆成工具函数单测。
 */
@SpringBootTest(properties = {
        "spring.config.import=",
        "pandora.ai.base-url=",
        "pandora.ai.api-key=",
        "pandora.ai.model="
})
@AutoConfigureMockMvc
@ActiveProfiles("test")
@TestInstance(TestInstance.Lifecycle.PER_CLASS)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class TaskPersonnelBusinessPathsMysqlTest {

    private static final String ROOT_USERNAME = "root";
    private static final String FOUNDER_USERNAME = "bp_path_founder";
    private static final String TASK_PREFIX = "BP-";

    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test_business_paths");
        if (!name.startsWith("pandora_test")) {
            throw new IllegalStateException("Requires an isolated test database");
        }
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "57504");
        properties.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true"
                + "&sslMode=DISABLED&allowPublicKeyRetrieval=true");
        properties.add("spring.datasource.username", () -> System.getenv().getOrDefault("DB_USER", "root"));
        properties.add("spring.datasource.password", () -> System.getenv().getOrDefault("DB_PASSWORD", ""));
    }

    @Autowired protected MockMvc mvc;
    @Autowired protected ObjectMapper json;
    @Autowired protected JdbcTemplate jdbc;
    @Autowired UserRepository users;
    @Autowired protected PlatformTransactionManager transactions;
    @Autowired com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort repair;
    @Autowired com.pandora.server.repositories.UserDepartmentRepository.OrganizationWriteGuardRepository organizationGuard;
    @MockitoBean EmployeeContractAttachments attachments;

    @BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    private long rootId;
    private long founderId;
    private String rootPassword;
    private String founderPassword;
    protected String admin;
    private String founder;
    private String suffix;
    private final Map<Long, String> tokens = new LinkedHashMap<>();
    private List<Long> previousFounders = List.of();

    @BeforeAll
    void bootstrapIdentities() throws Exception {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        rootPassword = randomPassword();
        founderPassword = randomPassword();
        rootId = ensureIdentity(ROOT_USERNAME, "系统管理员", Position.ADMIN, rootPassword);
        founderId = ensureIdentity(FOUNDER_USERNAME, "创始人", Position.FOUNDER, founderPassword);
        // 全套测试共用隔离库；其他夹具留下的创始人不能抢占本类的唯一审核人兜底。
        previousFounders = jdbc.queryForList(
                "select user_id from app_user where position_name='创始人' and user_id<>?",
                Long.class, founderId);
        for (long id : previousFounders) {
            jdbc.update("update app_user set position_name='员工' where user_id=?", id);
        }
        admin = "Bearer " + loginAdmin(ROOT_USERNAME, rootPassword);
        founder = "Bearer " + loginField(FOUNDER_USERNAME, founderPassword);
        assertThat(rootId).isPositive();
        assertThat(founderId).isPositive();
    }

    @AfterAll
    void removeBootstrapSessions() {
        if (rootId > 0) jdbc.update("delete from auth_session where user_id=?", rootId);
        if (founderId > 0) jdbc.update("delete from auth_session where user_id=?", founderId);
        for (long id : previousFounders) {
            jdbc.update("update app_user set position_name='创始人' where user_id=?", id);
        }
    }

    @AfterEach
    void removeOwnedFixtures() {
        if (suffix == null) return;
        String userPattern = "bp_" + suffix + "_%";
        String orgPattern = "BP-" + suffix + "-%";
        String taskPattern = TASK_PREFIX + suffix + "-%";
        List<Long> userIds = jdbc.queryForList(
                "select user_id from app_user where username like ?", Long.class, userPattern);
        List<Long> taskIds = jdbc.queryForList(
                "select id from task where name like ?", Long.class, taskPattern);
        List<Integer> deptIds = jdbc.queryForList(
                "select dept_id from department where dept_name like ?", Integer.class, orgPattern);

        if (!taskIds.isEmpty()) {
            String taskPlaceholders = placeholders(taskIds.size());
            jdbc.update("delete from notification_user where notification_id in "
                    + "(select id from notification where target_type='TASK' and target_id in ("
                    + taskPlaceholders + "))", taskIds.toArray());
            jdbc.update("delete from notification where target_type='TASK' and target_id in ("
                    + taskPlaceholders + ")", taskIds.toArray());
            jdbc.update("delete from task_handover_request where task_id in (" + taskPlaceholders + ")", taskIds.toArray());
            jdbc.update("delete from task_user where task_id in (" + taskPlaceholders + ")", taskIds.toArray());
            jdbc.update("delete from task_version where task_id in (" + taskPlaceholders + ")", taskIds.toArray());
            jdbc.update("delete from comment where target_type='TASK' and target_id in ("
                    + taskPlaceholders + ")", taskIds.toArray());
            jdbc.update("delete from task where id in (" + taskPlaceholders + ")", taskIds.toArray());
        }
        if (!userIds.isEmpty()) {
            String userPlaceholders = placeholders(userIds.size());
            jdbc.update("delete from notification_user where user_id in (" + userPlaceholders + ")", userIds.toArray());
            jdbc.update("delete from task_user where user_id in (" + userPlaceholders + ")", userIds.toArray());
            jdbc.update("delete from auth_session where user_id in (" + userPlaceholders + ")", userIds.toArray());
            jdbc.update("update app_user set department_id=null, team_id=null where user_id in ("
                    + userPlaceholders + ")", userIds.toArray());
        }
        jdbc.update("delete from team where team_name like ?", orgPattern);
        jdbc.update("delete from department where dept_name like ?", orgPattern);
        if (!userIds.isEmpty()) {
            jdbc.update("delete from employee_contract where user_id in ("
                    + placeholders(userIds.size()) + ")", userIds.toArray());
            jdbc.update("delete from app_user where user_id in (" + placeholders(userIds.size()) + ")",
                    userIds.toArray());
        }
        if (!taskIds.isEmpty()) {
            jdbc.update("delete from business_audit_log where target_type='TASK' and target_id in ("
                    + placeholders(taskIds.size()) + ")", taskIds.toArray());
        }
        if (!deptIds.isEmpty()) {
            jdbc.update("delete from business_audit_log where target_type='DEPARTMENT' and target_id in ("
                    + placeholders(deptIds.size()) + ")", deptIds.toArray());
        }
    }

    // ── 第一批：创建待审、离职、跨部门、换组、出组、回池、任免审核人 ──

    @Test
    @DisplayName("MySQL：创建责任与离职并发不能同时成功")
    void concurrentCreationAndDepartureCannotLeaveInvalidResponsibility() throws Exception {
        beginTest();
        World w = world(true);
        String employeeToken = token(w.employee());
        Map<String, Object> body = Map.of("name", taskName("create-depart-race"),
                "detail", "并发", "startTime", "2026-12-01T09:00:00+08:00",
                "endTime", "2026-12-02T18:00:00+08:00", "assigneeUserIds", List.of(w.employee().id()));
        var start = new java.util.concurrent.CountDownLatch(1);
        var pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            var create = pool.submit(() -> {
                start.await();
                return mvc.perform(post("/api/tasks").header("Authorization", employeeToken)
                        .contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body)))
                        .andReturn().getResponse().getStatus();
            });
            var depart = pool.submit(() -> {
                start.await();
                return mvc.perform(post("/api/users/" + w.employee().id() + "/disable")
                        .header("Authorization", admin)).andReturn().getResponse().getStatus();
            });
            start.countDown();
            int created = create.get(30, java.util.concurrent.TimeUnit.SECONDS);
            int departed = depart.get(30, java.util.concurrent.TimeUnit.SECONDS);
            assertThat(created >= 200 && created < 300 && departed >= 200 && departed < 300).isFalse();
            assertThat((created >= 200 && created < 300) || (departed >= 200 && departed < 300)).isTrue();
            long illegal = jdbc.queryForObject("SELECT COUNT(*) FROM task t JOIN app_user u ON u.user_id=t.responsible_user_id "
                    + "WHERE u.user_id=? AND u.status='DISABLED' AND t.status<>'CLOSED'", Long.class, w.employee().id());
            assertThat(illegal).isZero();
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    @DisplayName("MySQL：交接批准与离职并发保持责任和人员状态一致")
    void concurrentHandoverApprovalAndDeparture() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "handover-depart-race", List.of(w.employee().id()));
        approveTaskForHandover(w, taskId);
        String path = "/api/tasks/" + taskId + "/handover-requests";
        JsonNode submitted = ok(post(path).header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "race-" + suffix));
        long id = submitted.path("handoverRequest").path("id").asLong();
        long beforeVersions = jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId);
        String reviewerToken = token(w.lead());
        var start = new java.util.concurrent.CountDownLatch(1);
        var pool = java.util.concurrent.Executors.newFixedThreadPool(2);
        try {
            var approval = pool.submit(() -> {
                start.await();
                return mvc.perform(post(path + "/" + id + "/review").header("Authorization", reviewerToken)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"decision\":\"ACCEPT\"}"))
                        .andReturn().getResponse().getStatus();
            });
            var departure = pool.submit(() -> {
                start.await();
                return mvc.perform(post("/api/users/" + w.employee().id() + "/disable")
                        .header("Authorization", admin)).andReturn().getResponse().getStatus();
            });
            start.countDown();
            assertThat(approval.get(30, java.util.concurrent.TimeUnit.SECONDS)).isEqualTo(200);
            assertThat(departure.get(30, java.util.concurrent.TimeUnit.SECONDS)).isIn(200, 409);
            assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.head().id());
            assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId)).isEqualTo(beforeVersions + 1);
            assertThat(jdbc.queryForObject("select status from task_handover_request where id=?", String.class, id)).isEqualTo("APPROVED");
        } finally {
            pool.shutdownNow();
        }
    }
    @Test
    @DisplayName("MySQL：驳回交接保持负责人并拦截离职，通过后才允许离职")
    void handoverReviewGatesDeparture() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "handover-gates-departure", List.of(w.employee().id()));
        approveTaskForHandover(w, taskId);
        long initialVersions = jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId);
        long initialRevision = notificationRevision(taskId);
        String path = "/api/tasks/" + taskId + "/handover-requests";
        JsonNode first = ok(post(path).header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "first-" + suffix));
        long firstId = first.path("handoverRequest").path("id").asLong();
        assertThat(firstId).isPositive();
        assertThat(notificationRevision(taskId)).isEqualTo(initialRevision);
        long eventId = findNotificationId(taskId, w.lead(), "TASK_HANDOVER_REQUESTED");
        assertThat(notificationDetail(eventId, w.lead()).path("canProcess").asBoolean()).isTrue();
        assertThat(first.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        JsonNode blocked = exchange(post("/api/users/" + w.employee().id() + "/disable"), admin, null, 409);
        assertThat(blocked.path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        JsonNode badSource = exchange(post(path + "/" + firstId + "/review"), token(w.lead()),
                Map.of("decision", "ACCEPT", "requestNotificationId", eventId + 999999), 409);
        assertThat(badSource.path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(jdbc.queryForObject("select status from task_handover_request where id=?", String.class, firstId)).isEqualTo("PENDING");        JsonNode rejected = ok(post(path + "/" + firstId + "/review").header("Authorization", token(w.lead())),
                Map.of("decision", "REJECT"));
        assertThat(rejected.path("handoverRequest").isNull()).isTrue();
        assertThat(notificationRevision(taskId)).isEqualTo(initialRevision);
        ok(post(path + "/" + firstId + "/review").header("Authorization", token(w.lead())),
                Map.of("decision", "REJECT", "requestNotificationId", eventId));
        assertThat(exchange(post(path + "/" + firstId + "/review"), token(w.lead()),
                Map.of("decision", "REJECT", "requestNotificationId", eventId + 999999), 409)
                .path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId)).isEqualTo(initialVersions);
        assertThat(pageContainsNotification(w.lead(), eventId)).isFalse();
        assertThat(rejected.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(exchange(post("/api/users/" + w.employee().id() + "/disable"), admin, null, 409)
                .path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        JsonNode second = ok(post(path).header("Authorization", token(w.employee())),
                Map.of("targetResponsibleUserId", w.head().id(), "idempotencyKey", "second-" + suffix));
        long secondId = second.path("handoverRequest").path("id").asLong();
        JsonNode approved = ok(post(path + "/" + secondId + "/review").header("Authorization", token(w.lead())),
                Map.of("decision", "ACCEPT"));
        assertThat(approved.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(approved.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(jdbc.queryForObject("select count(*) from task_version where task_id=?", Long.class, taskId)).isEqualTo(initialVersions + 1);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code=?", Long.class, taskId, "TASK_HANDOVER_REQUEST")).isEqualTo(2);
        assertThat(jdbc.queryForObject("select count(*) from business_audit_log where target_id=? and action_code=?", Long.class, taskId, "TASK_HANDOVER_REVIEW")).isEqualTo(5);
        disable(w.employee());
        assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.head().id());
    }
    @Test
    @DisplayName("员工创建即待审后立即离职：负责人顺延原部门老总，同一审核请求转创始人，不自动通过且只追加一条顺延版本")
    void pendingCreatorImmediateDepartureKeepsSameRequestAndFounderReviews() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "immediate-depart", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);

        JsonNode pending = taskDetail(taskId, admin);
        assertThat(pending.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(pending.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(pending.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(pending.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(taskDetail(taskId, w.lead()).path("reviewEligible").asBoolean()).isTrue();

        legacyDepartureAfterBlocked(w.employee());
        JsonNode succeeded = taskDetail(taskId, admin);
        assertThat(succeeded.path("responsibleUserId").asLong())
                .as("待审任务在员工离职时立即顺延原部门老总")
                .isEqualTo(w.head().id());
        assertThat(succeeded.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(succeeded.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(succeeded.path("status").asText())
                .as("离职顺延不得自动通过原待审任务")
                .isEqualTo("PENDING_REVIEW");
        assertThat(succeeded.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);

        assertForbidden(attemptTaskDetail(taskId, w.lead()));
        assertForbidden(attemptReview(taskId, w.lead(), "ACCEPT"));
        assertThat(taskDetail(taskId, founder).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, founder)).isEqualTo(request);
        JsonNode advanced = review(taskId, founder, "ACCEPT");
        assertThat(advanced.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(advanced.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(advanced.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(advanced.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
    }

    @Test
    @DisplayName("员工创建待审任务后团队长审核，再离职时负责人顺延部门老总、开放验收请求改由创始人审核并完成")
    void pendingCreatorDepartureSucceedsToDepartmentHeadAndFounderCompletes() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "pending-then-depart",
                List.of(w.employee().id(), w.head().id()));

        JsonNode pending = taskDetail(taskId, admin);
        assertThat(pending.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(pending.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(pending.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(pending.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(taskDetail(taskId, w.lead()).path("reviewEligible").asBoolean()).isTrue();

        long reviewRequest = findRequestId(taskId, w.lead());
        assertThat(activeRequestId(taskId)).isEqualTo(reviewRequest);
        assertThat(review(taskId, w.lead(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");

        JsonNode closing = terminate(taskId, w.employee());
        assertThat(closing.path("status").asText()).isEqualTo("TO_BE_CLOSED");
        assertThat(closing.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(closing.path("departmentId").asInt()).isEqualTo(w.deptId());
        long closeRequest = findRequestId(taskId, w.lead());
        assertThat(closeRequest).isNotEqualTo(reviewRequest);
        assertThat(activeRequestId(taskId)).isEqualTo(closeRequest);
        long revisionBeforeDeparture = notificationRevision(taskId);

        String oldEmployee = token(w.employee());
        legacyDepartureAfterBlocked(w.employee());
        assertThat(exchange(get("/api/profile"), oldEmployee, null, 401)
                .path("error").path("code").asText()).isEqualTo("UNAUTHENTICATED");

        JsonNode succeeded = taskDetail(taskId, admin);
        assertThat(succeeded.path("responsibleUserId").asLong())
                .as("员工离职后由任务所属部门老总接任")
                .isEqualTo(w.head().id());
        assertThat(succeeded.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(succeeded.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(succeeded.path("status").asText())
                .as("负责人顺延不改生命周期状态")
                .isEqualTo("TO_BE_CLOSED");
        assertThat(succeeded.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(closeRequest);
        assertThat(notificationRevision(taskId)).isEqualTo(revisionBeforeDeparture);

        assertForbidden(attemptReview(taskId, w.head(), "ACCEPT"));
        JsonNode founderView = taskDetail(taskId, founder);
        assertThat(founderView.path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(closeRequest, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, founder)).isEqualTo(closeRequest);
        JsonNode closed = review(taskId, founder, "ACCEPT");
        assertThat(closed.path("status").asText()).isEqualTo("CLOSED");
        assertThat(closed.path("completedTime").isNull()).isFalse();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
    }

    @Test
    @DisplayName("员工跨部门调出后原任务仍固定原部门，负责人顺延原部门老总，旧团队长失权且只追加一条顺延版本")
    void crossDepartmentMoveSucceedsTaskToOriginalDepartmentHead() throws Exception {
        beginTest();
        World w = world(true);
        Person headB = createDepartmentHead("headB");
        long taskId = createTask(w.employee(), "cross-department", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);
        assertThat(taskDetail(taskId, w.lead()).path("reviewEligible").asBoolean()).isTrue();

        legacyMoveAfterBlocked(w.employee(), headB.departmentId());
        JsonNode succeeded = taskDetail(taskId, admin);
        assertThat(succeeded.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(succeeded.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(succeeded.path("departmentId").asInt())
                .as("任务固定原部门，不因负责人调出而改部门")
                .isEqualTo(w.deptId());
        assertThat(succeeded.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);

        assertForbidden(attemptTaskDetail(taskId, w.lead()));
        assertForbidden(attemptReview(taskId, w.lead(), "ACCEPT"));
        assertForbidden(attemptEdit(taskId, w.employee(), "跨部门后仍编辑原任务"));
        assertThat(taskDetail(taskId, founder).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("同部门换团队时负责人与固定部门不变，旧审核人失权新团队长收到同一开放请求并可审核，历史结果与评论收件不重建")
    void sameDepartmentTeamChangeKeepsResponsibleAndHistoryRecipients() throws Exception {
        beginTest();
        World w = world(true);
        Person lead2 = createTeamLead(w.deptId(), "lead2");
        long team2 = createTeam("team2", w.deptId());
        appointTeamLeader(team2, lead2);

        long taskId = createTask(w.employee(), "same-department-team-change",
                List.of(w.employee().id(), w.head().id()));
        long firstRequest = findRequestId(taskId, w.lead());
        assertThat(review(taskId, w.lead(), "REJECT").path("status").asText()).isEqualTo("REJECTED");
        long resultEvent = findNotificationId(taskId, w.head(), "TASK_REVIEW_REJECTED");
        List<Long> resultRecipients = notificationRecipients(resultEvent);
        assertThat(resultRecipients).contains(w.head().id());

        assertThat(resubmit(taskId, w.employee(), "换组前重新提交").path("task").path("status").asText())
                .isEqualTo("PENDING_REVIEW");
        long openRequest = findRequestId(taskId, w.lead());
        assertThat(openRequest).isNotEqualTo(firstRequest);
        long revisionBeforeMove = notificationRevision(taskId);
        assertThat(comment(taskId, w.employee(), "换组前历史评论").path("commentId").asLong()).isPositive();
        long commentEvent = findNotificationId(taskId, w.head(), "TASK_COMMENT_CREATED");
        List<Long> commentRecipients = notificationRecipients(commentEvent);
        assertThat(commentRecipients).contains(w.head().id());

        assignTeam(w.employee(), team2);
        JsonNode moved = taskDetail(taskId, admin);
        assertThat(moved.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(moved.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(moved.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(moved.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(openRequest);
        assertThat(notificationRevision(taskId)).isEqualTo(revisionBeforeMove);

        assertForbidden(attemptTaskDetail(taskId, w.lead()));
        assertForbidden(attemptReview(taskId, w.lead(), "ACCEPT"));
        assertThat(taskDetail(taskId, lead2).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(openRequest, lead2).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, lead2)).isEqualTo(openRequest);
        assertThat(pageContainsNotification(lead2, resultEvent)).isFalse();
        assertThat(pageContainsNotification(lead2, commentEvent)).isFalse();
        assertThat(notificationRecipients(resultEvent)).isEqualTo(resultRecipients);
        assertThat(notificationRecipients(commentEvent)).isEqualTo(commentRecipients);
        assertThat(review(taskId, lead2, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("员工出组后负责人与固定部门不变，审核人变为部门老总，旧团队长失权且不追加顺延版本")
    void leavingTeamKeepsResponsibleAndMovesReviewerToDepartmentHead() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "leave-team", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);

        clearTeam(w.employee());
        JsonNode after = taskDetail(taskId, admin);
        assertThat(after.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(after.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(userDetail(w.employee()).path("team").isNull()).isTrue();
        assertThat(userDetail(w.employee()).path("department").path("deptId").asInt()).isEqualTo(w.deptId());

        assertForbidden(attemptTaskDetail(taskId, w.lead()));
        assertForbidden(attemptReview(taskId, w.lead(), "ACCEPT"));
        assertThat(taskDetail(taskId, w.head()).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, w.head()).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, w.head())).isEqualTo(request);
        assertThat(review(taskId, w.head(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("员工回池清空部门与团队后原任务负责人顺延部门老总、开放请求仍为同一轮次且创始人审核，回池员工不能创建")
    void returnToPoolClearsAffiliationAndMovesTaskToDepartmentHead() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "return-to-pool", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);

        legacyMoveAfterBlocked(w.employee(), null);
        JsonNode detail = userDetail(w.employee());
        assertThat(detail.path("department").isNull()).isTrue();
        assertThat(detail.path("team").isNull()).isTrue();
        assertThat(detail.path("position").asText()).isEqualTo("员工");

        JsonNode after = taskDetail(taskId, admin);
        assertThat(after.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(after.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(after.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);

        JsonNode rejected = exchange(post("/api/tasks").header("Authorization", token(w.employee())),
                null, Map.of("name", taskName("pool-create-rejected"), "detail", "回池后不能创建任务",
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00",
                        "assigneeUserIds", List.of(w.employee().id())), 400);
        assertThat(rejected.path("error").path("code").asText()).isEqualTo("VALIDATION_FAILED");
        assertThat(rejected.path("error").path("fields").has("departmentId")).isTrue();
        assertForbidden(attemptTaskDetail(taskId, w.employee()));
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("部门负责人空缺时员工任务由创始人兜底审核，员工离职后创始人接任但不自动通过且只追加一条顺延版本")
    void vacantLeaderFallsBackToFounderWithoutAutoApproval() throws Exception {
        beginTest();
        Person employee = createPerson("vacant-emp");
        long dept = createDepartment("vacant-dept");
        assignDepartment(employee, dept);
        long taskId = createTask(employee, "vacant-leader", List.of(employee.id()));
        long request = findRequestId(taskId, founder);
        long revision = notificationRevision(taskId);

        JsonNode pending = taskDetail(taskId, founder);
        assertThat(pending.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(pending.path("reviewEligible").asBoolean()).isTrue();

        legacyDepartureAfterBlocked(employee);
        JsonNode after = taskDetail(taskId, admin);
        assertThat(after.path("responsibleUserId").asLong())
                .as("部门无负责人时由创始人兜底接任")
                .isEqualTo(founderId);
        assertThat(after.path("creatorId").asLong()).isEqualTo(employee.id());
        assertThat(after.path("departmentId").asInt()).isEqualTo(dept);
        assertThat(after.path("status").asText())
                .as("创始人兜底接任不等于自动审核通过")
                .isEqualTo("PENDING_REVIEW");
        assertThat(after.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(taskDetail(taskId, founder).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("部门负责人任命、替换与清空在同一待审任务同一开放请求上重算审核人，旧审核人失权新审核人收件，不新轮次不追加版本")
    void departmentLeaderAppointmentReplacementAndClearRecomputeOpenRequest() throws Exception {
        beginTest();
        Person employee = createPerson("dept-appoint-emp");
        long dept = createDepartment("dept-appoint");
        assignDepartment(employee, dept);
        long taskId = createTask(employee, "dept-leader-appointments", List.of(employee.id()));
        long request = findRequestId(taskId, founder);
        long revision = notificationRevision(taskId);
        assertThat(successionVersionCount(taskId)).isZero();

        Person head = createPerson("dept-appoint-head");
        assignDepartment(head, dept);
        appointDepartmentLeader(dept, head);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertThat(taskDetail(taskId, head).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, head).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, head)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, founder, "ACCEPT"));

        Person replacement = createPerson("dept-appoint-replacement");
        assignDepartment(replacement, dept);
        appointDepartmentLeader(dept, replacement);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertForbidden(attemptTaskDetail(taskId, head));
        assertForbidden(attemptReview(taskId, head, "ACCEPT"));
        assertThat(taskDetail(taskId, replacement).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, replacement).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, replacement)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, founder, "ACCEPT"));

        clearDepartmentLeader(dept);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertForbidden(attemptTaskDetail(taskId, replacement));
        assertForbidden(attemptReview(taskId, replacement, "ACCEPT"));
        assertThat(taskDetail(taskId, founder).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, founder)).isEqualTo(request);
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("团队负责人任命、替换与清空在同一待审任务同一开放请求上重算审核人，旧审核人失权新审核人收件，不新轮次不追加版本")
    void teamLeaderAppointmentReplacementAndClearRecomputeOpenRequest() throws Exception {
        beginTest();
        Person head = createPerson("team-appoint-head");
        long dept = createDepartment("team-appoint");
        assignDepartment(head, dept);
        appointDepartmentLeader(dept, head);
        Person employee = createPerson("team-appoint-emp");
        long team = createTeam("team-appoint", dept);
        assignTeam(employee, team);
        long taskId = createTask(employee, "team-leader-appointments", List.of(employee.id()));
        long request = findRequestId(taskId, head);
        long revision = notificationRevision(taskId);
        assertThat(successionVersionCount(taskId)).isZero();

        Person lead1 = createPerson("team-appoint-lead1");
        assignDepartment(lead1, dept);
        appointTeamLeader(team, lead1);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertThat(taskDetail(taskId, lead1).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, lead1).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, lead1)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, head, "ACCEPT"));

        Person lead2 = createPerson("team-appoint-lead2");
        assignDepartment(lead2, dept);
        appointTeamLeader(team, lead2);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertForbidden(attemptTaskDetail(taskId, lead1));
        assertForbidden(attemptReview(taskId, lead1, "ACCEPT"));
        assertThat(taskDetail(taskId, lead2).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, lead2).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, lead2)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, head, "ACCEPT"));

        clearTeamLeader(team);
        assertSameOpenTask(taskId, request, revision, employee.id(), dept);
        assertForbidden(attemptTaskDetail(taskId, lead2));
        assertForbidden(attemptReview(taskId, lead2, "ACCEPT"));
        assertThat(taskDetail(taskId, head).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, head).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, head)).isEqualTo(request);
        assertThat(review(taskId, head, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("团队长离职后员工待审任务负责人保持为员工、审核人回退部门老总且沿用同一开放请求，补任新团队长后审核人转为新团队长并保留原关系读态")
    void teamLeadDepartureKeepsEmployeeResponsibleAndNewLeadReviewsSameRequest() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "team-lead-departure",
                List.of(w.employee().id(), w.head().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);
        JsonNode readBeforeDeparture = readNotification(request, w.lead());
        assertThat(readBeforeDeparture.path("readAt").isNull()).isFalse();
        java.sql.Timestamp readAtBeforeDeparture = notificationUserReadAt(request, w.lead().id());
        assertThat(readAtBeforeDeparture).isNotNull();

        disable(w.lead());
        JsonNode afterLeadDeparture = taskDetail(taskId, admin);
        assertThat(afterLeadDeparture.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterLeadDeparture.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterLeadDeparture.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(afterLeadDeparture.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(taskDetail(taskId, w.head()).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, w.head()).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, w.head())).isEqualTo(request);

        Person newLead = createPerson("new-lead");
        assignDepartment(newLead, w.deptId());
        appointTeamLeader(w.teamId(), newLead);
        JsonNode afterAppointment = taskDetail(taskId, admin);
        assertThat(afterAppointment.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterAppointment.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(taskDetail(taskId, newLead).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, newLead).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, newLead)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, w.head(), "ACCEPT"));
        assertThat(notificationUserReadAt(request, w.lead().id())).isEqualTo(readAtBeforeDeparture);
        assertThat(notificationUserCount(request, w.lead().id())).isEqualTo(1);
        assertThat(review(taskId, newLead, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("部门直属员工待审时部门老总离职，任务负责人仍为员工、审核人回退创始人且沿用同一请求，补任新部门老总后同一请求转新老总且状态轮次不变")
    void departmentHeadDepartureOnDirectEmployeeTaskMovesToFounderThenNewHead() throws Exception {
        beginTest();
        Person employee = createPerson("direct-head-departure-emp");
        Person oldHead = createPerson("direct-head-departure-head");
        long dept = createDepartment("direct-head-departure");
        assignDepartment(oldHead, dept);
        appointDepartmentLeader(dept, oldHead);
        assignDepartment(employee, dept);
        long taskId = createTask(employee, "direct-head-departure", List.of(employee.id()));
        long request = findRequestId(taskId, oldHead);
        long revision = notificationRevision(taskId);

        disable(oldHead);
        JsonNode afterDeparture = taskDetail(taskId, admin);
        assertThat(afterDeparture.path("responsibleUserId").asLong()).isEqualTo(employee.id());
        assertThat(afterDeparture.path("creatorId").asLong()).isEqualTo(employee.id());
        assertThat(afterDeparture.path("departmentId").asInt()).isEqualTo(dept);
        assertThat(afterDeparture.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(taskDetail(taskId, founder).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, founder)).isEqualTo(request);

        Person newHead = createPerson("direct-head-departure-new-head");
        assignDepartment(newHead, dept);
        appointDepartmentLeader(dept, newHead);
        JsonNode afterAppointment = taskDetail(taskId, admin);
        assertThat(afterAppointment.path("responsibleUserId").asLong()).isEqualTo(employee.id());
        assertThat(afterAppointment.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(taskDetail(taskId, newHead).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, newHead).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, newHead)).isEqualTo(request);
        assertForbidden(attemptReview(taskId, founder, "ACCEPT"));
        assertThat(review(taskId, newHead, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("原负责人离职顺延后复职保留原密码、旧会话不复活并回池不夺回负责人，重新分配原部门后保留的普通关联恢复查看但仍不可编辑且不重复加关联")
    void responsibleRestoreKeepsPasswordPoolAndAssociationWithoutReclaiming() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "restore-responsible", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);
        String oldSession = token(w.employee());

        legacyDepartureAfterBlocked(w.employee());
        JsonNode departed = taskDetail(taskId, admin);
        assertThat(departed.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);

        restore(w.employee());
        assertThat(exchange(get("/api/profile"), oldSession, null, 401)
                .path("error").path("code").asText()).isEqualTo("UNAUTHENTICATED");
        String restoredSession = "Bearer " + loginField(w.employee().username(), w.employee().password());
        tokens.put(w.employee().id(), restoredSession);
        JsonNode restored = userDetail(w.employee());
        assertThat(restored.path("status").asText()).isEqualTo("ENABLED");
        assertThat(restored.path("position").asText()).isEqualTo("员工");
        assertThat(restored.path("department").isNull()).isTrue();
        assertThat(restored.path("team").isNull()).isTrue();
        assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertForbidden(attemptTaskDetail(taskId, w.employee()));
        assertForbidden(attemptEdit(taskId, w.employee(), "复职回池后编辑"));

        assignDepartment(w.employee(), w.deptId());
        JsonNode reassigned = taskDetail(taskId, admin);
        assertThat(reassigned.path("responsibleUserId").asLong())
                .as("复职并重新分配原部门不得夺回已顺延的负责人")
                .isEqualTo(w.head().id());
        assertThat(taskDetail(taskId, w.employee()).path("id").asLong()).isEqualTo(taskId);
        assertForbidden(attemptEdit(taskId, w.employee(), "仅普通关联不得编辑任务"));
        assertThat(taskUserCount(taskId, w.employee().id())).isEqualTo(1);
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
    }

    @Test
    @DisplayName("普通关联人跨部门调走并任新团队长后自己、新下属与新部门老总都不能凭新组织锚点查看原任务，回原部门后保留的普通关联恢复查看且任务负责人始终不变")
    void ordinaryAssociationMovedToAnotherDepartmentDoesNotGrantNewAnchorButRestoresOnReturn() throws Exception {
        beginTest();
        World w = world(true);
        Person related = createPerson("moved-related");
        assignTeam(related, w.teamId());
        long taskId = createTask(w.employee(), "moved-related-task",
                List.of(w.employee().id(), related.id()));
        assertThat(taskDetail(taskId, related).path("id").asLong()).isEqualTo(taskId);
        assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.employee().id());

        Person headB = createDepartmentHead("moved-related-headB");
        assignDepartment(related, headB.departmentId());
        long teamB = createTeam("moved-related-teamB", headB.departmentId());
        appointTeamLeader(teamB, related);
        Person subordinate = createPerson("moved-related-subordinate");
        assignTeam(subordinate, teamB);

        assertForbidden(attemptTaskDetail(taskId, related));
        assertForbidden(attemptTaskDetail(taskId, subordinate));
        assertForbidden(attemptTaskDetail(taskId, headB));
        assertForbidden(attemptEdit(taskId, related, "新团队长锚点编辑原任务"));

        assignDepartment(related, w.deptId());
        assertThat(taskDetail(taskId, related).path("id").asLong()).isEqualTo(taskId);
        assertForbidden(attemptEdit(taskId, related, "回原部门后仅关联可读不可编辑"));
        JsonNode afterReturn = taskDetail(taskId, admin);
        assertThat(afterReturn.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterReturn.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterReturn.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(taskUserCount(taskId, related.id())).isEqualTo(1);
    }

    @Test
    @DisplayName("已完成任务负责人离职后永久保留历史负责人状态与完成时间，无顺延版本且不能编辑重开或再次审核，原部门老总仍可读")
    void closedTaskKeepsHistoryThroughResponsibleDepartureAndRejectsReopen() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = closedTask(w);
        String completed = taskDetail(taskId, admin).path("completedTime").asText();
        assertThat(completed).isNotBlank();

        assertAttemptStatus(attemptTaskEdit(taskId, w.employee(), "已完成编辑", 409), "STATE_CONFLICT");
        assertAttemptStatus(attemptTaskReview(taskId, w.lead(), "ACCEPT", 409), "STATE_CONFLICT");
        assertAttemptStatus(attemptTaskResubmit(taskId, w.employee(), 409), "STATE_CONFLICT");

        disable(w.employee());
        JsonNode after = taskDetail(taskId, admin);
        assertThat(after.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("status").asText()).isEqualTo("CLOSED");
        assertThat(after.path("completedTime").asText()).isEqualTo(completed);
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(taskDetail(taskId, w.head()).path("id").asLong()).isEqualTo(taskId);
        assertForbidden(attemptEdit(taskId, w.head(), "非负责人编辑已完成任务"));
        assertForbidden(attemptReview(taskId, founder, "ACCEPT"));
        assertForbidden(attemptTaskResubmit(taskId, w.head(), 403));
    }

    @Test
    @DisplayName("已完成任务负责人跨部门及回原部门都不改历史负责人，在外部门时本人与新上级无查看资格，原部门组织锚点仍可正常读取")
    void closedTaskResponsibleCrossDepartmentKeepsHistoryAndOnlyOriginalAnchorReads() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = closedTask(w);
        String completed = taskDetail(taskId, admin).path("completedTime").asText();
        Person headB = createDepartmentHead("closed-headB");

        assignDepartment(w.employee(), headB.departmentId());
        JsonNode afterMove = taskDetail(taskId, admin);
        assertThat(afterMove.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterMove.path("status").asText()).isEqualTo("CLOSED");
        assertThat(afterMove.path("completedTime").asText()).isEqualTo(completed);
        assertThat(successionVersionCount(taskId)).isZero();
        assertForbidden(attemptTaskDetail(taskId, w.employee()));
        assertForbidden(attemptTaskDetail(taskId, headB));

        assertThat(taskDetail(taskId, w.head()).path("id").asLong()).isEqualTo(taskId);
        assignDepartment(w.employee(), w.deptId());
        assertThat(taskDetail(taskId, w.employee()).path("id").asLong()).isEqualTo(taskId);
        JsonNode afterReturn = taskDetail(taskId, admin);
        assertThat(afterReturn.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterReturn.path("status").asText()).isEqualTo("CLOSED");
        assertThat(afterReturn.path("completedTime").asText()).isEqualTo(completed);
        assertThat(successionVersionCount(taskId)).isZero();
    }

    @Test
    @DisplayName("待验收负责人离职顺延后不自动重审，创始人驳回开放验收请求回进行中且完成时间为空，新负责人实际编辑后重新审核并申请验收完成")
    void pendingAcceptanceSuccessionFounderRejectsThenNewResponsibleEditsAndCloses() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "pending-acceptance-succession",
                List.of(w.employee().id(), w.head().id()));
        assertThat(review(taskId, w.lead(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(terminate(taskId, w.employee()).path("status").asText()).isEqualTo("TO_BE_CLOSED");
        long closeRequest = findRequestId(taskId, w.lead());
        long revisionBeforeDeparture = notificationRevision(taskId);
        String oldEmployee = token(w.employee());

        legacyDepartureAfterBlocked(w.employee());
        JsonNode afterDeparture = taskDetail(taskId, admin);
        assertThat(afterDeparture.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(afterDeparture.path("status").asText())
                .as("顺延不自动重审待验收任务")
                .isEqualTo("TO_BE_CLOSED");
        assertThat(afterDeparture.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(closeRequest);
        assertThat(notificationRevision(taskId)).isEqualTo(revisionBeforeDeparture);
        assertThat(notificationDetail(closeRequest, founder).path("canProcess").asBoolean()).isTrue();
        assertForbidden(attemptReview(taskId, w.head(), "ACCEPT"));

        JsonNode rejected = review(taskId, founder, "REJECT");
        assertThat(rejected.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(rejected.path("completedTime").isNull()).isTrue();
        assertThat(rejected.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(rejected.path("creatorId").asLong()).isEqualTo(w.employee().id());
        exchange(post("/api/tasks/" + taskId + "/terminate").header("Authorization", oldEmployee),
                null, null, 401);

        JsonNode edited = editTask(taskId, w.head(), "新负责人实际编辑");
        assertThat(edited.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(edited.path("task").path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(edited.path("task").path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(exchange(put("/api/tasks/" + taskId).header("Authorization", oldEmployee), null,
                Map.of("name", taskName("old-creator-edit"), "detail", "旧创建者编辑",
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"), 401)
                .path("error").path("code").asText()).isEqualTo("UNAUTHENTICATED");

        long editedRequest = findRequestId(taskId, founder);
        assertThat(notificationDetail(editedRequest, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(terminate(taskId, w.head()).path("status").asText()).isEqualTo("TO_BE_CLOSED");
        long finalCloseRequest = findRequestId(taskId, founder);
        JsonNode closed = review(taskId, founder, "ACCEPT");
        assertThat(closed.path("status").asText()).isEqualTo("CLOSED");
        assertThat(closed.path("completedTime").isNull()).isFalse();
        assertThat(notificationDetail(finalCloseRequest, founder).path("resolutionState").asText())
                .isEqualTo("APPROVED");
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(finalCloseRequest).isPositive();
    }

    @Test
    @DisplayName("团队逻辑删除只清团队归属不归档任务，普通getter仍可读取、负责人不变、审核人回退部门老总且原请求不换轮")
    void teamDeletionOnlyClearsTeamAndKeepsTaskOpenRequest() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "team-deletion", List.of(w.employee().id()));
        long request = findRequestId(taskId, w.lead());
        long revision = notificationRevision(taskId);

        deleteTeam(w.teamId());
        JsonNode after = taskDetail(taskId, w.employee());
        assertThat(after.path("id").asLong()).isEqualTo(taskId);
        assertThat(after.path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(after.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(after.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isZero();
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(userDetail(w.employee()).path("team").isNull()).isTrue();
        assertThat(userDetail(w.employee()).path("department").path("deptId").asInt()).isEqualTo(w.deptId());
        assertThat(departmentDetail(w.deptId()).path("status").asText()).isEqualTo("ENABLED");
        assertThat(archivePage(suffix).path("total").asLong()).isZero();

        assertForbidden(attemptTaskDetail(taskId, w.lead()));
        assertForbidden(attemptReview(taskId, w.lead(), "ACCEPT"));
        assertThat(taskDetail(taskId, w.head()).path("reviewEligible").asBoolean()).isTrue();
        assertThat(notificationDetail(request, w.head()).path("canProcess").asBoolean()).isTrue();
        assertThat(findRequestId(taskId, w.head())).isEqualTo(request);
        assertThat(review(taskId, w.head(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("部门归档同时冻结活动与已完成任务：普通列表详情通知排除，管理员归档只读保留历史，不新事件关系顺延版本，个人十大经真实入口设置后移出")
    void departmentArchiveFreezesActiveAndClosedTasksAndClearsPersonalTop() throws Exception {
        beginTest();
        World w = world(true);
        long active = createTask(w.employee(), "archive-active",
                List.of(w.employee().id(), w.head().id()));
        long closed = closedTask(w);
        long request = findRequestId(active, w.lead());
        long activeRevision = notificationRevision(active);
        long closedRevision = notificationRevision(closed);
        long activeNotifications = notificationCountForTask(active);
        long closedNotifications = notificationCountForTask(closed);
        long activeRecipients = notificationRecipientCountForTask(active);
        long closedRecipients = notificationRecipientCountForTask(closed);
        assertThat(setPersonalTop(w.head(), active).size()).isEqualTo(1);
        assertThat(displayOrder(active, w.head().id())).isEqualTo(1);
        long assignedEvent = findNotificationId(active, w.head(), "TASK_ASSIGNED");
        deleteNotification(assignedEvent, w.head());
        readNotification(request, w.lead());
        List<String> activeRecipientSnapshot = notificationRecipientSnapshot(active);
        List<String> closedRecipientSnapshot = notificationRecipientSnapshot(closed);
        List<String> activeRelationSnapshot = taskUserSnapshot(active);
        List<String> closedRelationSnapshot = taskUserSnapshot(closed);
        List<String> activeVersionSnapshot = taskVersionSnapshot(active);
        List<String> closedVersionSnapshot = taskVersionSnapshot(closed);
        String activeStateSnapshot = taskStateSnapshot(active);
        String closedStateSnapshot = taskStateSnapshot(closed);

        archiveDepartment(w.deptId());
        assertThat(exchange(get("/api/departments/" + w.deptId()).header("Authorization", admin),
                null, null, 404).path("error").path("code").asText()).isEqualTo("NOT_FOUND");
        assertThat(departmentStatus(w.deptId())).isEqualTo("DISABLED");
        assertThat(taskDetailAsAdmin(active, 404).path("error").path("code").asText()).isEqualTo("NOT_FOUND");
        assertThat(taskDetailAsAdmin(closed, 404).path("error").path("code").asText()).isEqualTo("NOT_FOUND");
        assertThat(exchange(put("/api/tasks/" + active).header("Authorization", admin), null,
                Map.of("name", taskName("archived-write"), "detail", "归档后普通写",
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"), 404)
                .path("error").path("code").asText()).isEqualTo("NOT_FOUND");
        assertThat(exchange(post("/api/tasks/" + active + "/review").header("Authorization", admin), null,
                Map.of("decision", "ACCEPT"), 404).path("error").path("code").asText())
                .isEqualTo("NOT_FOUND");
        assertThat(exchange(post("/api/tasks/" + active + "/terminate")
                .header("Authorization", admin), null, null, 404)
                .path("error").path("code").asText()).isEqualTo("NOT_FOUND");
        assertThat(ok(get("/api/tasks").header("Authorization", admin)
                .param("keyword", suffix).param("size", "100"), null).path("total").asLong()).isZero();
        assertThat(notificationPage(w.lead()).path("total").asLong()).isZero();
        assertThat(exchange(get("/api/notifications/" + request)
                .header("Authorization", token(w.lead())), null, null, 403)
                .path("error").path("code").asText()).isEqualTo("FORBIDDEN");

        JsonNode archived = archivePage(suffix);
        assertThat(archived.path("total").asLong()).isEqualTo(2);
        assertThat(archiveDetail(active).path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(archiveDetail(active).path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(archiveDetail(active).path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(archiveDetail(active).path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(archiveDetail(active).path("reviewEligible").asBoolean()).isFalse();
        assertThat(archiveDetail(closed).path("status").asText()).isEqualTo("CLOSED");
        assertThat(archiveDetail(closed).path("responsibleUserId").asLong()).isEqualTo(w.employee().id());
        assertThat(archiveDetail(closed).path("completedTime").isNull()).isFalse();
        assertThat(exchange(get("/api/admin/tasks/archive").header("Authorization", founder)
                .param("keyword", suffix), null, null, 403).path("error").path("code").asText())
                .isEqualTo("FORBIDDEN");

        assertThat(notificationRevision(active)).isEqualTo(activeRevision);
        assertThat(notificationRevision(closed)).isEqualTo(closedRevision);
        assertThat(activeRequestId(active)).isEqualTo(request);
        assertThat(successionVersionCount(active)).isZero();
        assertThat(successionVersionCount(closed)).isZero();
        assertThat(notificationCountForTask(active)).isEqualTo(activeNotifications);
        assertThat(notificationCountForTask(closed)).isEqualTo(closedNotifications);
        assertThat(notificationRecipientCountForTask(active)).isEqualTo(activeRecipients);
        assertThat(notificationRecipientCountForTask(closed)).isEqualTo(closedRecipients);
        assertThat(notificationRecipientSnapshot(active)).isEqualTo(activeRecipientSnapshot);
        assertThat(notificationRecipientSnapshot(closed)).isEqualTo(closedRecipientSnapshot);
        assertThat(taskUserSnapshot(active)).isEqualTo(activeRelationSnapshot);
        assertThat(taskUserSnapshot(closed)).isEqualTo(closedRelationSnapshot);
        assertThat(taskVersionSnapshot(active)).isEqualTo(activeVersionSnapshot);
        assertThat(taskVersionSnapshot(closed)).isEqualTo(closedVersionSnapshot);
        assertThat(taskStateSnapshot(active)).isEqualTo(activeStateSnapshot);
        assertThat(taskStateSnapshot(closed)).isEqualTo(closedStateSnapshot);
        assertThat(displayOrder(active, w.head().id())).isNull();
        assertThat(taskUserCount(active, w.head().id())).isEqualTo(1);
        assertThat(taskUserCount(active, w.employee().id())).isEqualTo(1);
        assertThat(personalTopList(w.head()).size()).isZero();
        assertThat(archivePage(suffix).path("total").asLong()).isEqualTo(2);

        Person controlHead = createDepartmentHead("archive-control-head");
        Person controlEmployee = createPerson("archive-control-employee");
        assignDepartment(controlEmployee, controlHead.departmentId());
        long controlTask = createTask(controlEmployee, "archive-control", List.of(controlEmployee.id()));
        assertThat(ok(get("/api/tasks").header("Authorization", admin)
                .param("keyword", suffix).param("size", "100"), null).path("total").asLong()).isEqualTo(1);
        JsonNode archiveWithControl = archivePage(suffix);
        assertThat(archiveWithControl.path("total").asLong()).isEqualTo(2);
        List<Long> archivedIds = new java.util.ArrayList<>();
        archiveWithControl.path("items").forEach(item -> archivedIds.add(item.path("id").asLong()));
        assertThat(archivedIds).contains(active, closed).doesNotContain(controlTask);
        assertThat(taskDetailAsAdmin(controlTask, 200).path("id").asLong()).isEqualTo(controlTask);
        assertThat(exchange(get("/api/admin/tasks/archive/" + controlTask)
                .header("Authorization", admin), null, null, 404)
                .path("error").path("code").asText()).isEqualTo("NOT_FOUND");
    }

    @Test
    @DisplayName("创始人无归属创建任务时省略或null部门均拒绝，显式真实部门成功且固定部门与本人负责人正确、本人自审进入进行中")
    void founderWithoutAffiliationRequiresExplicitDepartment() throws Exception {
        beginTest();
        long dept = createDepartment("founder-create");
        assertAttemptStatus(createTaskAs(founder, "founder-omit", null, false,
                List.of(founderId), 400), "VALIDATION_FAILED");
        assertAttemptStatus(createTaskAs(founder, "founder-null", null, true,
                List.of(founderId), 400), "VALIDATION_FAILED");
        long taskId = createTaskAs(founder, "founder-explicit", dept, true,
                List.of(founderId), null).path("task").path("id").asLong();
        JsonNode detail = taskDetail(taskId, founder);
        assertThat(detail.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(detail.path("creatorId").asLong()).isEqualTo(founderId);
        assertThat(detail.path("responsibleUserId").asLong()).isEqualTo(founderId);
        assertThat(detail.path("departmentId").asInt()).isEqualTo(dept);
        assertThat(successionVersionCount(taskId)).isZero();
    }

    @Test
    @DisplayName("管理员创建仍要求显式部门，创建免审，后续编辑由创始人审核")
    void administratorCreatesWithoutReviewButEditRequiresFounder() throws Exception {
        beginTest();
        long dept = createDepartment("admin-create");
        assertAttemptStatus(createTaskAs(admin, "admin-omit", null, false,
                List.of(founderId), 400), "VALIDATION_FAILED");
        assertAttemptStatus(createTaskAs(admin, "admin-null", null, true,
                List.of(founderId), 400), "VALIDATION_FAILED");
        long taskId = createTaskAs(admin, "admin-explicit", dept, true,
                List.of(founderId), null).path("task").path("id").asLong();
        JsonNode detail = taskDetail(taskId, admin);
        assertThat(detail.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(detail.path("creatorId").asLong()).isEqualTo(rootId);
        assertThat(detail.path("responsibleUserId").asLong()).isEqualTo(rootId);
        assertThat(detail.path("departmentId").asInt()).isEqualTo(dept);
        assertThat(activeRequestId(taskId)).isZero();
        assertThat(jdbc.queryForList("""
                select actor_id from notification
                where target_type='TASK' and target_id=? and event_type='TASK_REVIEW_APPROVED'
                """, Long.class, taskId)).containsExactly(rootId);
        assertThat(jdbc.queryForObject("""
                select count(*) from notification
                where target_type='TASK' and target_id=? and event_type='TASK_REVIEW_REQUESTED'
                """, Long.class, taskId)).isZero();
        JsonNode edited = ok(put("/api/tasks/" + taskId).header("Authorization", admin),
                Map.of("name", taskName("admin-edits-active"), "detail", "管理员修改已生效内容",
                        "startTime", "2026-12-01T09:00:00+08:00", "endTime", "2026-12-02T18:00:00+08:00"));
        assertThat(edited.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        long request = findRequestId(taskId, founder);
        assertThat(notificationDetail(request, founder).path("resolutionState").asText()).isEqualTo("OPEN");
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertForbidden(attemptReview(taskId, admin, "ACCEPT"));
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("通知个人删除在历史多对多但已失去资源权限时仍写本人deletedAt，无本人关系也幂等成功，其他收件人不受影响且不补造关系")
    void personalNotificationDeleteIsIdempotentAfterPermissionLoss() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "notification-delete",
                List.of(w.employee().id(), w.head().id()));
        assertThat(review(taskId, w.lead(), "REJECT").path("status").asText()).isEqualTo("REJECTED");
        long event = findNotificationId(taskId, w.head(), "TASK_REVIEW_REJECTED");
        assertThat(notificationUserCount(event, w.employee().id())).isEqualTo(1);
        assertThat(notificationUserCount(event, w.head().id())).isEqualTo(1);

        Person headB = createDepartmentHead("notification-headB");
        legacyMoveAfterBlocked(w.employee(), headB.departmentId());
        assertThat(deleteNotification(event, w.employee()).path("unreadCount").asLong()).isGreaterThanOrEqualTo(0);
        assertThat(notificationUserDeletedAt(event, w.employee().id())).isNotNull();
        assertThat(deleteNotification(event, w.employee()).path("unreadCount").asLong()).isGreaterThanOrEqualTo(0);
        assertThat(notificationUserDeletedAt(event, w.employee().id())).isNotNull();
        assertThat(notificationUserDeletedAt(event, w.head().id())).isNull();
        assertThat(notificationUserCount(event, w.employee().id())).isEqualTo(1);
        assertThat(notificationUserCount(event, w.head().id())).isEqualTo(1);

        Person unrelated = createPerson("notification-unrelated");
        assignTeam(unrelated, w.teamId());
        assertThat(deleteNotification(event, unrelated).path("unreadCount").asLong()).isGreaterThanOrEqualTo(0);
        assertThat(notificationUserCount(event, unrelated.id())).isZero();
        assertThat(notificationUserCount(event, w.employee().id())).isEqualTo(1);
        assertThat(notificationUserCount(event, w.head().id())).isEqualTo(1);
        assertForbidden(attemptTaskDetail(taskId, w.employee()));
    }

    @Test
    @DisplayName("原负责人原本无普通关联，离职顺延后复职回原部门不会自行获得查看编辑或旧负责人身份，只有当前负责人经正常关联维护添加后才能只读查看")
    void restoredResponsibleWithoutAssociationNeedsNormalAssigneeMaintenance() throws Exception {
        beginTest();
        World w = world(true);
        Person contributor = createPerson("no-association-contributor");
        assignTeam(contributor, w.teamId());
        long taskId = createTask(w.employee(), "no-association", List.of(contributor.id()));
        long request = findRequestId(taskId, w.lead());
        assertThat(taskDetail(taskId, w.employee()).path("id").asLong())
                .as("当前负责人是独立有效查看锚点，即便没有普通关联也必须可查看")
                .isEqualTo(taskId);

        legacyDepartureAfterBlocked(w.employee());
        JsonNode afterDeparture = taskDetail(taskId, admin);
        assertThat(afterDeparture.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);

        restore(w.employee());
        assignDepartment(w.employee(), w.deptId());
        assertForbidden(attemptTaskDetail(taskId, w.employee()));
        assertForbidden(attemptEdit(taskId, w.employee(), "无关联复职不得编辑"));
        assertThat(taskUserCount(taskId, w.employee().id())).isZero();
        assertThat(taskDetail(taskId, admin).path("responsibleUserId").asLong()).isEqualTo(w.head().id());

        JsonNode assigned = replaceAssignees(taskId, w.head(),
                List.of(contributor.id(), w.employee().id()));
        List<Long> assignedIds = new java.util.ArrayList<>();
        assigned.path("assigneeIds").forEach(node -> assignedIds.add(node.asLong()));
        assertThat(assignedIds).contains(w.employee().id());
        assertThat(taskDetail(taskId, w.employee()).path("id").asLong()).isEqualTo(taskId);
        assertForbidden(attemptEdit(taskId, w.employee(), "添加普通关联后仍不可编辑"));
        assertThat(taskUserCount(taskId, w.employee().id())).isEqualTo(1);
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
    }

    @Test
    @DisplayName("负责人失效时部门负责人空缺由创始人顺延接任，之后补任部门老总不抢回任务不再次顺延不追加版本，同一开放请求保持并由创始人处理")
    void founderFallbackNotReclaimedByLaterDepartmentHeadAppointment() throws Exception {
        beginTest();
        Person employee = createPerson("founder-fallback-emp");
        long dept = createDepartment("founder-fallback");
        assignDepartment(employee, dept);
        long taskId = createTask(employee, "founder-fallback", List.of(employee.id()));
        long request = findRequestId(taskId, founder);
        long revision = notificationRevision(taskId);

        legacyDepartureAfterBlocked(employee);
        JsonNode afterDeparture = taskDetail(taskId, admin);
        assertThat(afterDeparture.path("responsibleUserId").asLong()).isEqualTo(founderId);
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);

        Person newHead = createPerson("founder-fallback-head");
        assignDepartment(newHead, dept);
        appointDepartmentLeader(dept, newHead);
        JsonNode afterAppointment = taskDetail(taskId, admin);
        assertThat(afterAppointment.path("responsibleUserId").asLong()).isEqualTo(founderId);
        assertThat(afterAppointment.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertForbidden(attemptReview(taskId, newHead, "ACCEPT"));
        assertThat(notificationDetail(request, founder).path("canProcess").asBoolean()).isTrue();
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
    }

    @Test
    @DisplayName("已驳回任务负责人离职顺延部门老总时状态仍驳回且不补建旧结果评论收件，老总重提创始人审核后新结果按新负责人正常建关系")
    void rejectedTaskSuccessionDoesNotRebuildHistoricalResultOrCommentRecipients() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "rejected-succession", List.of(w.employee().id()));
        assertThat(review(taskId, w.lead(), "REJECT").path("status").asText()).isEqualTo("REJECTED");
        long oldResult = findNotificationId(taskId, w.employee(), "TASK_REVIEW_REJECTED");
        assertThat(comment(taskId, w.lead(), "驳回后的历史评论").path("commentId").asLong()).isPositive();
        long oldComment = findNotificationId(taskId, w.employee(), "TASK_COMMENT_CREATED");
        assertThat(notificationUserCount(oldResult, w.head().id())).isZero();
        assertThat(notificationUserCount(oldComment, w.head().id())).isZero();
        List<Long> oldResultRecipients = notificationRecipients(oldResult);
        List<Long> oldCommentRecipients = notificationRecipients(oldComment);
        long revisionBeforeDeparture = notificationRevision(taskId);
        long requestBeforeDeparture = activeRequestId(taskId);

        legacyDepartureAfterBlocked(w.employee());
        JsonNode afterDeparture = taskDetail(taskId, admin);
        assertThat(afterDeparture.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(afterDeparture.path("status").asText())
                .as("负责人顺延不得把已驳回任务自动重开或重审")
                .isEqualTo("REJECTED");
        assertThat(afterDeparture.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(notificationRevision(taskId)).isEqualTo(revisionBeforeDeparture);
        assertThat(activeRequestId(taskId)).isEqualTo(requestBeforeDeparture);
        assertThat(notificationUserCount(oldResult, w.head().id())).isZero();
        assertThat(notificationUserCount(oldComment, w.head().id())).isZero();
        assertThat(notificationRecipients(oldResult)).isEqualTo(oldResultRecipients);
        assertThat(notificationRecipients(oldComment)).isEqualTo(oldCommentRecipients);

        JsonNode resubmitted = resubmit(taskId, w.head(), "接任老总重提");
        assertThat(resubmitted.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        long newRequest = findRequestId(taskId, founder);
        assertThat(newRequest).isNotEqualTo(requestBeforeDeparture);
        assertThat(notificationDetail(newRequest, founder).path("canProcess").asBoolean()).isTrue();

        Person newcomer = createPerson("rejected-succession-newcomer");
        assignTeam(newcomer, w.teamId());
        replaceAssignees(taskId, w.head(), List.of(newcomer.id()));
        assertThat(notificationUserCount(oldResult, newcomer.id())).isZero();
        assertThat(notificationUserCount(oldComment, newcomer.id())).isZero();

        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        long newResult = findNotificationId(taskId, w.head(), "TASK_REVIEW_APPROVED");
        assertThat(notificationUserCount(newResult, w.head().id())).isEqualTo(1);
        assertThat(notificationUserCount(newResult, newcomer.id())).isEqualTo(1);
        assertThat(notificationUserCount(oldResult, w.head().id())).isZero();
        assertThat(notificationUserCount(oldComment, w.head().id())).isZero();

        assertThat(comment(taskId, w.lead(), "接任后新评论").path("commentId").asLong()).isPositive();
        long newComment = findNotificationId(taskId, newcomer, "TASK_COMMENT_CREATED");
        assertThat(notificationUserCount(newComment, newcomer.id())).isEqualTo(1);
        assertThat(notificationUserCount(oldComment, newcomer.id())).isZero();
        assertThat(notificationUserCount(oldResult, newcomer.id())).isZero();
    }

    @Test
    @DisplayName("进行中任务负责人跨部门后仍固定原部门进行中且无新请求，恰好一条顺延版本，旧负责人和新上级不能维护，新负责人编辑后才进入待审并由创始人验收完成")
    void inProgressResponsibleCrossDepartmentMovesToOriginalHeadWithoutNewRequest() throws Exception {
        beginTest();
        World w = world(true);
        long taskId = createTask(w.employee(), "in-progress-cross", List.of(w.employee().id()));
        assertThat(review(taskId, w.lead(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        long revisionBeforeMove = notificationRevision(taskId);
        long requestBeforeMove = activeRequestId(taskId);
        Person headB = createDepartmentHead("in-progress-cross-headB");
        long founderNotificationsBeforeMove = notificationPage(founder).path("total").asLong();

        legacyMoveAfterBlocked(w.employee(), headB.departmentId());
        JsonNode afterMove = taskDetail(taskId, admin);
        assertThat(afterMove.path("responsibleUserId").asLong()).isEqualTo(w.head().id());
        assertThat(afterMove.path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(afterMove.path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(afterMove.path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(afterMove.path("completedTime").isNull()).isTrue();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(notificationRevision(taskId)).isEqualTo(revisionBeforeMove);
        assertThat(activeRequestId(taskId)).isEqualTo(requestBeforeMove);
        assertThat(notificationPage(founder).path("total").asLong())
                .isEqualTo(founderNotificationsBeforeMove);
        assertThat(jdbc.queryForObject(
                "select count(*) from notification_user nu join notification n on n.id=nu.notification_id "
                        + "where n.target_type='TASK' and n.target_id=? and nu.user_id=?",
                Long.class, taskId, founderId)).isZero();

        assertForbidden(attemptEdit(taskId, w.employee(), "调出后仍维护原任务"));
        assertForbidden(attemptEdit(taskId, headB, "新上级维护原部门任务"));
        assertForbidden(attemptTaskDetail(taskId, headB));

        JsonNode edited = editTask(taskId, w.head(), "接任负责人实际编辑");
        assertThat(edited.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(edited.path("task").path("creatorId").asLong()).isEqualTo(w.employee().id());
        assertThat(edited.path("task").path("departmentId").asInt()).isEqualTo(w.deptId());
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        long editRequest = findRequestId(taskId, founder);
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(terminate(taskId, w.head()).path("status").asText()).isEqualTo("TO_BE_CLOSED");
        assertThat(review(taskId, founder, "ACCEPT").path("status").asText()).isEqualTo("CLOSED");
        assertThat(taskDetail(taskId, admin).path("completedTime").isNull()).isFalse();
        assertThat(successionVersionCount(taskId)).isEqualTo(1);
        assertThat(editRequest).isPositive();
    }

    // ── HTTP 业务入口夹具：除 root/创始人身份引导外，全部经真实接口 ──

    protected void beginTest() {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        tokens.clear();
    }

    protected World world(boolean withTeam) throws Exception {
        Person head = createPerson("head");
        Person employee = createPerson("employee");
        long dept = createDepartment("dept");
        assignDepartment(head, dept);
        appointDepartmentLeader(dept, head);
        if (!withTeam) {
            assignDepartment(employee, dept);
            return new World(dept, head, 0, null, employee);
        }
        Person lead = createPerson("lead");
        long team = createTeam("team", dept);
        assignDepartment(lead, dept);
        appointTeamLeader(team, lead);
        assignTeam(employee, team);
        return new World(dept, head, team, lead, employee);
    }

    private Person createDepartmentHead(String label) throws Exception {
        Person head = createPerson(label);
        long dept = createDepartment(label + "-dept");
        assignDepartment(head, dept);
        appointDepartmentLeader(dept, head);
        return new Person(head.id(), head.username(), head.password(), dept);
    }

    private Person createTeamLead(long dept, String label) throws Exception {
        Person lead = createPerson(label);
        assignDepartment(lead, dept);
        return lead;
    }

    protected Person createPerson(String label) throws Exception {
        String username = "bp_" + suffix + "_" + label;
        JsonNode created = ok(post("/api/users").header("Authorization", admin), Map.of(
                "username", username,
                "realName", "路径人员",
                "idCard", TestIdCards.next(),
                "contract", OnboardingContractTestSupport.contractPayload()));
        return new Person(created.path("userId").asLong(), created.path("username").asText(),
                created.path("initialPassword").asText(), 0);
    }

    protected long createDepartment(String label) throws Exception {
        return ok(post("/api/departments").header("Authorization", admin),
                Map.of("deptName", "BP-" + suffix + "-" + label)).path("deptId").asLong();
    }

    private long createTeam(String label, long deptId) throws Exception {
        return ok(post("/api/teams").header("Authorization", admin),
                Map.of("teamName", "BP-" + suffix + "-" + label, "deptId", deptId)).path("teamId").asLong();
    }

    protected void assignDepartment(Person person, long deptId) throws Exception {
        ok(put("/api/users/" + person.id() + "/department").header("Authorization", admin),
                Map.of("departmentId", deptId));
        tokens.remove(person.id());
    }

    private void assignTeam(Person person, long teamId) throws Exception {
        ok(put("/api/users/" + person.id() + "/team").header("Authorization", admin),
                Map.of("teamId", teamId));
        tokens.remove(person.id());
    }

    private void clearDepartment(Person person) throws Exception {
        ok(delete("/api/users/" + person.id() + "/department").header("Authorization", admin), null);
        tokens.remove(person.id());
    }

    private void clearTeam(Person person) throws Exception {
        ok(delete("/api/users/" + person.id() + "/team").header("Authorization", admin), null);
        tokens.remove(person.id());
    }

    private void appointDepartmentLeader(long deptId, Person person) throws Exception {
        ok(put("/api/departments/" + deptId + "/leader").header("Authorization", admin),
                Map.of("userId", person.id()));
        tokens.remove(person.id());
    }

    private void clearDepartmentLeader(long deptId) throws Exception {
        ok(delete("/api/departments/" + deptId + "/leader").header("Authorization", admin), null);
    }

    protected void appointTeamLeader(long teamId, Person person) throws Exception {
        ok(put("/api/teams/" + teamId + "/leader").header("Authorization", admin),
                Map.of("userId", person.id()));
        tokens.remove(person.id());
    }

    protected void clearTeamLeader(long teamId) throws Exception {
        ok(delete("/api/teams/" + teamId + "/leader").header("Authorization", admin), null);
    }

    protected void deleteTeam(long teamId) throws Exception {
        ok(delete("/api/teams/" + teamId).header("Authorization", admin), null);
    }

    protected void archiveDepartment(long deptId) throws Exception {
        ok(delete("/api/departments/" + deptId).header("Authorization", admin), null);
    }

    private JsonNode departmentDetail(long deptId) throws Exception {
        return ok(get("/api/departments/" + deptId).header("Authorization", admin), null);
    }

    private String departmentStatus(long deptId) {
        return jdbc.queryForObject("select status from department where dept_id=?", String.class, deptId);
    }

    private JsonNode archivePage(String keyword) throws Exception {
        return ok(get("/api/admin/tasks/archive").header("Authorization", admin)
                .param("keyword", keyword).param("size", "100"), null);
    }

    private JsonNode archiveDetail(long taskId) throws Exception {
        return ok(get("/api/admin/tasks/archive/" + taskId).header("Authorization", admin), null);
    }

    private JsonNode taskDetailAsAdmin(long taskId, int expected) throws Exception {
        return exchange(get("/api/tasks/" + taskId).header("Authorization", admin), null, null, expected);
    }

    private List<JsonNode> setPersonalTop(Person actor, long taskId) throws Exception {
        return iterable(ok(put("/api/tasks/assigned/personal-top").header("Authorization", token(actor)),
                Map.of("entries", List.of(Map.of("taskId", taskId, "displayOrder", 1)))));
    }

    private List<JsonNode> personalTopList(Person actor) throws Exception {
        return iterable(ok(get("/api/tasks/assigned/personal-top")
                .header("Authorization", token(actor)), null));
    }

    private List<JsonNode> iterable(JsonNode array) {
        List<JsonNode> values = new java.util.ArrayList<>();
        array.forEach(values::add);
        return values;
    }

    private Integer displayOrder(long taskId, long userId) {
        return jdbc.queryForObject("select display_order from task_user where task_id=? and user_id=?",
                Integer.class, taskId, userId);
    }

    private long notificationCountForTask(long taskId) {
        return jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",
                Long.class, taskId);
    }

    private long notificationRecipientCountForTask(long taskId) {
        return jdbc.queryForObject("select count(*) from notification_user nu "
                        + "join notification n on n.id=nu.notification_id "
                        + "where n.target_type='TASK' and n.target_id=?",
                Long.class, taskId);
    }

    private List<String> notificationRecipientSnapshot(long taskId) {
        return jdbc.queryForList("select concat_ws('|', nu.id, nu.notification_id, nu.user_id, "
                        + "nu.delivered_at, nu.read_at, nu.deleted_at) from notification_user nu "
                        + "join notification n on n.id=nu.notification_id "
                        + "where n.target_type='TASK' and n.target_id=? order by nu.id",
                String.class, taskId);
    }

    private List<String> taskUserSnapshot(long taskId) {
        return jdbc.queryForList("select concat_ws('|', task_id, user_id, disabled) from task_user "
                + "where task_id=? order by user_id", String.class, taskId);
    }

    private List<String> taskVersionSnapshot(long taskId) {
        return jdbc.queryForList("select concat_ws('|', id, version_no, recorded_at, actor_user_id, "
                + "action_code, content_hash) from task_version where task_id=? order by id",
                String.class, taskId);
    }

    private String taskStateSnapshot(long taskId) {
        return jdbc.queryForObject("select concat_ws('|', status, responsible_user_id, department_id, "
                        + "notification_revision, active_request_notification_id, completed_time) "
                        + "from task where id=?", String.class, taskId);
    }

    protected JsonNode deleteNotification(long id, Person actor) throws Exception {
        return ok(delete("/api/notifications/" + id).header("Authorization", token(actor)), null);
    }

    private java.sql.Timestamp notificationUserDeletedAt(long notificationId, long userId) {
        return jdbc.queryForObject(
                "select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, notificationId, userId);
    }

    private JsonNode replaceAssignees(long taskId, Person actor, List<Long> userIds) throws Exception {
        return ok(put("/api/tasks/" + taskId + "/assignees").header("Authorization", token(actor)),
                Map.of("userIds", userIds));
    }

    private JsonNode createTaskAs(String authorization, String label, Long departmentId,
                                  boolean includeDepartment, List<Long> assignees, Integer expected)
            throws Exception {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", taskName(label));
        body.put("detail", "真实业务路径：" + label);
        body.put("startTime", "2026-12-01T09:00:00+08:00");
        body.put("endTime", "2026-12-02T18:00:00+08:00");
        body.put("assigneeUserIds", assignees);
        if (includeDepartment) body.put("departmentId", departmentId);
        if (expected == null) {
            return ok(post("/api/tasks").header("Authorization", authorization), body);
        }
        return exchange(post("/api/tasks").header("Authorization", authorization), null, body, expected);
    }

    /** Explicitly seed legacy invalid responsibility after verifying the normal API blocks it. */
    private void legacyMoveAfterBlocked(Person person, Long departmentId) throws Exception {
        MockHttpServletRequestBuilder request = departmentId == null
                ? delete("/api/users/" + person.id() + "/department")
                : put("/api/users/" + person.id() + "/department");
        Object body = departmentId == null ? null : Map.of("departmentId", departmentId);
        JsonNode blocked = exchange(request, admin, body, 409);
        assertThat(blocked.path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        new TransactionTemplate(transactions).executeWithoutResult(status -> {
            organizationGuard.lock();
            jdbc.update("update app_user set department_id=?, team_id=null where user_id=?", departmentId, person.id());
            repair.repair(new com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.Change(
                    rootId, java.util.Set.of(person.id()), java.util.Set.of(), java.util.Set.of()));
        });
        tokens.remove(person.id());
    }
    private void legacyDepartureAfterBlocked(Person person) throws Exception {
        JsonNode blocked = exchange(post("/api/users/" + person.id() + "/disable"), admin, null, 409);
        assertThat(blocked.path("error").path("code").asText()).isEqualTo("STATE_CONFLICT");
        new TransactionTemplate(transactions).executeWithoutResult(status -> {
            organizationGuard.lock();
            jdbc.update("update app_user set status='DISABLED' where user_id=?", person.id());
            jdbc.update("delete from auth_session where user_id=?", person.id());
            repair.repair(new com.pandora.server.services.NotificationModule.OrganizationResourceRepairPort.Change(
                    rootId, java.util.Set.of(person.id()), java.util.Set.of(), java.util.Set.of()));
        });
        tokens.remove(person.id());
    }
    private void disable(Person person) throws Exception {
        ok(post("/api/users/" + person.id() + "/disable").header("Authorization", admin), null);
        tokens.remove(person.id());
    }

    private void restore(Person person) throws Exception {
        ok(post("/api/users/" + person.id() + "/restore").header("Authorization", admin), null);
        tokens.remove(person.id());
    }

    private long closedTask(World w) throws Exception {
        long taskId = createTask(w.employee(), "closed-task", List.of(w.employee().id()));
        assertThat(review(taskId, w.lead(), "ACCEPT").path("status").asText()).isEqualTo("IN_PROGRESS");
        assertThat(terminate(taskId, w.employee()).path("status").asText()).isEqualTo("TO_BE_CLOSED");
        assertThat(review(taskId, w.lead(), "ACCEPT").path("status").asText()).isEqualTo("CLOSED");
        return taskId;
    }

    protected void approveTaskForHandover(World world, long taskId) throws Exception {
        assertThat(review(taskId, world.lead(), "ACCEPT").path("status").asText())
                .isEqualTo("IN_PROGRESS");
    }

    protected long createTask(Person actor, String label, List<Long> assignees) throws Exception {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("name", taskName(label));
        body.put("detail", "真实业务路径：" + label);
        body.put("startTime", "2026-12-01T09:00:00+08:00");
        body.put("endTime", "2026-12-02T18:00:00+08:00");
        body.put("assigneeUserIds", assignees);
        JsonNode created = ok(post("/api/tasks").header("Authorization", token(actor)), body);
        return created.path("task").path("id").asLong();
    }

    private JsonNode taskDetail(long taskId, String authorization) throws Exception {
        return ok(get("/api/tasks/" + taskId).header("Authorization", authorization), null);
    }

    private JsonNode taskDetail(long taskId, Person actor) throws Exception {
        return taskDetail(taskId, token(actor));
    }

    private JsonNode attemptTaskDetail(long taskId, Person actor) throws Exception {
        return exchange(get("/api/tasks/" + taskId).header("Authorization", token(actor)), null, null, 403);
    }

    private JsonNode attemptEdit(long taskId, Person actor, String detail) throws Exception {
        return attemptTaskEdit(taskId, actor, detail, 403);
    }

    private JsonNode attemptTaskEdit(long taskId, Person actor, String detail, int expected) throws Exception {
        return exchange(put("/api/tasks/" + taskId).header("Authorization", token(actor)), null,
                Map.of("name", taskName("edited-" + detail), "detail", detail,
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"), expected);
    }

    private JsonNode editTask(long taskId, Person actor, String detail) throws Exception {
        return ok(put("/api/tasks/" + taskId).header("Authorization", token(actor)),
                Map.of("name", taskName("edited-" + detail), "detail", detail,
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"));
    }

    private JsonNode resubmit(long taskId, Person actor, String detail) throws Exception {
        return ok(post("/api/tasks/" + taskId + "/resubmit").header("Authorization", token(actor)),
                Map.of("name", taskName("resubmit-" + detail), "detail", detail,
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"));
    }

    private JsonNode attemptTaskResubmit(long taskId, Person actor, int expected) throws Exception {
        return exchange(post("/api/tasks/" + taskId + "/resubmit")
                        .header("Authorization", token(actor)),
                null, Map.of("name", taskName("attempt-resubmit"), "detail", "状态不允许时重提",
                        "startTime", "2026-12-01T09:00:00+08:00",
                        "endTime", "2026-12-02T18:00:00+08:00"), expected);
    }

    private JsonNode terminate(long taskId, Person actor) throws Exception {
        return ok(post("/api/tasks/" + taskId + "/terminate").header("Authorization", token(actor)), null);
    }

    private JsonNode review(long taskId, String authorization, String decision) throws Exception {
        return ok(post("/api/tasks/" + taskId + "/review").header("Authorization", authorization),
                Map.of("decision", decision));
    }

    private JsonNode review(long taskId, Person actor, String decision) throws Exception {
        return review(taskId, token(actor), decision);
    }

    private JsonNode attemptReview(long taskId, String authorization, String decision) throws Exception {
        return attemptTaskReview(taskId, authorization, decision, 403);
    }

    private JsonNode attemptReview(long taskId, Person actor, String decision) throws Exception {
        return attemptReview(taskId, token(actor), decision);
    }

    private JsonNode attemptTaskReview(long taskId, Person actor, String decision, int expected) throws Exception {
        return attemptTaskReview(taskId, token(actor), decision, expected);
    }

    private JsonNode attemptTaskReview(long taskId, String authorization, String decision,
                                       int expected) throws Exception {
        return exchange(post("/api/tasks/" + taskId + "/review").header("Authorization", authorization),
                null, Map.of("decision", decision), expected);
    }

    private JsonNode comment(long taskId, Person actor, String text) throws Exception {
        return ok(post("/api/comments").header("Authorization", token(actor)),
                Map.of("targetType", "TASK", "targetId", taskId, "comment", text));
    }

    private JsonNode userDetail(Person person) throws Exception {
        return ok(get("/api/users/" + person.id()).header("Authorization", admin), null);
    }

    private void assertSameOpenTask(long taskId, long request, long revision,
                                    long responsible, long department) throws Exception {
        JsonNode detail = taskDetail(taskId, admin);
        assertThat(detail.path("status").asText()).isEqualTo("PENDING_REVIEW");
        assertThat(detail.path("responsibleUserId").asLong()).isEqualTo(responsible);
        assertThat(detail.path("creatorId").asLong()).isEqualTo(responsible);
        assertThat(detail.path("departmentId").asInt()).isEqualTo(department);
        assertThat(activeRequestId(taskId)).isEqualTo(request);
        assertThat(notificationRevision(taskId)).isEqualTo(revision);
        assertThat(successionVersionCount(taskId)).isZero();
    }

    protected JsonNode readNotification(long id, Person actor) throws Exception {
        return ok(put("/api/notifications/" + id + "/read")
                .header("Authorization", token(actor)), null);
    }

    private java.sql.Timestamp notificationUserReadAt(long notificationId, long userId) {
        return jdbc.queryForObject("select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, notificationId, userId);
    }

    private long notificationUserCount(long notificationId, long userId) {
        return jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class, notificationId, userId);
    }

    private long taskUserCount(long taskId, long userId) {
        return jdbc.queryForObject("select count(*) from task_user where task_id=? and user_id=?",
                Long.class, taskId, userId);
    }

    private void assertAttemptStatus(JsonNode response, String code) {
        assertThat(response.path("error").path("code").asText()).isEqualTo(code);
    }

    private long findRequestId(long taskId, Person actor) throws Exception {
        return findRequestId(taskId, token(actor));
    }

    private long findRequestId(long taskId, String authorization) throws Exception {
        JsonNode page = notificationPage(authorization);
        for (JsonNode item : page.path("items")) {
            String event = item.path("eventType").asText();
            if (!event.equals("TASK_REVIEW_REQUESTED") && !event.equals("TASK_CLOSE_REQUESTED")) continue;
            long id = item.path("id").asLong();
            JsonNode detail = notificationDetail(id, authorization);
            if (detail.path("targetId").asLong() == taskId
                    && "OPEN".equals(detail.path("resolutionState").asText())) {
                return id;
            }
        }
        throw new AssertionError("未找到任务 " + taskId + " 的当前开放请求");
    }

    protected long findNotificationId(long taskId, Person actor, String eventType) throws Exception {
        return findNotificationId(taskId, token(actor), eventType);
    }

    private long findNotificationId(long taskId, String authorization, String eventType) throws Exception {
        JsonNode page = notificationPage(authorization);
        for (JsonNode item : page.path("items")) {
            if (!eventType.equals(item.path("eventType").asText())) continue;
            long id = item.path("id").asLong();
            JsonNode detail = notificationDetail(id, authorization);
            if (detail.path("targetId").asLong() == taskId) return id;
        }
        throw new AssertionError("未找到任务 " + taskId + " 的通知 " + eventType);
    }

    private JsonNode notificationPage(Person actor) throws Exception {
        return notificationPage(token(actor));
    }

    private JsonNode notificationPage(String authorization) throws Exception {
        return ok(get("/api/notifications").header("Authorization", authorization)
                .param("page", "0").param("size", "100"), null);
    }

    private JsonNode notificationDetail(long id, Person actor) throws Exception {
        return notificationDetail(id, token(actor));
    }

    private JsonNode notificationDetail(long id, String authorization) throws Exception {
        return ok(get("/api/notifications/" + id).header("Authorization", authorization), null);
    }

    protected boolean pageContainsNotification(Person actor, long notificationId) throws Exception {
        return pageContainsNotification(token(actor), notificationId);
    }

    private boolean pageContainsNotification(String authorization, long notificationId) throws Exception {
        for (JsonNode item : notificationPage(authorization).path("items")) {
            if (item.path("id").asLong() == notificationId) return true;
        }
        return false;
    }

    private List<Long> notificationRecipients(long notificationId) {
        return jdbc.queryForList("select user_id from notification_user where notification_id=? order by user_id",
                Long.class, notificationId);
    }

    private long activeRequestId(long taskId) {
        Long value = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, taskId);
        return value == null ? 0 : value;
    }

    private long notificationRevision(long taskId) {
        return jdbc.queryForObject("select notification_revision from task where id=?", Long.class, taskId);
    }

    private long successionVersionCount(long taskId) {
        return jdbc.queryForObject("select count(*) from task_version where task_id=? "
                + "and action_code='TASK_RESPONSIBLE_SUCCESSION'", Long.class, taskId);
    }

    protected String token(Person person) throws Exception {
        String existing = tokens.get(person.id());
        if (existing != null) return existing;
        String issued = "Bearer " + loginField(person.username(), person.password());
        tokens.put(person.id(), issued);
        return issued;
    }

    private String loginAdmin(String username, String password) throws Exception {
        return ok(post("/api/admin/auth/login"), Map.of("username", username, "password", password))
                .path("token").asText();
    }

    private String loginField(String username, String password) throws Exception {
        return ok(post("/api/auth/login"), Map.of("username", username, "password", password))
                .path("token").asText();
    }

    private long ensureIdentity(String username, String realName, Position position, String password) {
        return new TransactionTemplate(transactions).execute(status -> {
            User user = users.findByUsername(username).orElse(null);
            if (user == null && position == Position.ADMIN) {
                // 单管理员约束：接管既有当前管理员，而不是插入第二行。
                List<Long> admins = jdbc.queryForList(
                        "select user_id from app_user where position_name='管理员' "
                                + "and legacy_admin=false order by user_id limit 1",
                        Long.class);
                if (!admins.isEmpty()) {
                    user = users.findById(admins.get(0)).orElse(null);
                }
            }
            if (user == null) {
                user = new User(username, realName, position);
            } else if (position == Position.ADMIN) {
                user.setUsername(username);
            }
            user.setRealName(realName);
            user.setPosition(position);
            user.setStatus(AccountStatus.ENABLED);
            User saved = users.saveWithPassword(user, password);
            return saved.getId();
        });
    }

    private static String randomPassword() {
        return "Path-" + UUID.randomUUID();
    }

    private String taskName(String label) {
        return TASK_PREFIX + suffix + "-" + label;
    }

    protected JsonNode ok(MockHttpServletRequestBuilder request, Object body) throws Exception {
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        }
        MvcResult result = mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn();
        JsonNode root = json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(root.path("success").asBoolean()).isTrue();
        return root.path("data");
    }

    protected JsonNode exchange(MockHttpServletRequestBuilder request, String authorization,
                              Object body, int expected) throws Exception {
        if (authorization != null) request.header("Authorization", authorization);
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        }
        MvcResult result = mvc.perform(request).andExpect(status().is(expected)).andReturn();
        JsonNode root = json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
        if (expected >= 200 && expected < 300 && root.path("success").asBoolean()) {
            return root.path("data");
        }
        return root;
    }

    private void assertForbidden(JsonNode response) {
        assertThat(response.path("error").path("code").asText()).isEqualTo("FORBIDDEN");
    }

    private static String placeholders(int count) {
        return String.join(",", java.util.Collections.nCopies(count, "?"));
    }

    protected record Person(long id, String username, String password, long departmentId) {
    }

    protected record World(long deptId, Person head, long teamId, Person lead, Person employee) {
    }
}
