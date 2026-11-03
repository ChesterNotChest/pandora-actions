package com.pandora.server.tests;

import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.NotificationDtos.Detail;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.JournalWriter;
import com.pandora.server.services.TaskNotificationService;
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
import static org.junit.jupiter.api.Assertions.assertTrue;

/** Real MySQL journal/comment notification masking and independent read state. */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class NotificationJournalMaskingMysqlTest {
    @Autowired JournalWriter journals;
    @Autowired CommentService comments;
    @Autowired TaskNotificationService notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired BusinessDate dates;

    @Test
    void journalAndCommentUnavailabilityMasksHistoryButKeepsPersonalRelation() {
        var owner = users.create(Role.EMPLOYEE);
        var prior = users.create(Role.FOUNDER);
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
        assertEquals(1, notices.unread(prior.id()).unreadCount());

        // revoke the recipient's current journal viewing fact, not the historical membership
        users.remove(prior.id());
        Detail masked = notices.detail(prior.id(), event);
        assertEquals("FORBIDDEN", masked.targetAvailability());
        assertEquals("相关内容已无权查看", masked.title());
        assertEquals("相关内容已无权查看", masked.summary());
        assertNull(masked.targetId());
        assertNull(masked.targetType());
        assertNull(masked.targetName());
        assertNull(masked.commentId());
        assertNull(masked.processedBy());
        assertNull(masked.processorName());
        assertNull(masked.processedAt());
        assertNull(masked.resolutionReason());
        assertNull(masked.requestNotificationId());
        assertFalse(masked.canVisitTarget());
        assertFalse(masked.canProcess());
        assertEquals(1, notices.unread(prior.id()).unreadCount());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, event, prior.id()));

        notices.read(prior.id(), event);
        assertEquals(0, notices.unread(prior.id()).unreadCount());
        assertNull(notices.detail(owner.id(), event).readAt(),
                "另一收件人的读态不能被本次标读改写");
        assertNotNull(notices.detail(prior.id(), event).readAt());

        // restore the fact so this test observes the deleted-journal branch, not the permission branch
        users.role(prior.id(), Role.FOUNDER);
        jdbc.update("update journal set disabled=true where id=?", journal);
        Detail unavailable = notices.detail(prior.id(), event);
        assertEquals("UNAVAILABLE", unavailable.targetAvailability());
        assertEquals("相关内容已不可用", unavailable.title());
        assertEquals("相关内容已不可用", unavailable.summary());
        assertNull(unavailable.targetId());
        assertNull(unavailable.commentId());
        assertFalse(unavailable.canVisitTarget());
        assertNotNull(unavailable.readAt(), "目标不可用不重置本人既有读态");

        // a separate target whose comment becomes legacy-disabled
        var secondOwner = users.create(Role.EMPLOYEE);
        long secondJournal = journals.save(
                secondOwner, secondOwner.id(), dates.today(), "second journal").id();
        var secondComment = comments.create(commenter,
                new CommentWrite(TargetType.JOURNAL, secondJournal, "comment unavailable"));
        long secondEvent = eventOf(secondJournal, secondComment.commentId());
        jdbc.update("update comment set disabled=true where comment_id=?", secondComment.commentId());
        Detail commentGone = notices.detail(secondOwner.id(), secondEvent);
        assertEquals("UNAVAILABLE", commentGone.targetAvailability());
        assertEquals("相关内容已不可用", commentGone.title());
        assertNull(commentGone.commentId());
        assertNull(commentGone.targetId());
        assertNull(commentGone.targetType());
        assertFalse(commentGone.canVisitTarget());
        assertFalse(commentGone.canProcess());
    }

    long eventOf(long journal, long commentId) {
        Long id = jdbc.queryForObject(
                "select id from notification where target_type='JOURNAL' and target_id=? and comment_id=?",
                Long.class, journal, commentId);
        assertNotNull(id);
        return id;
    }
}
