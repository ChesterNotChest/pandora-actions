package com.pandora.server.tests.AdminAuditLogTest;
import com.pandora.server.services.JournalWriteService;

import java.time.LocalDate;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.test.web.servlet.MockMvc;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalModule.JournalWriter;

import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.concurrent.atomic.AtomicLong;

import static org.hamcrest.Matchers.hasSize;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 系统日志读取合同：仅管理员、日期成对/最长 31 日、筛选分页同源、最小字段与只读。
 *
 * <p>使用固定 UTC 毫秒时钟，当前业务日为 2026-10-22（+08:00）。
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Import({ModuleTestConfiguration.class, AuditLogApiTest.FixedClockConfig.class})
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditLogApiTest {

    @TestConfiguration(proxyBeanMethods = false)
    static class FixedClockConfig {
        @Bean @Primary
        Clock auditLogFixedClock() {
            return Clock.fixed(Instant.parse("2026-10-22T02:00:00Z"), ZoneOffset.UTC);
        }
    }

    @Autowired MockMvc mvc;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired JournalWriteService journalWriter;
    @Autowired CommentService commentService;
    @Autowired BusinessDate dates;

    private final AtomicLong targetIds = new AtomicLong(500_000);

    private void row(Instant at, long actorId, String actorName, String action,
                     String targetType, Long targetId, String relatedType, Long relatedId) {
        jdbc.update("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,related_type,related_id,"
                        + "before_json) values(?,?,?,'员工',?,?,?,?,?,'{}')",
                LocalDateTime.ofInstant(at, ZoneOffset.UTC), actorId, actorName, action,
                targetType, targetId, relatedType, relatedId);
    }

    private void failedRow(Instant at, long actorId, String actorName, String action,
                           String targetType, Long targetId, String errorCode,
                           String errorReason, String beforeJson) {
        jdbc.update("insert into business_audit_log(occurred_at,actor_user_id,actor_name,"
                        + "actor_position,action_code,target_type,target_id,success,error_code,"
                        + "error_reason,before_json,after_json,before_truncated,after_truncated) "
                        + "values(?,?,?,'员工',?,?,?,false,?,?,?,NULL,false,false)",
                LocalDateTime.ofInstant(at, ZoneOffset.UTC), actorId, actorName, action,
                targetType, targetId, errorCode, errorReason, beforeJson);
    }

    private long count(String keyword) {
        return jdbc.queryForObject("select count(*) from business_audit_log where actor_name like ?",
                Long.class, "%" + keyword + "%");
    }

    private long countAll() {
        return jdbc.queryForObject("select count(*) from business_audit_log", Long.class);
    }

    @Test void adminUsesMngViewAudt() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "管理员筛选-" + admin.id();
        row(Instant.parse("2026-10-22T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.items", hasSize(1)))
                .andExpect(jsonPath("$.data.items[0].action").value("TAG_CREATE"))
                .andExpect(jsonPath("$.data.page").value(0))
                .andExpect(jsonPath("$.data.size").value(20));
    }

    @Test void nonAdminGetsForbiddenWithoutTotal() throws Exception {
        var founder = users.create(com.pandora.server.schema.Role.FOUNDER);
        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(founder)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.data").isEmpty())
                .andExpect(jsonPath("$.data.total").doesNotExist());
    }

    @Test void founderAndOtherRolesDeniedByAudt() throws Exception {
        for (var role : new com.pandora.server.schema.Role[]{
                com.pandora.server.schema.Role.FOUNDER,
                com.pandora.server.schema.Role.DEPARTMENT_HEAD,
                com.pandora.server.schema.Role.TEAM_LEAD,
                com.pandora.server.schema.Role.EMPLOYEE}) {
            var actor = users.create(role);
            mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(actor)))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.data").isEmpty());
        }
    }

    @Test void statsRequiresAdminAndHidesTotals() throws Exception {
        var founder = users.create(com.pandora.server.schema.Role.FOUNDER);
        mvc.perform(get("/api/audit-logs/stats")
                        .header("Authorization", users.authorization(founder)))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.error.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.data").isEmpty());
    }

    @Test void invalidDateRangeAndUnknownFilterReturn400() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String auth = users.authorization(admin);
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("start", "2026-10-20"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.code").value("VALIDATION_FAILED"))
                .andExpect(jsonPath("$.error.fields.start").exists());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("start", "2026-10-21").param("end", "2026-10-20"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("start", "2026-09-01").param("end", "2026-10-22"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("action", "NOT_AN_ACTION"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.action").exists());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("targetType", "NOT_A_TARGET"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.targetType").exists());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth).param("size", "0"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth).param("size", "101"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.error.fields.size").exists());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth).param("page", "-1"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("page", "0").param("size", "1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.size").value(1));
        mvc.perform(get("/api/audit-logs").header("Authorization", auth)
                        .param("page", "0").param("size", "100"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.size").value(100));
    }

    @Test void defaultRangeIsCurrentAndPreviousSixBusinessDays() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "默认范围-" + admin.id();
        row(Instant.parse("2026-10-22T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-16T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-15T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-23T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(2));
    }

    @Test void dateRangeUsesShanghaiBusinessDayBoundariesInSql() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "业务日边界-" + admin.id();
        row(Instant.parse("2026-10-21T15:59:59Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-21T16:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-22T15:59:59Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        row(Instant.parse("2026-10-22T16:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name)
                        .param("start", "2026-10-22").param("end", "2026-10-22"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(2))
                .andExpect(jsonPath("$.data.items", hasSize(2)))
                .andExpect(jsonPath("$.data.items[0].occurredAt").value("2026-10-22T15:59:59.000Z"))
                .andExpect(jsonPath("$.data.items[1].occurredAt").value("2026-10-21T16:00:00.000Z"));
    }

    @Test void filtersAndPaginationUseSameSet() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "分页-" + admin.id();
        for (int i = 0; i < 3; i++) {
            row(Instant.parse("2026-10-22T01:0" + i + ":00Z"), admin.id(), name,
                    "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        }
        row(Instant.parse("2026-10-22T01:05:00Z"), admin.id(), name,
                "TAG_UPDATE", "TAG", targetIds.incrementAndGet(), null, null);

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name)
                        .param("action", "TAG_CREATE")
                        .param("targetType", "TAG")
                        .param("start", "2026-10-22")
                        .param("end", "2026-10-22")
                        .param("page", "0").param("size", "2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(3))
                .andExpect(jsonPath("$.data.items", hasSize(2)))
                .andExpect(jsonPath("$.data.last").value(false))
                .andExpect(jsonPath("$.data.items[0].occurredAt").value("2026-10-22T01:02:00.000Z"))
                .andExpect(jsonPath("$.data.items[1].occurredAt").value("2026-10-22T01:01:00.000Z"));

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name)
                        .param("action", "TAG_CREATE")
                        .param("targetType", "TAG")
                        .param("start", "2026-10-22")
                        .param("end", "2026-10-22")
                        .param("page", "1").param("size", "2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(3))
                .andExpect(jsonPath("$.data.items", hasSize(1)))
                .andExpect(jsonPath("$.data.last").value(true))
                .andExpect(jsonPath("$.data.items[0].occurredAt").value("2026-10-22T01:00:00.000Z"));

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name)
                        .param("action", "TAG_CREATE")
                        .param("targetType", "TAG")
                        .param("start", "2026-10-22")
                        .param("end", "2026-10-22")
                        .param("page", "2").param("size", "2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(3))
                .andExpect(jsonPath("$.data.items", hasSize(0)))
                .andExpect(jsonPath("$.data.last").value(true));
    }

    @Test void responseFieldsAreMinimalAllowlistWithRelated() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "字段-" + admin.id();
        long target = targetIds.incrementAndGet();
        row(Instant.parse("2026-10-22T01:02:03Z"), admin.id(), name,
                "TAG_TARGET_ADD", "JOURNAL", target, "TAG", targetIds.incrementAndGet());

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].occurredAt").value("2026-10-22T01:02:03.000Z"))
                .andExpect(jsonPath("$.data.items[0].actorUserId").value(admin.id()))
                .andExpect(jsonPath("$.data.items[0].actorName").value(name))
                .andExpect(jsonPath("$.data.items[0].actorPosition").value("员工"))
                .andExpect(jsonPath("$.data.items[0].action").value("TAG_TARGET_ADD"))
                .andExpect(jsonPath("$.data.items[0].targetType").value("JOURNAL"))
                .andExpect(jsonPath("$.data.items[0].targetId").value(target))
                .andExpect(jsonPath("$.data.items[0].relatedType").value("TAG"))
                .andExpect(jsonPath("$.data.items[0].relatedId").isNumber())
                .andExpect(jsonPath("$.data.items[0].content").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].comment").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].password").doesNotExist())
                .andExpect(jsonPath("$.data.items[0].metadata").doesNotExist());
    }

    @Test void successFilterSeparatesSucceededAndFailed() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "结果筛选-" + admin.id();
        row(Instant.parse("2026-10-22T01:00:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), null, null);
        failedRow(Instant.parse("2026-10-22T01:01:00Z"), admin.id(), name,
                "TAG_CREATE", "TAG", targetIds.incrementAndGet(), "VALIDATION_FAILED",
                "请求参数校验失败", "{\"name\":\"无效\"}");

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name).param("success", "true"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items", hasSize(1)))
                .andExpect(jsonPath("$.data.items[0].success").value(true));
        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name).param("success", "false"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items", hasSize(1)))
                .andExpect(jsonPath("$.data.items[0].success").value(false))
                .andExpect(jsonPath("$.data.items[0].errorCode").value("VALIDATION_FAILED"));
        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.total").value(2));
    }

    @Test void responseIncludesStableIdResultAndBeforeAfterJson() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String name = "详情响应-" + admin.id();
        failedRow(Instant.parse("2026-10-22T01:02:03Z"), admin.id(), name,
                "TASK_UPDATE", "TASK", targetIds.incrementAndGet(), "STATE_CONFLICT",
                "当前状态不允许此操作", "{\"name\":\"任务\"}");

        mvc.perform(get("/api/audit-logs").header("Authorization", users.authorization(admin))
                        .param("actorKeyword", name))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].id").isNumber())
                .andExpect(jsonPath("$.data.items[0].success").value(false))
                .andExpect(jsonPath("$.data.items[0].errorCode").value("STATE_CONFLICT"))
                .andExpect(jsonPath("$.data.items[0].errorReason").exists())
                .andExpect(jsonPath("$.data.items[0].beforeJson.name").value("任务"))
                .andExpect(jsonPath("$.data.items[0].afterJson").value(
                        org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$.data.items[0].beforeTruncated").value(false))
                .andExpect(jsonPath("$.data.items[0].afterTruncated").value(false));
    }

    @Test void journalAndCommentSummaryRedactsFormattedPiiInApiResponse() throws Exception {
        var admin = users.create(Role.ADMIN);
        String samples = "联系 138-0013-8000 / +8613800138000；"
                + "证件 110101 19900101 1234。保留摘要";
        try {
            long journal = journalWriter.save(admin, admin.id(), dates.today(), samples).id();
            commentService.create(admin, new CommentWrite(
                    TargetType.JOURNAL, journal, samples + " 评论"));

            String response = mvc.perform(get("/api/audit-logs")
                            .header("Authorization", users.authorization(admin))
                            .param("actorKeyword", "测试用户" + admin.id()))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);

            assertTrue(response.contains("[已脱敏]"));
            assertTrue(response.contains("保留摘要"));
            assertFalse(response.contains("138-0013-8000"));
            assertFalse(response.contains("+8613800138000"));
            assertFalse(response.contains("110101 19900101 1234"));
            assertFalse(response.contains("13800138000"));
        } finally {
            TestDatabaseFixtures.requireIsolatedDatabase(jdbc);
            jdbc.update("delete from comment where creator_id=?", admin.id());
            jdbc.update("delete from journal where creator_id=?", admin.id());
            jdbc.update("delete from business_audit_log where actor_user_id=?", admin.id());
        }
    }

    @Test void audtHasNoWriteResource() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String auth = users.authorization(admin);
        long before = countAll();
        mvc.perform(post("/api/audit-logs").header("Authorization", auth))
                .andExpect(status().isMethodNotAllowed());
        mvc.perform(put("/api/audit-logs").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isMethodNotAllowed());
        mvc.perform(delete("/api/audit-logs").header("Authorization", auth))
                .andExpect(status().isMethodNotAllowed());
        assertEquals(before, countAll());
    }

    @Test void noMutationEndpointIsExposed() throws Exception {
        var admin = users.create(com.pandora.server.schema.Role.ADMIN);
        String auth = users.authorization(admin);
        long before = countAll();
        mvc.perform(put("/api/audit-logs/1").header("Authorization", auth))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/audit-logs/1").header("Authorization", auth))
                .andExpect(status().isNotFound());
        assertEquals(before, countAll());
    }
}
