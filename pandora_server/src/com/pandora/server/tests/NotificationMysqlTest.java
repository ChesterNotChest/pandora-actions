package com.pandora.server.tests;

import com.pandora.server.repositories.NotificationUserRepository;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

/** Real MySQL migration, task locks and atomic notification writes; never substitute SQLite. */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class NotificationMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired CommentService comments;
    @Autowired JournalWriter journals;
    @Autowired BusinessDate dates;
    @Autowired TaskUserService assignees;
    @Autowired TagService tags;
    @MockitoSpyBean NotificationUserRepository recipients;

    @Test void mergedAssigneeAndTagEditsPublishNewRequestsOnlyForRealReopen() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.ADMIN);
        var founder=users.create(Role.FOUNDER);
        var member=users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"merge-notice-"+member.id(),"member","员工");
        long task=create(owner.id()), initial=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,initial);
        tasks.replaceAssignees(owner.id(),task,List.of(member.id()));
        long assignedRequest=request(task);
        assertNotEquals(initial,assignedRequest);
        assertTrue(notices.detail(reviewer.id(),assignedRequest).canProcess());
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_ASSIGNED'",Integer.class,task));
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,assignedRequest);
        var tag=tags.create(founder,new com.pandora.server.requests.TagWrite("merge-tag-"+UUID.randomUUID(),"#123456"));
        tags.mark(owner,TargetType.TASK,task,tag.tagId(),true);
        long tagRequest=request(task);
        assertNotEquals(assignedRequest,tagRequest);
        assertTrue(notices.detail(reviewer.id(),tagRequest).canProcess());
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,tagRequest);
        tags.mark(owner,TargetType.TASK,task,tag.tagId(),true);
        assertEquals(tagRequest,request(task));
        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
        assertEquals(3,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_REVIEW_REQUESTED'",Integer.class,task));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_CONTENT_UPDATED'",Integer.class,task));
    }

    @Test void journalCommentPersistsOriginalTargetAndNeverNeedsProcessing() {
        var owner=users.create(Role.EMPLOYEE);
        var commenter=users.create(Role.FOUNDER);
        long journal=journals.save(owner,owner.id(),dates.today(),"journal body").id();
        var comment=comments.create(commenter,new com.pandora.server.requests.CommentWrite(TargetType.JOURNAL,journal,"journal comment"));
        long event=jdbc.queryForObject("select id from notification where target_type='JOURNAL' and target_id=? and comment_id=?",Long.class,journal,comment.commentId());
        var detail=notices.detail(owner.id(),event);
        assertEquals("JOURNAL",detail.targetType());
        assertEquals(comment.commentId(),detail.commentId());
        assertFalse(detail.canProcess());
        assertNull(detail.processedBy());
        assertEquals(NotificationResolution.NOT_REQUIRED,detail.resolutionState());
    }

    @Test void initialAssignmentIsIdempotentAndReAddingCreatesAnotherEvent() {
        var owner=users.create(Role.EMPLOYEE);
        var member=users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"notice-member-"+member.id(),"member","员工");
        long task=tasks.create(owner.id(),TaskFixture.createRequest("assignment-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5),List.of(member.id()))).task().id();
        long request=request(task);
        long event=jdbc.queryForObject("select id from notification where target_id=? and event_type='TASK_ASSIGNED'",Long.class,task);
        assertTrue(notices.detail(member.id(),event).canVisitTarget());
        assignees.replaceAssignees(owner.id(),task,List.of(member.id()));
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_ASSIGNED'",Integer.class,task));
        assignees.replaceAssignees(owner.id(),task,List.of());
        assignees.replaceAssignees(owner.id(),task,List.of(member.id()));
        assertEquals(2,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_ASSIGNED'",Integer.class,task));
        assertEquals(request,request(task));
    }

    @Test void rejectResubmitAndCloseCyclesKeepDistinctSharedRequests() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.ADMIN);
        long task=create(owner.id()), first=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.REJECT,first);
        assertEquals(NotificationResolution.REJECTED,notices.detail(reviewer.id(),first).resolutionState());
        tasks.resubmit(owner.id(),task,TaskFixture.editRequest("resubmitted",TaskFixture.at(1),TaskFixture.at(5)));
        long second=request(task);
        assertNotEquals(first,second);
        assertEquals(ErrorCode.STATE_CONFLICT,assertThrows(ApiException.class,
                ()->tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,first)).getCode());
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,second);
        tasks.terminate(owner.id(),task);
        long closing=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.REJECT,closing);
        assertEquals(NotificationResolution.REJECTED,notices.detail(reviewer.id(),closing).resolutionState());
        tasks.terminate(owner.id(),task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,request(task));
        for(String type:List.of("TASK_REVIEW_REQUESTED","TASK_CLOSE_REQUESTED","TASK_REVIEW_APPROVED",
                "TASK_REVIEW_REJECTED","TASK_CLOSED","TASK_CLOSE_REJECTED"))
            assertTrue(jdbc.queryForObject("select count(*) from notification where target_id=? and event_type=?",Integer.class,task,type)>0,type);
    }

    @Test void taskCommentPersistsRecipientsWithoutChangingOpenRequest() {
        var owner=users.create(Role.EMPLOYEE);
        var commenter=users.create(Role.ADMIN);
        long task=create(owner.id()), request=request(task);
        long revision=jdbc.queryForObject("select notification_revision from task where id=?",Long.class,task);
        var comment=comments.create(commenter,new com.pandora.server.requests.CommentWrite(TargetType.TASK,task,"comment notification"));
        long event=jdbc.queryForObject("select id from notification where target_id=? and event_type='TASK_COMMENT_CREATED'",Long.class,task);
        var detail=notices.detail(owner.id(),event);
        assertEquals(comment.commentId(),detail.commentId());
        assertFalse(detail.canProcess());
        assertNull(detail.processedBy());
        assertEquals(NotificationResolution.NOT_REQUIRED,detail.resolutionState());
        assertEquals(request,request(task));
        assertEquals(revision,jdbc.queryForObject("select notification_revision from task where id=?",Long.class,task));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",Integer.class,event,commenter.id()));
        assertNotNull(notices.read(owner.id(),event).readAt());
        assertEquals(NotificationResolution.OPEN,notices.detail(commenter.id(),request).resolutionState());
    }

    @Test void changedContentPublishesInformationalEventButNoOpDoesNot() {
        var owner=users.create(Role.EMPLOYEE);
        var editor=users.create(Role.ADMIN);
        long task=create(owner.id());
        String name="changed-"+UUID.randomUUID();
        var edit=TaskFixture.editRequest(name,TaskFixture.at(1),TaskFixture.at(5));
        tasks.edit(editor.id(),task,edit);
        long event=jdbc.queryForObject("select id from notification where target_id=? and event_type='TASK_CONTENT_UPDATED'",Long.class,task);
        assertEquals(NotificationResolution.NOT_REQUIRED,notices.detail(owner.id(),event).resolutionState());
        tasks.edit(editor.id(),task,edit);
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_CONTENT_UPDATED'",Integer.class,task));
    }

    long create(long owner) {
        return tasks.create(owner,TaskFixture.createRequest("notice-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))).task().id();
    }
    long request(long task) {
        return jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
    }
    @Test void readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest() {
        var owner=users.create(Role.EMPLOYEE);
        var first=users.create(Role.ADMIN);
        var second=users.create(Role.FOUNDER);
        long task=create(owner.id()), request=request(task);
        assertNull(notices.detail(second.id(),request).readAt());
        var read=notices.read(first.id(),request);
        assertEquals(read.readAt(),notices.read(first.id(),request).readAt());
        assertNull(notices.detail(second.id(),request).readAt());
        tasks.review(first.id(),task,ReviewDecision.ACCEPT);
        var other=notices.detail(second.id(),request);
        assertNull(other.readAt()); assertFalse(other.canProcess());
        assertEquals(NotificationResolution.APPROVED,other.resolutionState());
        assertEquals(first.id(),other.processedBy()); assertNotNull(other.processedAt());
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_REVIEW_APPROVED'",Integer.class,task));
        assertEquals(1,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and read_at is null",Integer.class,request,second.id()));
    }
    @Test void opposingConcurrentDecisionsHaveOneWinnerAndOneResult() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var first=users.create(Role.ADMIN);
        var second=users.create(Role.FOUNDER);
        long task=create(owner.id()), request=request(task);
        var ready=new CountDownLatch(2); var start=new CountDownLatch(1);
        var pool=Executors.newFixedThreadPool(2);
        try {
            var accept=pool.submit(()->decide(first.id(),task,request,ReviewDecision.ACCEPT,ready,start));
            var reject=pool.submit(()->decide(second.id(),task,request,ReviewDecision.REJECT,ready,start));
            assertTrue(ready.await(10,TimeUnit.SECONDS)); start.countDown();
            assertEquals(1,accept.get(20,TimeUnit.SECONDS)+reject.get(20,TimeUnit.SECONDS));
            var a=notices.detail(first.id(),request); var b=notices.detail(second.id(),request);
            assertEquals(a.resolutionState(),b.resolutionState());
            assertEquals(a.processedBy(),b.processedBy());
            assertNull(a.readAt()); assertNull(b.readAt());
            assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type in ('TASK_REVIEW_APPROVED','TASK_REVIEW_REJECTED')",Integer.class,task));
        } finally { start.countDown();pool.shutdownNow(); }
    }
    int decide(long actor,long task,long request,ReviewDecision decision,CountDownLatch ready,CountDownLatch start) throws Exception {
        ready.countDown();assertTrue(start.await(10,TimeUnit.SECONDS));
        try { tasks.review(actor,task,decision,request);return 1; }
        catch(ApiException failure) { assertEquals(ErrorCode.STATE_CONFLICT,failure.getCode());return 0; }
    }
    @Test void recipientWriteFailureRollsBackTaskResolutionAndResultTogether() {
        var owner=users.create(Role.EMPLOYEE);var actor=users.create(Role.ADMIN);
        long task=create(owner.id()), request=request(task);
        doThrow(new IllegalStateException("simulated recipient persistence failure")).when(recipients).saveAll(any());
        try { assertThrows(RuntimeException.class,()->tasks.review(actor.id(),task,ReviewDecision.ACCEPT,request)); }
        finally { reset(recipients); }
        assertEquals(TaskStatus.PENDING_REVIEW,tasks.detail(owner.id(),task).status());
        var original=notices.detail(actor.id(),request);
        assertEquals(NotificationResolution.OPEN,original.resolutionState());assertNull(original.processedBy());
        assertEquals(0,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_REVIEW_APPROVED'",Integer.class,task));
    }
}
