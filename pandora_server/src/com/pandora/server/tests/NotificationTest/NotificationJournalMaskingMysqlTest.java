package com.pandora.server.tests.NotificationTest;
import com.pandora.server.services.JournalWriteService;

import com.pandora.server.tests.shared.ModuleTestConfiguration;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.NotificationDtos.Detail;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.TaskNotificationService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.NotificationDtos;

/**
 * Real MySQL journal/comment notification eligibility derivation:
 * 失权与目标/评论不可用一律拒绝读取（不再脱敏放行），关系行与个人读态保留。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class NotificationJournalMaskingMysqlTest {
    @Autowired JournalWriteService journals;
    @Autowired CommentService comments;
    @Autowired TaskNotificationService notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired BusinessDate dates;

    @AfterEach
    void cleanupDatabaseIdentities() {
        users.cleanupDatabase();
    }

    @Test
    void journalAndCommentUnavailabilityDeniesReadingButKeepsPersonalRelation() {
        var owner = users.create(Role.EMPLOYEE);
        var prior = users.create(Role.ADMIN);
        // 单管理员产品约束下第二参与者使用创始人身份；本用例只验证收件与脱敏。
        var commenter = users.create(Role.FOUNDER);
        long journal = journals.save(owner, owner.id(), dates.today(), "journal body").id();
        comments.create(prior, new CommentWrite(TargetType.JOURNAL, journal, "prior participant"));
        var sensitive = comments.create(commenter,
                new CommentWrite(TargetType.JOURNAL, journal, "sensitive comment"));

        long event = eventOf(journal, sensitive.commentId());
        assertTrue(jdbc.queryForList(
                "select user_id from notification_user where notification_id=?",
                Long.class, event).contains(prior.id()));

        Detail visible = notices.detail(prior.id(), event);
        assertEquals("AVAILABLE", visible.targetAvailability());
        assertEquals("JOURNAL", visible.targetType());
        assertEquals(journal, visible.targetId());
        assertEquals(sensitive.commentId(), visible.commentId());
        assertTrue(visible.summary().contains("sensitive comment"));
        assertNull(visible.processedBy());
        assertFalse(visible.canProcess());
        // prior 是首条评论的作者（发布时排除作者），只对 sensitive 事件有收件关系。
        assertEquals(1, notices.unread(prior.id()).unreadCount());

        // 收件人在职事实撤销：资格派生拒绝读取，不再脱敏放行；关系行与读态保留在库。
        users.remove(prior.id());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(prior.id(), event)).getCode());
        assertEquals(0, notices.unread(prior.id()).unreadCount(), "失权历史退出未读统计");
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, event, prior.id()), "历史关系行保留，不物理删除");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.read(prior.id(), event)).getCode(), "标读资格同源拒绝");

        // 事实恢复：资格重新成立，读态保持原值，未读重新计入。
        users.role(prior.id(), Role.ADMIN);
        Detail restored = notices.detail(prior.id(), event);
        assertEquals("AVAILABLE", restored.targetAvailability());
        assertEquals(1, notices.unread(prior.id()).unreadCount());
        notices.read(prior.id(), event);
        assertEquals(0, notices.unread(prior.id()).unreadCount(), "本人标读后未读清零");
        assertNull(notices.detail(owner.id(), event).readAt(),
                "另一收件人的读态不能被本次标读改写");
        assertNotNull(notices.detail(prior.id(), event).readAt());

        // 日志停用（归档边界）：普通资源权限判定资格不成立，不存在归档专用放行。
        jdbc.update("update journal set disabled=true where id=?", journal);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(prior.id(), event)).getCode());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(owner.id(), event)).getCode());
        assertNotNull(jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, event, prior.id()), "资格失效不重置本人既有读态");

        // 评论被历史停用：目标可查看但评论不可用 → 资格不成立。
        var secondOwner = users.create(Role.EMPLOYEE);
        long secondJournal = journals.save(
                secondOwner, secondOwner.id(), dates.today(), "second journal").id();
        var secondComment = comments.create(commenter,
                new CommentWrite(TargetType.JOURNAL, secondJournal, "comment unavailable"));
        long secondEvent = eventOf(secondJournal, secondComment.commentId());
        jdbc.update("update comment set disabled=true where comment_id=?", secondComment.commentId());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(secondOwner.id(), secondEvent)).getCode());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, secondEvent, secondOwner.id()), "不可用事件的关系行同样保留");
    }

    long eventOf(long journal, long commentId) {
        Long id = jdbc.queryForObject(
                "select id from notification where target_type='JOURNAL' and target_id=? and comment_id=?",
                Long.class, journal, commentId);
        assertNotNull(id);
        return id;
    }
}
