package com.pandora.server.tests;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.PageResult;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.UserDtos;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalWriter;
import com.pandora.server.services.TagService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.UserService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import tools.jackson.databind.ObjectMapper;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import static com.pandora.server.tests.TaskFixture.at;
import static com.pandora.server.tests.TaskFixture.createRequest;
import static org.junit.jupiter.api.Assertions.*;

/**
 * 审计表与查询响应只保存安全白名单；业务请求中的密码、身份证、正文、评论、标签名
 * 与请求体不得进入系统日志。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class AuditRedactionTest {

    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired UserService userService;
    @Autowired TagService tagService;
    @Autowired JournalWriter journalWriter;
    @Autowired TaskService taskService;
    @Autowired CommentService commentService;
    @Autowired AuditLogService auditLogService;
    @Autowired BusinessDate dates;
    @Autowired JdbcTemplate jdbc;
    @Autowired ObjectMapper json;

    @Test void rawRequestAndSensitiveFieldsAreAbsent() throws Exception {
        var admin = users.create(Role.ADMIN);
        var founder = users.create(Role.FOUNDER);
        String secret = "SECRET-" + UUID.randomUUID();
        String idCard = "110101199001011234";
        var tag = tagService.create(founder, new TagWrite("标签名-" + secret, "#ABCDEF"));
        long journal = journalWriter.save(admin, admin.id(), dates.today(), "日志正文-" + secret).id();
        var task = taskService.create(admin.id(), createRequest("任务名-" + secret, "任务详情-" + secret,
                at(1), at(5), java.util.List.of())).task();
        var comment = commentService.create(admin,
                new CommentWrite(TargetType.JOURNAL, journal, "评论正文-" + secret));
        var created = userService.create(admin, new UserDtos.CreateRequest(
                "redact-" + UUID.randomUUID(), "姓名-" + secret, idCard,
                "mail-" + UUID.randomUUID() + "@example.com", null, "员工", "13900001111", null));

        // 只检查本测试操作者产生的行；不扫描全表，也不依赖测试类执行顺序/历史残留。
        List<Map<String, Object>> rows = jdbc.queryForList(
                "select * from business_audit_log where actor_user_id in (?,?)",
                admin.id(), founder.id());
        assertFalse(rows.isEmpty(), "本测试应产生审计行");
        String persisted = rows.toString();
        assertFalse(persisted.contains(secret), "审计表不得保存正文/名称/评论/标签名");
        assertFalse(persisted.contains(idCard), "审计表不得保存身份证号");
        assertFalse(persisted.contains("13900001111"), "审计表不得保存电话号码");
        assertFalse(persisted.contains(created.initialPassword()), "审计表不得保存初始密码");
        assertNotNull(tag);
        assertNotNull(task);
        assertNotNull(comment);

        Set<String> columns = Set.copyOf(jdbc.queryForList(
                "select column_name from information_schema.columns "
                        + "where table_schema=database() and table_name='business_audit_log'",
                String.class));
        assertEquals(Set.of("id", "occurred_at", "actor_user_id", "actor_name", "actor_position",
                "action_code", "target_type", "target_id", "related_type", "related_id"), columns);

        PageResult<AuditLogItem> page = auditLogService.page(admin, null, null,
                "测试用户" + admin.id(), null, null, 0, 100);
        String response = json.writeValueAsString(page);
        assertFalse(response.contains(secret));
        assertFalse(response.contains(idCard));
        assertFalse(response.contains("13900001111"));
        assertFalse(response.contains(created.initialPassword()));
    }
}
