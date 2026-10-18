package com.pandora.server.tests;

import com.pandora.server.repositories.UserRepository;
import com.pandora.server.schema.Position;
import com.pandora.server.schema.User;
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

import java.util.Map;
import java.util.UUID;
import java.time.Clock;
import java.time.LocalDate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 真实凭据贯穿用户、目标、任务和组织模块；不替换认证或外部事实端口。 */
@SpringBootTest(properties = {"spring.config.import=", "pandora.ai.base-url=", "pandora.ai.api-key=", "pandora.ai.model="})
@AutoConfigureMockMvc
@ActiveProfiles("test")
class FrontendCredentialFlowMysqlTest {
    @DynamicPropertySource
    static void database(DynamicPropertyRegistry properties) {
        String name = System.getenv().getOrDefault("TEST_DB_NAME", "pandora_test");
        if (!name.startsWith("pandora_test")) throw new IllegalStateException("Requires an isolated test database");
        String host = System.getenv().getOrDefault("DB_HOST", "127.0.0.1");
        String port = System.getenv().getOrDefault("DB_PORT", "3306");
        properties.add("spring.datasource.url", () -> "jdbc:mysql://" + host + ":" + port + "/" + name
                + "?characterEncoding=UTF-8&connectionTimeZone=Asia/Shanghai&sslMode=DISABLED&allowPublicKeyRetrieval=true");
        properties.add("spring.datasource.username", () -> System.getenv().getOrDefault("DB_USER", "root"));
        properties.add("spring.datasource.password", () -> System.getenv().getOrDefault("DB_PASSWORD", ""));
    }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired UserRepository users;
    @Autowired PlatformTransactionManager transactions;
    @Autowired Clock clock;
    @Autowired JdbcTemplate jdbc;
    private String suffix;

    /** HTTP 写入有独立提交，不能靠测试外层事务回滚；只清理本例拥有的随机标识。 */
    @AfterEach
    void removeOwnedFixtures() {
        if (suffix == null) return;
        String database = jdbc.queryForObject("select database()", String.class);
        if (database == null || !database.startsWith("pandora_test")) {
            throw new IllegalStateException("Fixture cleanup requires an isolated test database");
        }
        String ownedUsers = "select user_id from app_user where username in (?, ?)";
        String admin = "api_admin_" + suffix;
        String staff = "api_staff_" + suffix;
        new TransactionTemplate(transactions).executeWithoutResult(status -> {
            jdbc.update("delete from task_user where user_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from task where creator_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from ai_report where holder_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from journal where creator_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from goal where creator_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from user_team where user_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from team where team_name = ?", "接口验收团队" + suffix);
            jdbc.update("delete from user_department where user_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from department where dept_name = ?", "接口验收部门" + suffix);
            jdbc.update("delete from auth_session where user_id in (" + ownedUsers + ")", admin, staff);
            jdbc.update("delete from app_user where username in (?, ?)", admin, staff);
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
        new TransactionTemplate(transactions).execute(status ->
                users.saveWithPassword(new User(username, "接口验收管理员", Position.ADMIN), password));

        JsonNode adminLogin = ok(post("/api/admin/auth/login"), Map.of("username", username, "password", password));
        assertThat(adminLogin.path("adminAdmission").asText()).isEqualTo("GRANTED");
        String admin = "Bearer " + adminLogin.path("token").asText();
        ok(get("/api/admin/auth/me").header("Authorization", admin), null);

        JsonNode created = ok(post("/api/users").header("Authorization", admin), Map.of(
                "username", "api_staff_" + suffix, "realName", "接口验收员工", "position", "员工"));
        long staffId = created.path("userId").asLong();
        String staffPassword = created.path("initialPassword").asText();
        JsonNode staffLogin = ok(post("/api/auth/login"), Map.of(
                "username", created.path("username").asText(), "password", staffPassword));
        String staff = "Bearer " + staffLogin.path("token").asText();
        exchange(post("/api/admin/auth/login"), Map.of(
                "username", created.path("username").asText(), "password", staffPassword), 403);
        assertThat(ok(get("/api/profile").header("Authorization", staff), null).path("userId").asLong()).isEqualTo(staffId);

        long departmentId = ok(post("/api/departments").header("Authorization", admin),
                Map.of("deptName", "接口验收部门" + suffix)).path("deptId").asLong();
        ok(post("/api/user-departments").header("Authorization", admin),
                Map.of("userId", staffId, "deptId", departmentId));
        long teamId = ok(post("/api/teams").header("Authorization", admin),
                Map.of("teamName", "接口验收团队" + suffix, "deptId", departmentId, "leaderId", staffId)).path("teamId").asLong();
        ok(post("/api/teams/" + teamId + "/members").header("Authorization", admin), Map.of("userId", staffId));
        assertThat(ok(get("/api/teams/" + teamId).header("Authorization", admin), null).path("leaderName").asText())
                .isEqualTo("接口验收员工");
        assertThat(ok(get("/api/teams/" + teamId + "/members").header("Authorization", admin), null).path("total").asLong())
                .isGreaterThanOrEqualTo(1);

        long goalId = ok(post("/api/goals").header("Authorization", admin), Map.of("content", "接口验收目标")).path("id").asLong();
        assertThat(ok(get("/api/goals/" + goalId).header("Authorization", staff), null).path("content").asText()).isEqualTo("接口验收目标");

        String journalContent = "当天工作\n已完成接口联调\n\n未来计划\n继续验证原文保存与分析失败。";
        String today = LocalDate.now(clock).toString();
        JsonNode journalFailure = exchange(put("/api/journals/daily").header("Authorization", staff),
                Map.of("creatorId", staffId, "date", today, "content", journalContent), 502);
        assertThat(journalFailure.path("success").asBoolean()).isFalse();
        assertThat(journalFailure.path("data").path("saved").asBoolean()).isTrue();
        assertThat(journalFailure.path("data").path("generation").path("success").asBoolean()).isFalse();
        long journalId = journalFailure.path("data").path("journal").path("id").asLong();
        assertThat(ok(get("/api/journals/" + journalId).header("Authorization", staff), null).path("content").asText())
                .isEqualTo(journalContent);
        JsonNode report = ok(get("/api/ai/reports").header("Authorization", staff), null);
        assertThat(report.path("status").asText()).isEqualTo("ABSENT");
        assertThat(report.path("lastAttempt").isNull()).isFalse();

        JsonNode submission = ok(post("/api/tasks").header("Authorization", staff), Map.of(
                "name", "接口验收任务", "detail", "通过真实会话提交", "startTime", "2026-10-18T09:00:00", "endTime", "2026-10-19T09:00:00"));
        long taskId = submission.path("task").path("id").asLong();
        assertThat(submission.path("task").path("status").asText()).isEqualTo("PENDING_REVIEW");
        ok(post("/api/tasks/" + taskId + "/review").header("Authorization", admin), Map.of("decision", "ACCEPT"));
        assertThat(ok(get("/api/tasks/" + taskId).header("Authorization", staff), null).path("status").asText()).isEqualTo("IN_PROGRESS");
        ok(delete("/api/tasks/" + taskId).header("Authorization", admin), null);
        exchange(get("/api/tasks/" + taskId).header("Authorization", staff), null, 404);

        ok(post("/api/users/" + staffId + "/password-reset").header("Authorization", admin), null);
        exchange(get("/api/profile").header("Authorization", staff), null, 401);
        ok(post("/api/auth/logout").header("Authorization", admin), null);
        exchange(get("/api/users/active-count").header("Authorization", admin), null, 401);
    }
}
