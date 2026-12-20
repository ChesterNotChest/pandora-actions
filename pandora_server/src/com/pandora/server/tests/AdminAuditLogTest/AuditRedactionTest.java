package com.pandora.server.tests.AdminAuditLogTest;
import com.pandora.server.services.JournalWriteService;
import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.OnboardingContractTestSupport;
import com.pandora.server.tests.UserTest.TestIdCards;

import com.pandora.server.tests.TaskTest.TaskFixture;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.UserService;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import tools.jackson.databind.ObjectMapper;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static com.pandora.server.tests.TaskTest.TaskFixture.at;
import static com.pandora.server.tests.TaskTest.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;

/**
 * 审计表与查询响应只保存安全白名单；密码、身份证、电话、邮箱、原始请求/响应、
 * 字段前后差异与完整日志/评论正文不得进入系统日志。任务标题、标签名与有界内容
 * 摘要属于允许的业务字段。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class AuditRedactionTest {

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired UserService userService;
    @Autowired TagService tagService;
    @Autowired JournalWriteService journalWriter;
    @Autowired TaskService taskService;
    @Autowired CommentService commentService;
    @Autowired AuditLogService auditLogService;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired ObjectMapper json;
    @MockitoBean EmployeeContractAttachments attachments;

    @org.junit.jupiter.api.BeforeEach
    void stubOnboarding() {
        OnboardingContractTestSupport.stubPending(attachments);
    }

    @Test void rawRequestAndSensitiveFieldsAreAbsent() throws Exception {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String secret = "SECRET-" + UUID.randomUUID();
        String idCard = TestIdCards.next();
        String phone = "13900001111";
        String email = "redact-" + UUID.randomUUID() + "@example.com";
        String longJournal = "前".repeat(140) + secret;
        String longComment = "评".repeat(140) + secret;

        var created = userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                "redact-" + UUID.randomUUID(), "脱敏姓名", idCard, email, phone, null));
        tagService.create(founder, new TagWrite("标签名-" + UUID.randomUUID(), "#ABCDEF"));
        long journal = journalWriter.save(admin, admin.id(), dates.today(), longJournal).id();
        taskService.create(admin.id(), users.inDepartment(admin.id(), createRequest("任务名-" + UUID.randomUUID(),
                "任务详情-" + secret, at(1), at(5), List.of()))).task();
        commentService.create(admin, new CommentWrite(TargetType.JOURNAL, journal, longComment));

        List<Map<String, Object>> rows = jdbc.queryForList(
                "select * from business_audit_log where actor_user_id in (?,?)",
                admin.id(), founder.id());
        assertFalse(rows.isEmpty(), "本测试应产生审计行");
        String persisted = rows.toString();
        assertFalse(persisted.contains(secret), "审计表不得保存完整日志/评论正文");
        assertFalse(persisted.contains(idCard), "审计表不得保存身份证号");
        assertFalse(persisted.contains(phone), "审计表不得保存电话号码");
        assertFalse(persisted.contains(email), "审计表不得保存邮箱");
        assertFalse(persisted.contains(created.initialPassword()), "审计表不得保存初始密码");

        Set<String> columns = Set.copyOf(jdbc.queryForList(
                "select column_name from information_schema.columns "
                        + "where table_schema=database() and table_name='business_audit_log'",
                String.class));
        assertEquals(Set.of("id", "occurred_at", "actor_user_id", "actor_name", "actor_position",
                "action_code", "target_type", "target_id", "related_type", "related_id",
                "success", "error_code", "error_reason",
                "before_json", "after_json", "before_truncated", "after_truncated"), columns);

        PageResult<AuditLogItem> page = auditLogService.page(admin, null, null,
                "测试用户" + admin.id(), null, null, 0, 100);
        String response = json.writeValueAsString(page);
        assertFalse(response.contains(secret));
        assertFalse(response.contains(idCard));
        assertFalse(response.contains(phone));
        assertFalse(response.contains(email));
        assertFalse(response.contains(created.initialPassword()));
    }

    @Test void snapshotsOmitSecretsAndRawPayload() throws Exception {
        var admin = users.create(Role.ADMIN);
        var target = userService.create(admin, OnboardingContractTestSupport.createUserRequest(
                "mask-" + UUID.randomUUID(), "脱敏目标", TestIdCards.next(), null, null, null));
        String email = "mask-" + UUID.randomUUID() + "@example.com";
        String phone = "13800138000";
        userService.update(admin, target.userId(), new UserDtos.UpdateRequest(null, null, email, phone, null));
        Map<String, Object> snapshot = jdbc.queryForMap(
                "select before_json, after_json from business_audit_log "
                        + "where action_code='USER_UPDATE' and target_id=? order by id desc limit 1",
                target.userId());
        assertNotNull(snapshot.get("before_json"));
        assertNotNull(snapshot.get("after_json"));
        String persisted = snapshot.toString();
        assertFalse(persisted.contains(phone));
        assertFalse(persisted.contains(email));
        assertFalse(persisted.contains("password"));
        assertFalse(persisted.contains("token"));
        assertFalse(persisted.contains("idCard"));
        assertTrue(persisted.contains("username"));
        assertTrue(persisted.contains("status"));
    }
}
