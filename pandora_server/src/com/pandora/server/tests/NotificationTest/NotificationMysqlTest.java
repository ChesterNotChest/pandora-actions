package com.pandora.server.tests.NotificationTest;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.JournalWriteService;


import com.pandora.server.repositories.NotificationRepository.NotificationUserRepository;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.TestDatabaseFixtures;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TaskCreateRequest;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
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
import com.pandora.server.requests.CommentWrite;
import com.pandora.server.repositories.NotificationRepository.NotificationRepository;
import com.pandora.server.requests.TagWrite;
import com.pandora.server.requests.TaskReviewRequest;

/** Real MySQL migration, task locks and atomic notification writes; never substitute SQLite. */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
public class NotificationMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired CommentService comments;
    @Autowired JournalWriteService journals;
    @Autowired BusinessDate dates;
    @Autowired TaskUserService assignees;
    @Autowired TagService tags;
    @Autowired TaskRepository taskRepository;
    @MockitoSpyBean NotificationUserRepository recipients;
    private Integer departmentId;
    @BeforeEach void enableDatabaseIdentities() {
        users.enableDatabaseIdentities(jdbc);
        users.enableSingleFounder();
        departmentId = users.ensureTestDepartment();
    }
    @AfterEach void cleanupDatabaseIdentities() { users.cleanupDatabase(); }

    @Test void mergedAssigneeAndTagEditsPublishNewRequestsOnlyForRealReopen() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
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
        // 单管理员约束：日志作者用创始人，评论者用唯一管理员。
        var owner=users.create(Role.FOUNDER);
        var commenter=users.create(Role.ADMIN);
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
        long task=create(owner.id(),users.inDepartment(owner.id(), TaskFixture.createRequest("assignment-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5),List.of(member.id()))));
        long request=request(task);
        long event=jdbc.queryForObject("select id from notification where target_id=? and event_type='TASK_ASSIGNED'",Long.class,task);
        assertTrue(notices.detail(member.id(),event).canVisitTarget());
        assignees.replaceAssignees(owner.id(),task,List.of(member.id()));
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_ASSIGNED'",Integer.class,task));
        assignees.replaceAssignees(owner.id(),task,List.of());
        assignees.replaceAssignees(owner.id(),task,List.of(member.id()));
        assertEquals(2,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_ASSIGNED'",Integer.class,task));
        assertEquals(Set.of(member.id()),recipientsOf(latestEvent(task,"TASK_ASSIGNED")));
        assertEquals(request,request(task));
    }

    @Test void lateEligibleReviewerProcessesWithoutBackfilledRequestRecipient() {
        var owner=users.create(Role.EMPLOYEE);
        long task=create(owner.id()), request=request(task);
        // 先由创始人兜底发请求；随后仅把 owner 放进新团队长的真实组织事实，不触发修正端口。
        var lateReviewer=users.create(Role.TEAM_LEAD);
        users.manage(lateReviewer, owner);
        assertEquals(0,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class,request,lateReviewer.id()));

        tasks.review(lateReviewer.id(),task,ReviewDecision.ACCEPT,request);

        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
        long result=latestEvent(task,"TASK_REVIEW_APPROVED");
        assertEquals(lateReviewer.id(),
                jdbc.queryForObject("select processed_by from notification where id=?",Long.class,result));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class,request,lateReviewer.id()),
                "处理旧请求不得补建处理人的历史收件关系");
        var resultDetail=notices.detail(owner.id(),result);
        assertEquals(NotificationResolution.NOT_REQUIRED,resultDetail.resolutionState());
        assertFalse(resultDetail.canProcess());
        assertEquals(lateReviewer.id(),resultDetail.processedBy());
    }

    @Test void closedTaskCommentCreatesReadOnlyNotificationWithoutMutatingTask() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        var commenter=users.create(Role.FOUNDER);
        long task=create(owner.id()), request=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,request);
        tasks.terminate(owner.id(),task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,request(task));
        assertEquals(TaskStatus.CLOSED,tasks.detail(owner.id(),task).status());
        String name=tasks.detail(owner.id(),task).name();

        var comment=comments.create(commenter,
                new com.pandora.server.requests.CommentWrite(TargetType.TASK,task,"closed target comment"));

        long event=jdbc.queryForObject("select id from notification where target_id=? and event_type='TASK_COMMENT_CREATED' and comment_id=?",
                Long.class,task,comment.commentId());
        var detail=notices.detail(owner.id(),event);
        assertEquals(TargetType.TASK.name(),detail.targetType());
        assertEquals(comment.commentId(),detail.commentId());
        assertFalse(detail.canProcess());
        assertNull(detail.processedBy());
        assertEquals(NotificationResolution.NOT_REQUIRED,detail.resolutionState());
        assertEquals(TaskStatus.CLOSED,tasks.detail(owner.id(),task).status());
        assertEquals(name,tasks.detail(owner.id(),task).name());
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
    }

    @Test void rejectResubmitAndCloseCyclesKeepDistinctSharedRequests() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long task=create(owner.id()), first=request(task);
        assertEquals(0,countEvent(task,"TASK_REVIEW_APPROVED"));
        tasks.review(reviewer.id(),task,ReviewDecision.REJECT,first);
        assertEquals(NotificationResolution.REJECTED,notices.detail(reviewer.id(),first).resolutionState());
        assertEquals(first,resultRequest(task,"TASK_REVIEW_REJECTED"));
        assertEquals(0,countEvent(task,"TASK_REVIEW_APPROVED"));
        tasks.resubmit(owner.id(),task,TaskFixture.editRequest("resubmitted",TaskFixture.at(1),TaskFixture.at(5)));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
        long second=request(task);
        assertNotEquals(first,second);
        assertEquals(ErrorCode.STATE_CONFLICT,assertThrows(ApiException.class,
                ()->tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,first)).getCode());
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,second);
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(second,resultRequest(task,"TASK_REVIEW_APPROVED"));
        tasks.terminate(owner.id(),task);
        long closing=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.REJECT,closing);
        assertEquals(NotificationResolution.REJECTED,notices.detail(reviewer.id(),closing).resolutionState());
        assertEquals(closing,resultRequest(task,"TASK_CLOSE_REJECTED"));
        tasks.terminate(owner.id(),task);
        long finalClosing=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,finalClosing);
        assertEquals(finalClosing,resultRequest(task,"TASK_CLOSED"));
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        for(String type:List.of("TASK_REVIEW_REQUESTED","TASK_CLOSE_REQUESTED","TASK_REVIEW_APPROVED",
                "TASK_REVIEW_REJECTED","TASK_CLOSED","TASK_CLOSE_REJECTED"))
            assertTrue(jdbc.queryForObject("select count(*) from notification where target_id=? and event_type=?",Integer.class,task,type)>0,type);
    }

    @Test void taskCommentPersistsRecipientsWithoutChangingOpenRequest() {
        var owner=users.create(Role.EMPLOYEE);
        var commenter=users.create(Role.FOUNDER);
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

    @Test void contentEditRequestsReviewWithoutPrematureApproval() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long task=create(owner.id());
        long first=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,first);
        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(first,resultRequest(task,"TASK_REVIEW_APPROVED"));
        String name="review-edit-"+UUID.randomUUID();
        tasks.edit(owner.id(),task,TaskFixture.editRequest(name,TaskFixture.at(1),TaskFixture.at(5)));
        assertEquals(TaskStatus.PENDING_REVIEW,tasks.detail(owner.id(),task).status());
        long second=request(task);
        assertNotEquals(first,second);
        assertEquals(2,countEvent(task,"TASK_REVIEW_REQUESTED"));
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT,second);
        assertEquals(2,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(second,resultRequest(task,"TASK_REVIEW_APPROVED"));
    }

    @Test void manualReviewWithoutRequestKeepsProcessorMetadata() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long task=create(owner.id());
        jdbc.update("update task set active_request_notification_id=null where id=?",task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT);
        long approval=latestEvent(task,"TASK_REVIEW_APPROVED");
        assertNull(jdbc.queryForObject("select request_notification_id from notification where id=?",Long.class,approval));
        var detail=notices.detail(owner.id(),approval);
        assertEquals(reviewer.id(),detail.processedBy());
        assertNotNull(detail.processorName());
        assertNotNull(detail.processedAt());
        assertEquals("同意",detail.resolutionReason());
    }

    @Test void automaticManualAndLegacyResultsPreserveRealProcessorMetadata() {
        var autoOwner=users.create(Role.FOUNDER);
        long autoTask=create(autoOwner.id(),users.inDepartment(autoOwner.id(), TaskFixture.createRequest("auto-meta-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))));
        long autoEvent=latestEvent(autoTask,"TASK_REVIEW_APPROVED");
        var autoDetail=notices.detail(autoOwner.id(),autoEvent);
        assertEquals(Notification.AUTOMATIC_APPROVAL_REASON,autoDetail.resolutionReason());
        assertNull(autoDetail.processedBy());
        assertNull(autoDetail.processorName());
        assertNull(autoDetail.processedAt());
        assertFalse(autoDetail.canProcess());

        var manualOwner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        var member=users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"manual-meta-"+member.id(),"member","员工");
        long manualTask=create(manualOwner.id(),users.inDepartment(manualOwner.id(), TaskFixture.createRequest("manual-meta-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5),List.of(member.id()))));
        jdbc.update("update task set active_request_notification_id=null where id=?",manualTask);
        tasks.review(reviewer.id(),manualTask,ReviewDecision.ACCEPT);
        long manualEvent=latestEvent(manualTask,"TASK_REVIEW_APPROVED");
        var manualDetail=notices.detail(manualOwner.id(),manualEvent);
        assertEquals(reviewer.id(),manualDetail.processedBy());
        assertNotNull(manualDetail.processorName());
        assertNotNull(manualDetail.processedAt());
        assertEquals("同意",manualDetail.resolutionReason());
        assertFalse(manualDetail.canProcess());

        var legacyOwner=users.create(Role.EMPLOYEE);
        var legacyReviewer=users.create(Role.FOUNDER);
        long legacyTask=create(legacyOwner.id());
        long legacyRequest=request(legacyTask);
        tasks.review(legacyReviewer.id(),legacyTask,ReviewDecision.ACCEPT,legacyRequest);
        long legacyEvent=latestEvent(legacyTask,"TASK_REVIEW_APPROVED");
        // 历史缺失保持缺失：不得以通知作者或发生时间猜测、补造处理人/时间/结果。
        jdbc.update("update notification set request_notification_id=null,processed_by=null,"
                + "processor_name_snapshot=null,processed_at=null,resolution_reason=null where id=?",legacyEvent);
        var legacyDetail=notices.detail(legacyOwner.id(),legacyEvent);
        assertNull(legacyDetail.processedBy());
        assertNull(legacyDetail.processorName());
        assertNull(legacyDetail.processedAt());
        assertNull(legacyDetail.resolutionReason());

        users.remove(member.id());
        // 资格派生：失权收件人的详情拒绝、列表剔除，不再脱敏放行；关系行保留由数据模型回归覆盖。
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(member.id(), manualEvent)).getCode());
        assertEquals(0, notices.page(member.id(), 0, 20).items().stream()
                .filter(item -> item.id() == manualEvent).count(), "失权历史从列表剔除");
    }

    @Test void exemptCreationApprovesAfterInitialAssigneesAreSaved() {
        var owner=users.create(Role.FOUNDER);
        var member=users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"exempt-create-"+member.id(),"member","员工");
        String name="exempt-create-"+UUID.randomUUID();
        long task=create(owner.id(),users.inDepartment(owner.id(), TaskFixture.createRequest(name,TaskFixture.at(1),
                TaskFixture.at(5),List.of(member.id()))));
        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
        assertEquals(0,countEvent(task,"TASK_REVIEW_REQUESTED"));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(1,countEvent(task,"TASK_ASSIGNED"));
        long approval=latestEvent(task,"TASK_REVIEW_APPROVED");
        assertEquals(Set.of(owner.id(),member.id()),recipientsOf(approval));
        assertNull(activeRequest(task));
    }

    @Test void exemptContentAssigneeAndTagEditsEachApproveOnce() {
        var owner=users.create(Role.FOUNDER);
        var member=users.create(Role.EMPLOYEE);
        var added=users.create(Role.EMPLOYEE);
        var founder=users.create(Role.FOUNDER);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"exempt-member-"+member.id(),"member","员工");
        TestDatabaseFixtures.upsertUser(jdbc,added.id(),"exempt-added-"+added.id(),"added","员工");
        String name="exempt-edits-"+UUID.randomUUID();
        long task=create(owner.id(),users.inDepartment(owner.id(), TaskFixture.createRequest(name,TaskFixture.at(1),
                TaskFixture.at(5),List.of(member.id()))));
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));

        tasks.edit(owner.id(),task,TaskFixture.editRequest(name+"-v2",TaskFixture.at(1),TaskFixture.at(5)));
        assertEquals(2,countEvent(task,"TASK_REVIEW_APPROVED"));
        tasks.replaceAssignees(owner.id(),task,List.of(member.id(),added.id()));
        assertEquals(3,countEvent(task,"TASK_REVIEW_APPROVED"));
        var tag=tags.create(founder,new com.pandora.server.requests.TagWrite("exempt-tag-"+UUID.randomUUID(),"#123456"));
        tags.mark(owner,TargetType.TASK,task,tag.tagId(),true);
        assertEquals(4,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(0,countEvent(task,"TASK_REVIEW_REQUESTED"));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
        assertEquals(2,countEvent(task,"TASK_ASSIGNED"));
        assertEquals(Set.of(owner.id(),member.id(),added.id()),
                recipientsOf(latestEvent(task,"TASK_REVIEW_APPROVED")));
        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
    }

    @Test void exemptNoOpContentAssigneeAndTagEditsDoNotNotify() {
        var owner=users.create(Role.FOUNDER);
        var member=users.create(Role.EMPLOYEE);
        var founder=users.create(Role.FOUNDER);
        TestDatabaseFixtures.upsertUser(jdbc,member.id(),"exempt-noop-"+member.id(),"member","员工");
        String name="exempt-noop-"+UUID.randomUUID();
        long task=create(owner.id(),users.inDepartment(owner.id(), TaskFixture.createRequest(name,TaskFixture.at(1),
                TaskFixture.at(5),List.of(member.id()))));
        var tag=tags.create(founder,new com.pandora.server.requests.TagWrite("exempt-noop-tag-"+UUID.randomUUID(),"#123456"));
        tags.mark(owner,TargetType.TASK,task,tag.tagId(),true);
        long approvals=countEvent(task,"TASK_REVIEW_APPROVED");
        long assignments=countEvent(task,"TASK_ASSIGNED");
        tasks.edit(owner.id(),task,TaskFixture.editRequest(name,TaskFixture.at(1),TaskFixture.at(5)));
        tasks.replaceAssignees(owner.id(),task,List.of(member.id()));
        tags.mark(owner,TargetType.TASK,task,tag.tagId(),true);
        assertEquals(approvals,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(assignments,countEvent(task,"TASK_ASSIGNED"));
        assertEquals(0,countEvent(task,"TASK_REVIEW_REQUESTED"));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
    }

    @Test void exemptResubmissionApprovesWithoutReopeningOldRequest() {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long task=create(owner.id()), first=request(task);
        String name=tasks.detail(owner.id(),task).name();
        tasks.review(reviewer.id(),task,ReviewDecision.REJECT,first);
        users.role(owner.id(),Role.FOUNDER);
        tasks.resubmit(owner.id(),task,TaskFixture.editRequest(name,TaskFixture.at(1),TaskFixture.at(5)));
        assertEquals(TaskStatus.IN_PROGRESS,tasks.detail(owner.id(),task).status());
        assertEquals(1,countEvent(task,"TASK_REVIEW_APPROVED"));
        assertEquals(1,countEvent(task,"TASK_REVIEW_REQUESTED"));
        assertEquals(0,countEvent(task,"TASK_CONTENT_UPDATED"));
        // 负责人角色变化后旧审核人不再是请求候选：详情按资格谓词拒绝，处理结果仍留存于共享请求记录。
        assertEquals(ErrorCode.FORBIDDEN,assertThrows(ApiException.class,
                ()->notices.detail(reviewer.id(),first)).getCode());
        assertEquals("REJECTED",jdbc.queryForObject(
                "select resolution_state from notification where id=?",String.class,first),
                "旧轮次处理结果不改写");
        var taskEntity=taskRepository.findById(task).orElseThrow();
        assertEquals(ErrorCode.STATE_CONFLICT,assertThrows(ApiException.class,
                ()->notices.requireCurrentRequest(taskEntity,first)).getCode());
    }

    @Test void automaticApprovalRecipientFailureRollsBackMutation() {
        var createOwner=users.create(Role.FOUNDER);
        var createMember=users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc,createMember.id(),"auto-rollback-"+createMember.id(),"member","员工");
        String createName="auto-rollback-create-"+UUID.randomUUID();
        doThrow(new IllegalStateException("simulated automatic approval failure")).when(recipients).saveAll(any());
        try {
            assertThrows(RuntimeException.class,()->create(createOwner.id(),
                    users.inDepartment(createOwner.id(), TaskFixture.createRequest(createName,TaskFixture.at(1),TaskFixture.at(5),List.of(createMember.id())))));
        } finally { reset(recipients); }
        assertEquals(0,jdbc.queryForObject("select count(*) from task where name=?",Integer.class,createName));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_name_snapshot=?",
                Integer.class,createName));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification_user nu join notification n on n.id=nu.notification_id "
                + "where n.target_type='TASK' and n.target_name_snapshot=?",Integer.class,createName));
        assertEquals(0,jdbc.queryForObject("select count(*) from notification_user nu left join notification n on n.id=nu.notification_id "
                + "where n.id is null",Integer.class));

        var editOwner=users.create(Role.FOUNDER);
        long editTask=create(editOwner.id(),users.inDepartment(editOwner.id(), TaskFixture.createRequest("auto-edit-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))));
        String editName=tasks.detail(editOwner.id(),editTask).name();
        long editRevision=revision(editTask);
        long editApprovals=countEvent(editTask,"TASK_REVIEW_APPROVED");
        NotificationState editState=notificationState(editTask);
        doThrow(new IllegalStateException("simulated automatic approval failure")).when(recipients).saveAll(any());
        try {
            assertThrows(RuntimeException.class,()->tasks.edit(editOwner.id(),editTask,
                    TaskFixture.editRequest("auto-edit-changed-"+UUID.randomUUID(),TaskFixture.at(1),TaskFixture.at(5))));
        } finally { reset(recipients); }
        assertEquals(editName,jdbc.queryForObject("select name from task where id=?",String.class,editTask));
        assertEquals(editRevision,revision(editTask));
        assertEquals(editApprovals,countEvent(editTask,"TASK_REVIEW_APPROVED"));
        assertEquals(0,countEvent(editTask,"TASK_CONTENT_UPDATED"));
        assertEquals(0,countEvent(editTask,"TASK_REVIEW_REQUESTED"));
        assertEquals(editState,notificationState(editTask));

        var resubmitOwner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long resubmitTask=create(resubmitOwner.id()), first=request(resubmitTask);
        String resubmitName=tasks.detail(resubmitOwner.id(),resubmitTask).name();
        tasks.review(reviewer.id(),resubmitTask,ReviewDecision.REJECT,first);
        users.role(resubmitOwner.id(),Role.FOUNDER);
        long resubmitRevision=revision(resubmitTask);
        NotificationState resubmitState=notificationState(resubmitTask);
        doThrow(new IllegalStateException("simulated automatic approval failure")).when(recipients).saveAll(any());
        try {
            assertThrows(RuntimeException.class,()->tasks.resubmit(resubmitOwner.id(),resubmitTask,
                    TaskFixture.editRequest(resubmitName,TaskFixture.at(1),TaskFixture.at(5))));
        } finally { reset(recipients); }
        assertEquals(TaskStatus.REJECTED,tasks.detail(resubmitOwner.id(),resubmitTask).status());
        assertEquals(resubmitName,jdbc.queryForObject("select name from task where id=?",String.class,resubmitTask));
        assertEquals(resubmitRevision,revision(resubmitTask));
        assertEquals(1,countEvent(resubmitTask,"TASK_REVIEW_REQUESTED"));
        assertEquals(0,countEvent(resubmitTask,"TASK_REVIEW_APPROVED"));
        assertEquals(resubmitState,notificationState(resubmitTask));
    }

    record NotificationState(long events,long relations) {}
    NotificationState notificationState(long task) {
        long events=jdbc.queryForObject("select count(*) from notification where target_type='TASK' and target_id=?",
                Integer.class,task);
        long relations=jdbc.queryForObject("select count(*) from notification_user nu join notification n "
                + "on n.id=nu.notification_id where n.target_type='TASK' and n.target_id=?",Integer.class,task);
        return new NotificationState(events,relations);
    }

    long create(long owner, TaskCreateRequest request) {
        Integer own = jdbc.queryForObject("select department_id from app_user where user_id=?",
                Integer.class, owner);
        Integer dept = own == null ? departmentId : own;
        return tasks.create(owner, new TaskCreateRequest(request.name(), request.detail(),
                request.startTime(), request.endTime(), request.assigneeUserIds(), dept,
                request.allDay(), request.initialTagIds(), request.customerIds())).task().id();
    }

    long create(long owner) {
        return create(owner, users.inDepartment(owner, TaskFixture.createRequest("notice-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))));
    }
    Long activeRequest(long task) {
        return jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
    }
    long request(long task) {
        Long id=activeRequest(task);assertNotNull(id);return id;
    }
    long countEvent(long task,String type) {
        return jdbc.queryForObject("select count(*) from notification where target_id=? and event_type=?",
                Integer.class,task,type).longValue();
    }
    long latestEvent(long task,String type) {
        return jdbc.queryForObject("select id from notification where target_id=? and event_type=? order by id desc limit 1",
                Long.class,task,type);
    }
    long resultRequest(long task,String type) {
        return jdbc.queryForObject("select request_notification_id from notification where target_id=? and event_type=? order by id desc limit 1",
                Long.class,task,type);
    }
    Set<Long> recipientsOf(long event) {
        return new HashSet<>(jdbc.queryForList("select user_id from notification_user where notification_id=?",Long.class,event));
    }
    long revision(long task) {
        return jdbc.queryForObject("select notification_revision from task where id=?",Long.class,task);
    }
    @Test void readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest() {
        var owner=users.create(Role.EMPLOYEE);
        var member=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long task=create(owner.id());
        assignees.replaceAssignees(owner.id(),task,List.of(member.id()));
        var comment=comments.create(reviewer,new com.pandora.server.requests.CommentWrite(
                TargetType.TASK,task,"shared comment"));
        long event=jdbc.queryForObject("select id from notification where target_id=? "
                + "and event_type='TASK_COMMENT_CREATED' and comment_id=?",Long.class,task,comment.commentId());
        assertNull(notices.detail(member.id(),event).readAt());
        var read=notices.read(owner.id(),event);
        assertEquals(read.readAt(),notices.read(owner.id(),event).readAt());
        assertNull(notices.detail(member.id(),event).readAt());
        long request=request(task);
        tasks.review(reviewer.id(),task,ReviewDecision.ACCEPT);
        var requestDetail=notices.detail(reviewer.id(),request);
        assertEquals(NotificationResolution.APPROVED,requestDetail.resolutionState());
        assertEquals(reviewer.id(),requestDetail.processedBy());
        assertNotNull(requestDetail.processedAt());
        assertFalse(requestDetail.canProcess());
        var other=notices.detail(member.id(),event);
        assertNull(other.readAt()); assertFalse(other.canProcess());
        assertEquals(NotificationResolution.NOT_REQUIRED,other.resolutionState());
        assertNull(other.processedBy());
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where target_id=? and event_type='TASK_REVIEW_APPROVED'",Integer.class,task));
        assertEquals(1,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and read_at is null",Integer.class,event,member.id()));
    }
    @Test void opposingConcurrentDecisionsHaveOneWinnerAndOneResult() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var first=users.create(Role.FOUNDER);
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
        var owner=users.create(Role.EMPLOYEE);var actor=users.create(Role.FOUNDER);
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
