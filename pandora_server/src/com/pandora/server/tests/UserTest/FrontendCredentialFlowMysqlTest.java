package com.pandora.server.tests.UserTest;

import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.AfterEach;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 真实凭据贯穿用户、目标、任务和组织模块；不替换认证或外部事实端口。 */
@SpringBootTest(properties = {"spring.config.import=", "pandora.ai.base-url=", "pandora.ai.api-key=", "pandora.ai.model="})
@AutoConfigureMockMvc
@ActiveProfiles("test")
public class FrontendCredentialFlowMysqlTest {
    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test");
        if (!name.startsWith("pandora_test")) throw new IllegalStateException("Requires an isolated test database");
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        properties.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=UTC&forceConnectionTimeZoneToSession=true&sslMode=DISABLED&allowPublicKeyRetrieval=true");
        properties.add("spring.datasource.username", () -> System.getenv().getOrDefault("DB_USER", "root"));
        properties.add("spring.datasource.password", () -> System.getenv().getOrDefault("DB_PASSWORD", ""));
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PlatformTransactionManager transactions;
    @Autowired BusinessDate businessDates;
    @Autowired JdbcTemplate jdbc;
    @MockitoBean EmployeeContractAttachments attachments;
    private String suffix;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }
    private Long previousAdminId;

    @AfterEach
    void restoreExistingAdministrator() {
        if (previousAdminId != null) {
            jdbc.update("update app_user set position_name = ? where username = ?", "员工", "api_admin_" + suffix);
            jdbc.update("update app_user set position_name = ? where user_id = ?", "管理员", previousAdminId);
        }
    }

    /** HTTP 写入有独立提交，不能靠测试外层事务回滚；只清理本例拥有的随机标识。 */
    @AfterEach
    void removeOwnedFixtures() {
        if (suffix == null) return;
        String database = jdbc.queryForObject("select database()", String.class);
        if (database == null || !database.startsWith("pandora_test")) {
            throw new IllegalStateException("Fixture cleanup requires an isolated test database");
        }
        String ownedUsers = "select user_id from app_user where username in (?, ?, ?)";
        String admin = "api_admin_" + suffix;
        String staff = "api_staff_" + suffix;
        String teamLead = "api_teamlead_" + suffix;
        new TransactionTemplate(transactions).executeWithoutResult(status -> {
            jdbc.update("delete from task_user where user_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from task where creator_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from ai_report where holder_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from journal where creator_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from goal where creator_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from team where team_name = ?", "接口验收团队" + suffix);
            jdbc.update("delete from department where dept_name = ?", "接口验收部门" + suffix);
            jdbc.update("delete from auth_session where user_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from employee_contract where user_id in (" + ownedUsers + ")", admin, staff, teamLead);
            jdbc.update("delete from app_user where username in (?, ?, ?)", admin, staff, teamLead);
        });
    }

    private JsonNode exchange(MockHttpServletRequestBuilder request, Object body, int expected) throws Exception {
        if (body != null) request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        var response = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse();
        return json.readTree(response.getContentAsByteArray());
    }

    private JsonNode ok(MockHttpServletRequestBuilder request, Object body) throws Exception {
        if (body != null) request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        var result = mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn().getResponse();
        JsonNode response = json.readTree(result.getContentAsByteArray());
        assertThat(response.path("success").asBoolean()).isTrue();
        return response.path("data");
    }

    @Test
    void realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout() throws Exception {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        String username = "api_admin_" + suffix;
        String password = "Test-" + UUID.randomUUID();
        previousAdminId = new TransactionTemplate(transactions).execute(status -> {
            Long existing = jdbc.query("select user_id from app_user where position_name = ? for update",
                    rows -> rows.next() ? rows.getLong(1) : null, "管理员");
            if (existing != null) {
                jdbc.update("update app_user set position_name = ? where user_id = ?", "员工", existing);
            }
            users.saveWithPassword(new User(username, "接口验收管理员", Position.ADMIN), password);
            return existing;
        });

        JsonNode adminLogin = ok(post("/api/admin/auth/login"), Map.of("username", username, "password", password));
        assertThat(adminLogin.path("adminAdmission").asText()).isEqualTo("GRANTED");
        String admin = "Bearer " + adminLogin.path("token").asText();
        ok(get("/api/admin/auth/me").header("Authorization", admin), null);

        JsonNode created = ok(post("/api/users").header("Authorization", admin), Map.of(
                "username", "api_staff_" + suffix, "realName", "接口验收员工",
                "idCard", TestIdCards.next(),
                "contract", OnboardingContractTestSupport.contractPayload()));
        long staffId = created.path("userId").asLong();
        String staffPassword = created.path("initialPassword").asText();
        JsonNode staffLogin = ok(post("/api/auth/login"), Map.of(
                "username", created.path("username").asText(), "password", staffPassword));
        String staff = "Bearer " + staffLogin.path("token").asText();
        exchange(post("/api/admin/auth/login"), Map.of(
                "username", created.path("username").asText(), "password", staffPassword), 403);
        exchange(get("/api/admin/auth/me").header("Authorization", staff), null, 403);
        assertThat(ok(get("/api/profile").header("Authorization", staff), null).path("userId").asLong()).isEqualTo(staffId);

        long departmentId = ok(post("/api/departments").header("Authorization", admin),
                Map.of("deptName", "接口验收部门" + suffix)).path("deptId").asLong();
        ok(put("/api/users/" + staffId + "/department").header("Authorization", admin), Map.of("departmentId", departmentId));

        // 团队负责人按规定只能是团队长；员工 staff 只作为团队成员，不担任负责人。
        JsonNode teamLeadCreated = ok(post("/api/users").header("Authorization", admin), Map.of(
                "username", "api_teamlead_" + suffix, "realName", "接口验收团队长",
                "idCard", TestIdCards.next(),
                "contract", OnboardingContractTestSupport.contractPayload()));
        long teamLeadId = teamLeadCreated.path("userId").asLong();
        String teamLeadPassword = teamLeadCreated.path("initialPassword").asText();
        JsonNode teamLeadLogin = ok(post("/api/auth/login"), Map.of(
                "username", teamLeadCreated.path("username").asText(), "password", teamLeadPassword));
        String teamLead = "Bearer " + teamLeadLogin.path("token").asText();
        ok(put("/api/users/" + teamLeadId + "/department").header("Authorization", admin), Map.of("departmentId", departmentId));

        long teamId = ok(post("/api/teams").header("Authorization", admin),
                Map.of("teamName", "接口验收团队" + suffix, "deptId", departmentId)).path("teamId").asLong();
        ok(put("/api/teams/" + teamId + "/leader").header("Authorization", admin), Map.of("userId", teamLeadId));
        ok(put("/api/users/" + staffId + "/team").header("Authorization", admin), Map.of("teamId", teamId));

        JsonNode teamDetail = ok(get("/api/teams/" + teamId).header("Authorization", admin), null);
        assertThat(teamDetail.path("leaderId").asLong()).isEqualTo(teamLeadId);
        assertThat(teamDetail.path("leaderName").asText()).isEqualTo("接口验收团队长");
        JsonNode teamMembers = ok(get("/api/users").param("teamId", Long.toString(teamId)).header("Authorization", admin), null);
        assertThat(teamMembers.path("total").asLong()).isGreaterThanOrEqualTo(1);
        List<Long> memberIds = new ArrayList<>();
        teamMembers.path("items").forEach(item -> memberIds.add(item.path("userId").asLong()));
        assertThat(memberIds).contains(staffId);

        long goalId = ok(post("/api/goals").header("Authorization", admin), Map.of("content", "接口验收目标")).path("id").asLong();
        assertThat(ok(get("/api/goals/" + goalId).header("Authorization", staff), null).path("content").asText()).isEqualTo("接口验收目标");

        String journalContent = "当天工作\n已完成接口联调\n\n未来计划\n继续验证原文保存与分析失败。";
        String today = businessDates.today().toString();
        JsonNode journalSaved = ok(put("/api/journals/daily").header("Authorization", staff),
                Map.of("creatorId", staffId, "date", today, "content", journalContent));
        assertThat(journalSaved.path("saved").asBoolean()).isTrue();
        assertThat(journalSaved.path("generation").path("accepted").asBoolean()).isTrue();
        assertThat(journalSaved.path("generation").path("state").asText()).isEqualTo("IN_PROGRESS");
        assertThat(journalSaved.path("generation").path("report").isNull()).isTrue();
        long journalId = journalSaved.path("journal").path("id").asLong();
        assertThat(ok(get("/api/journals/" + journalId).header("Authorization", staff), null).path("content").asText())
                .isEqualTo(journalContent);

        // AI 配置为空时后台任务会失败；等待报告读取呈现 FAILED，而不是假设同步 502。
        JsonNode report = awaitReportOutcome(staff, staffId, today, "FAILED", 10_000L);
        assertThat(report.path("status").asText()).isEqualTo("ABSENT");
        assertThat(report.path("lastAttempt").path("outcome").asText()).isEqualTo("FAILED");
        assertThat(report.path("lastAttempt").path("reason").asText()).isNotBlank();
        assertThat(report.path("canRetry").asBoolean()).isTrue();

        JsonNode submission = ok(post("/api/tasks").header("Authorization", staff), Map.of(
                "name", "接口验收任务", "detail", "通过真实会话提交", "startTime", "2026-10-18T09:00:00+08:00", "endTime", "2026-10-19T09:00:00+08:00",
                "assigneeUserIds", java.util.List.of(staffId)));
        long taskId = submission.path("task").path("id").asLong();
        assertThat(submission.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        ok(post("/api/tasks/" + taskId + "/review").header("Authorization", teamLead), Map.of("decision", "ACCEPT"));
        assertThat(ok(get("/api/tasks/" + taskId).header("Authorization", staff), null).path("status").asText()).isEqualTo("IN_PROGRESS");
        // 负责人申请终止后，由当前唯一审核人完成验收；任务保留可读，独立删除入口已退役。
        ok(post("/api/tasks/" + taskId + "/terminate").header("Authorization", staff), null);
        ok(post("/api/tasks/" + taskId + "/review").header("Authorization", teamLead), Map.of("decision", "ACCEPT"));
        assertThat(ok(get("/api/tasks/" + taskId).header("Authorization", staff), null).path("status").asText()).isEqualTo("CLOSED");
        exchange(delete("/api/tasks/" + taskId).header("Authorization", teamLead), null, 405);

        ok(post("/api/users/" + staffId + "/password-reset").header("Authorization", admin), null);
        exchange(get("/api/profile").header("Authorization", staff), null, 401);
        ok(post("/api/auth/logout").header("Authorization", admin), null);
        exchange(get("/api/users/active-count").header("Authorization", admin), null, 401);

        String beforeChange = "Bearer " + ok(post("/api/admin/auth/login"), Map.of(
                "username", username, "password", password)).path("token").asText();
        String newPassword = "Test-" + UUID.randomUUID();
        ok(put("/api/profile/password").header("Authorization", beforeChange),
                Map.of("currentPassword", password, "newPassword", newPassword));
        exchange(get("/api/admin/auth/me").header("Authorization", beforeChange), null, 401);
        exchange(post("/api/admin/auth/login"), Map.of("username", username, "password", password), 401);
        String afterChange = "Bearer " + ok(post("/api/admin/auth/login"), Map.of(
                "username", username, "password", newPassword)).path("token").asText();
        ok(get("/api/users/active-count").header("Authorization", afterChange), null);
        jdbc.update("update app_user set position_name = ? where username = ?", "员工", username);
        exchange(get("/api/admin/auth/me").header("Authorization", afterChange), null, 403);
        exchange(get("/api/users/active-count").header("Authorization", afterChange), null, 403);
    }

    @Test
    void adminBusinessDenialKeepsWebAdmission() throws Exception {
        suffix = UUID.randomUUID().toString().replace("-", "").substring(0, 12);
        String username = "api_admin_" + suffix;
        String password = "Test-" + UUID.randomUUID();
        previousAdminId = new TransactionTemplate(transactions).execute(status -> {
            Long existing = jdbc.query("select user_id from app_user where position_name = ? for update",
                    rows -> rows.next() ? rows.getLong(1) : null, "管理员");
            if (existing != null) {
                jdbc.update("update app_user set position_name = ? where user_id = ?", "员工", existing);
            }
            users.saveWithPassword(new User(username, "接口验收管理员", Position.ADMIN), password);
            return existing;
        });

        JsonNode login = ok(post("/api/admin/auth/login"), Map.of("username", username, "password", password));
        assertThat(login.path("adminAdmission").asText()).isEqualTo("GRANTED");
        String admin = "Bearer " + login.path("token").asText();

        JsonNode denied = exchange(post("/api/customers").header("Authorization", admin),
                Map.of("name", "接口验收客户" + suffix, "customerType", "ENTERPRISE"), 403);
        assertThat(denied.path("error").path("code").asText()).isEqualTo("FORBIDDEN");
        assertThat(denied.path("error").path("fields").has("adminAdmission")).isFalse();

        ok(get("/api/admin/auth/me").header("Authorization", admin), null);
    }

    /**
     * 有界等待报告后台任务的终态；每 50ms 读取一次，超时抛出带最后响应的失败。
     * 不依赖固定长 sleep，也不把 IN_PROGRESS 当作已生成。
     */
    private JsonNode awaitReportOutcome(String token, long holderId, String date,
                                        String expectedOutcome, long timeoutMillis) throws Exception {
        long deadline = System.nanoTime() + timeoutMillis * 1_000_000L;
        JsonNode latest = null;
        while (System.nanoTime() < deadline) {
            latest = ok(get("/api/ai/reports")
                    .header("Authorization", token)
                    .param("holderId", Long.toString(holderId))
                    .param("date", date), null);
            if (expectedOutcome.equals(latest.path("lastAttempt").path("outcome").asText())) {
                return latest;
            }
            Thread.sleep(50L);
        }
        throw new AssertionError("报告未在 " + timeoutMillis + "ms 内达到 " + expectedOutcome
                + "，最后响应=" + latest);
    }
}
