package com.pandora.server.tests;

import com.pandora.server.requests.AuditDetail;
import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.TaskEditRequest;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.AuditAction;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AuditDetailsCodec;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalWriter;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;

/**
 * 结构化详情的真实落库内容：关键动作具备有界字段，不出现 before/after 或原始载荷。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditDetailsMysqlTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class AuditDetailsMysqlTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock detailsFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-22T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired UserService userService;
    @Autowired TaskService taskService;
    @Autowired JournalWriter journalWriter;
    @Autowired CommentService commentService;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;

    private final Set<Long> fixtureUsers = ConcurrentHashMap.newKeySet();

    private com.pandora.server.services.PermissionEvaluator.UserFact user(Role role) {
        var user = users.create(role);
        TestDatabaseFixtures.upsertUser(jdbc, user.id(),
                "details-" + user.id() + "-" + UUID.randomUUID().toString().substring(0, 8),
                "详情测试" + user.id(), positionLabel(role));
        fixtureUsers.add(user.id());
        return user;
    }

    private static String positionLabel(Role role) {
        return switch (role) {
            case ADMIN -> "管理员";
            case FOUNDER -> "创始人";
            case DEPARTMENT_HEAD -> "部门老总";
            case TEAM_LEAD -> "团队长";
            case EMPLOYEE -> "员工";
        };
    }

    @AfterEach
    void cleanup() {
        users.clearActor();
        if (fixtureUsers.isEmpty()) {
            return;
        }
        TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
        String placeholders = String.join(",", java.util.Collections.nCopies(fixtureUsers.size(), "?"));
        Object[] ids = fixtureUsers.toArray();
        jdbc.update("delete from task_user where user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from task_user where task_id in "
                + "(select id from task where creator_id in (" + placeholders + "))", ids);
        jdbc.update("delete from task where creator_id in (" + placeholders + ")", ids);
        jdbc.update("delete from comment where creator_id in (" + placeholders + ")", ids);
        jdbc.update("delete from journal where creator_id in (" + placeholders + ")", ids);
        jdbc.update("delete from business_audit_log where actor_user_id in (" + placeholders + ")", ids);
        jdbc.update("delete from app_user where user_id in (" + placeholders + ")", ids);
        fixtureUsers.clear();
    }

    private String details(AuditAction action, long targetId) {
        return jdbc.queryForObject(
                "select details from business_audit_log where action_code=? and target_id=? "
                        + "order by id desc limit 1", String.class, action.name(), targetId);
    }

    private AuditDetail detail(AuditAction action, long targetId, String key) {
        return AuditDetailsCodec.decode(details(action, targetId)).stream()
                .filter(entry -> entry.key().equals(key))
                .findFirst().orElseThrow();
    }

    @Test void perActionDetailsIncludeChangedFieldsWithoutBeforeAfter() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);

        var created = userService.create(admin, new UserDtos.CreateRequest(
                "details-user-" + UUID.randomUUID(), "详情用户", null, null, null,
                "员工", null, null));
        fixtureUsers.add(created.userId());
        userService.update(admin, created.userId(), new UserDtos.UpdateRequest(
                "详情用户二", null, null, null, "员工", null, null));
        String profileDetails = details(AuditAction.USER_UPDATE, created.userId());
        assertTrue(profileDetails.contains("changedFields"));
        assertFalse(profileDetails.contains("before"));
        assertFalse(profileDetails.contains("after"));

        var task = taskService.create(admin.id(), createRequest("详情任务", "详情", at(1), at(5),
                List.of())).task();
        taskService.edit(admin.id(), task.id(), new TaskEditRequest(
                "详情任务改", "详情",
                OffsetDateTime.ofInstant(at(1).toInstant(java.time.ZoneOffset.ofHours(8)),
                        java.time.ZoneOffset.ofHours(8)),
                OffsetDateTime.ofInstant(at(6).toInstant(java.time.ZoneOffset.ofHours(8)),
                        java.time.ZoneOffset.ofHours(8))));
        String taskDetails = details(AuditAction.TASK_UPDATE, task.id());
        assertTrue(taskDetails.contains("title"));
        assertTrue(taskDetails.contains("status"));
        assertFalse(taskDetails.contains("before"));
        assertFalse(taskDetails.contains("after"));
        assertTrue(AuditDetailsCodec.decode(taskDetails).size() >= 2);

        LocalDate yesterday = dates.today().minusDays(1);
        long journal = journalWriter.save(employee, employee.id(), yesterday,
                "补写内容摘要-" + UUID.randomUUID()).id();
        String journalDetails = details(AuditAction.JOURNAL_BACKFILL, journal);
        assertTrue(journalDetails.contains("businessDate"));
        assertTrue(journalDetails.contains("contentSummary"));
        assertFalse(journalDetails.contains("原文全文"));
    }

    @Test void contentSummaryCapsAt80AndMarksTruncation() {
        var admin = user(Role.ADMIN);
        var employee = user(Role.EMPLOYEE);
        LocalDate today = dates.today();

        long journal80 = journalWriter.save(employee, employee.id(), today,
                "日".repeat(80)).id();
        long journal81 = journalWriter.save(admin, admin.id(), today,
                "日".repeat(81)).id();

        AuditDetail journalSummary80 = detail(AuditAction.JOURNAL_CREATE, journal80,
                "contentSummary");
        AuditDetail journalSummary81 = detail(AuditAction.JOURNAL_CREATE, journal81,
                "contentSummary");
        assertEquals(80, ((String) journalSummary80.value())
                .codePointCount(0, ((String) journalSummary80.value()).length()));
        assertFalse(journalSummary80.truncated());
        assertEquals(80, ((String) journalSummary81.value())
                .codePointCount(0, ((String) journalSummary81.value()).length()));
        assertTrue(journalSummary81.truncated());

        long comment80 = commentService.create(admin, new CommentWrite(
                TargetType.JOURNAL, journal81, "评".repeat(80))).commentId();
        long comment81 = commentService.create(admin, new CommentWrite(
                TargetType.JOURNAL, journal81, "评".repeat(81))).commentId();
        AuditDetail commentSummary80 = detail(AuditAction.COMMENT_CREATE, comment80,
                "contentSummary");
        AuditDetail commentSummary81 = detail(AuditAction.COMMENT_CREATE, comment81,
                "contentSummary");
        assertEquals(80, ((String) commentSummary80.value())
                .codePointCount(0, ((String) commentSummary80.value()).length()));
        assertFalse(commentSummary80.truncated());
        assertEquals(80, ((String) commentSummary81.value())
                .codePointCount(0, ((String) commentSummary81.value()).length()));
        assertTrue(commentSummary81.truncated());
    }
}
