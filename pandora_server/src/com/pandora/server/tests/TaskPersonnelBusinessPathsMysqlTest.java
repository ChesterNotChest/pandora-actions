package com.pandora.server.tests;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeAll;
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
class TaskPersonnelBusinessPathsMysqlTest {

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

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcTemplate jdbc;
    @Autowired UserRepository users;
    @Autowired PlatformTransactionManager transactions;

    private long rootId;
    private long founderId;
    private String rootPassword;
    private String founderPassword;
    private String admin;
    private String founder;
    private String suffix;
    private final Map<Long, String> tokens = new LinkedHashMap<>();

    @BeforeAll
    void bootstrapIdentities() throws Exception {
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        rootPassword = randomPassword();
        founderPassword = randomPassword();
        rootId = ensureIdentity(ROOT_USERNAME, "系统管理员", Position.ADMIN, rootPassword);
        founderId = ensureIdentity(FOUNDER_USERNAME, "创始人", Position.FOUNDER, founderPassword);
        admin = "Bearer " + loginAdmin(ROOT_USERNAME, rootPassword);
        founder = "Bearer " + loginField(FOUNDER_USERNAME, founderPassword);
        assertThat(rootId).isPositive();
        assertThat(founderId).isPositive();
    }

    @AfterAll
    void removeBootstrapSessions() {
        if (rootId > 0) jdbc.update("delete from auth_session where user_id=?", rootId);
        if (founderId > 0) jdbc.update("delete from auth_session where user_id=?", founderId);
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

        disable(w.employee());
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
        disable(w.employee());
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

        assignDepartment(w.employee(), headB.departmentId());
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

        clearDepartment(w.employee());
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

        disable(employee);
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
        assertThat(readNotification(request, w.lead()).path("readAt").isNull()).isFalse();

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
        assertThat(notificationUserReadAt(request, w.lead().id())).isNotNull();
        assertThat(notificationUserCount(request, w.lead().id())).isEqualTo(1);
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

        disable(w.employee());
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
    @DisplayName("普通关联人跨部门调走并任新团队长后自己和新下属都不能凭新组织锚点查看原任务，回原部门后保留的普通关联恢复查看且任务负责人始终不变")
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

        disable(w.employee());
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

    // ── HTTP 业务入口夹具：除 root/创始人身份引导外，全部经真实接口 ──

    private void beginTest() {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 10);
        tokens.clear();
    }

    private World world(boolean withTeam) throws Exception {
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

    private Person createPerson(String label) throws Exception {
        String username = "bp_" + suffix + "_" + label;
        JsonNode created = ok(post("/api/users").header("Authorization", admin), Map.of(
                "username", username,
                "realName", "路径人员",
                "idCard", TestIdCards.next()));
        return new Person(created.path("userId").asLong(), created.path("username").asText(),
                created.path("initialPassword").asText(), 0);
    }

    private long createDepartment(String label) throws Exception {
        return ok(post("/api/departments").header("Authorization", admin),
                Map.of("deptName", "BP-" + suffix + "-" + label)).path("deptId").asLong();
    }

    private long createTeam(String label, long deptId) throws Exception {
        return ok(post("/api/teams").header("Authorization", admin),
                Map.of("teamName", "BP-" + suffix + "-" + label, "deptId", deptId)).path("teamId").asLong();
    }

    private void assignDepartment(Person person, long deptId) throws Exception {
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

    private void appointTeamLeader(long teamId, Person person) throws Exception {
        ok(put("/api/teams/" + teamId + "/leader").header("Authorization", admin),
                Map.of("userId", person.id()));
        tokens.remove(person.id());
    }

    private void clearTeamLeader(long teamId) throws Exception {
        ok(delete("/api/teams/" + teamId + "/leader").header("Authorization", admin), null);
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

    private long createTask(Person actor, String label, List<Long> assignees) throws Exception {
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

    private JsonNode readNotification(long id, Person actor) throws Exception {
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

    private long findNotificationId(long taskId, Person actor, String eventType) throws Exception {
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

    private boolean pageContainsNotification(Person actor, long notificationId) throws Exception {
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

    private String token(Person person) throws Exception {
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
            User user = users.findByUsername(username)
                    .orElseGet(() -> new User(username, realName, position));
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

    private JsonNode ok(MockHttpServletRequestBuilder request, Object body) throws Exception {
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        }
        MvcResult result = mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn();
        JsonNode root = json.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
        assertThat(root.path("success").asBoolean()).isTrue();
        return root.path("data");
    }

    private JsonNode exchange(MockHttpServletRequestBuilder request, String authorization,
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

    private record Person(long id, String username, String password, long departmentId) {
    }

    private record World(long deptId, Person head, long teamId, Person lead, Person employee) {
    }
}
