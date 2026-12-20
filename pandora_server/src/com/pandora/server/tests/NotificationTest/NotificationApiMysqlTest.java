package com.pandora.server.tests.NotificationTest;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.shared.ErrorCode;


import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.shared.SqlCaptureStatementInspector;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.TestDatabaseFixtures;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.TaskRepository.TaskOrganizationJdbcAdapter;
import com.pandora.server.requests.CustomerDtos;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.*;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.BusinessDate;
import java.util.*;
import java.util.concurrent.*;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.NotificationDtos;
import com.pandora.server.schema.TargetType;
import com.pandora.server.requests.TaskReviewRequest;

@SpringBootTest(properties = "spring.jpa.properties.hibernate.session_factory.statement_inspector="
        + "com.pandora.server.tests.shared.SqlCaptureStatementInspector")
@AutoConfigureMockMvc @ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
public class NotificationApiMysqlTest {
    @Autowired MockMvc http;
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired CustomerService customers;
    @Autowired CustomerUserService customerUsers;
    @Autowired CustomerLiaisonService liaisons;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired TaskRepository taskRepository;
    @Autowired TaskPermission taskPermissions;
    @Autowired JournalAccess journalAccess;
    @Autowired JournalWriteService journalWrites;
    @Autowired BusinessDate dates;
    @Autowired TargetAccess targetAccess;
    @Autowired CustomerOperations customerOperations;
    @BeforeEach void enableDatabaseIdentities() { users.enableDatabaseIdentities(jdbc); }
    @AfterEach void cleanupDatabaseIdentities() { users.cleanupDatabase(); }
    @org.springframework.test.context.bean.override.mockito.MockitoSpyBean
    BusinessTime businessTime;
    @org.springframework.test.context.bean.override.mockito.MockitoSpyBean
    TaskOrganizationJdbcAdapter organizationJdbc;

    long task(long owner) {
        return tasks.create(owner,users.inDepartment(owner, TaskFixture.createRequest("api-notice-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5)))).task().id();
    }
    long request(long task) {
        return jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
    }
    @Autowired CommentService comments;
    @Autowired TaskUserService assignees;

    /** 同一评论事件的真实多收件人：当前负责人 + 有效关联人。 */
    private long commentNotification(long task, long owner, long member, UserFact author) {
        assignees.replaceAssignees(owner, task, List.of(member));
        var comment = comments.create(author, new com.pandora.server.requests.CommentWrite(
                com.pandora.server.schema.TargetType.TASK, task, "multi-recipient"));
        long id = jdbc.queryForObject("select id from notification where target_id=? "
                        + "and event_type='TASK_COMMENT_CREATED' and comment_id=?",
                Long.class, task, comment.commentId());
        // 只保留本评论事件作为该收件人的未读，隔离同一测试内的关联事件。
        jdbc.update("update notification_user set read_at=current_timestamp "
                + "where user_id=? and notification_id<>?", member, id);
        return id;
    }
    @Test void filtersIntersectBeforePagingAndPendingUsesCurrentRights() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long first=task(owner.id()), second=task(owner.id()), third=task(owner.id());
        long readRequest=request(first);
        notices.read(reviewer.id(),readRequest);
        tasks.review(reviewer.id(),second,ReviewDecision.ACCEPT);
        comments.create(reviewer,new com.pandora.server.requests.CommentWrite(
                com.pandora.server.schema.TargetType.TASK,third,"participate"));
        comments.create(owner,new com.pandora.server.requests.CommentWrite(
                com.pandora.server.schema.TargetType.TASK,third,"reply"));
        var all=com.pandora.server.requests.NotificationDtos.InboxFilter.ALL;
        var unread=com.pandora.server.requests.NotificationDtos.InboxFilter.UNREAD;
        var pending=com.pandora.server.requests.NotificationDtos.InboxFilter.PENDING;
        var any=com.pandora.server.requests.NotificationDtos.EventCategory.ALL;
        var review=com.pandora.server.requests.NotificationDtos.EventCategory.REVIEW;
        var comment=com.pandora.server.requests.NotificationDtos.EventCategory.COMMENT;
        assertEquals(4,notices.page(reviewer.id(),0,1,all,any).total());
        assertEquals(3,notices.page(reviewer.id(),0,1,unread,any).total());
        assertEquals(3,notices.page(reviewer.id(),0,1,all,review).total());
        var onlyComment=notices.page(reviewer.id(),0,1,unread,comment);
        assertEquals(1,onlyComment.total());assertTrue(onlyComment.last());
        var firstPage=notices.page(reviewer.id(),0,1,pending,review);
        var secondPage=notices.page(reviewer.id(),1,1,pending,review);
        assertEquals(2,firstPage.total());assertFalse(firstPage.last());assertTrue(secondPage.last());
        assertNotEquals(firstPage.items().get(0).id(),secondPage.items().get(0).id());
        assertEquals(0,notices.page(reviewer.id(),0,1,pending,comment).total());
        assertEquals(3,notices.unread(reviewer.id()).unreadCount());
        var newcomer=users.create(Role.FOUNDER);
        assertEquals(0,notices.page(newcomer.id(),0,1,all,any).total());
        users.role(reviewer.id(),Role.EMPLOYEE);
        // 降级后不再是请求候选，且无任务查看权：失权历史退出全部列表与未读统计。
        assertEquals(0,notices.page(reviewer.id(),0,1,pending,any).total());
        assertEquals(0,notices.page(reviewer.id(),0,1,all,any).total(), "失权历史退出全部列表");
        assertEquals(0,notices.unread(reviewer.id()).unreadCount(), "失权历史退出未读统计");
        String auth=users.authorization(reviewer);
        http.perform(get("/api/notifications?filter=unknown").header("Authorization",auth)).andExpect(status().isBadRequest());
        http.perform(get("/api/notifications?category=unknown").header("Authorization",auth)).andExpect(status().isBadRequest());
    }
    @Test void personalUnreadAndDeletionPersistWithoutChangingOtherRecipients() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var member=users.create(Role.EMPLOYEE);
        var author=users.create(Role.FOUNDER);
        long task=task(owner.id());
        long id=commentNotification(task, owner.id(), member.id(), author);
        String auth=users.authorization(owner);
        notices.read(owner.id(),id);
        assertEquals(0,notices.unread(owner.id()).unreadCount());
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(1));
        assertNull(notices.detail(owner.id(),id).readAt());
        notices.markUnread(owner.id(),id);
        assertEquals(1,notices.unread(owner.id()).unreadCount());
        http.perform(delete("/api/notifications/"+id).header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(0));
        var deletedAt=jdbc.queryForObject("select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,id,owner.id());
        assertNotNull(deletedAt);
        notices.delete(owner.id(),id);
        assertEquals(deletedAt,jdbc.queryForObject("select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,id,owner.id()));
        for(var filter:com.pandora.server.requests.NotificationDtos.InboxFilter.values())
            assertEquals(0,notices.page(owner.id(),0,1,filter,com.pandora.server.requests.NotificationDtos.EventCategory.ALL).total());
        http.perform(get("/api/notifications/"+id).header("Authorization",auth)).andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+id+"/read").header("Authorization",auth)).andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",auth)).andExpect(status().isForbidden());
        assertEquals(1,notices.unread(member.id()).unreadCount(), "同一事件另一真实收件人未读不受影响");
        assertNull(notices.detail(member.id(),id).readAt(), "另一收件人读态独立");
        assertNull(jdbc.queryForObject("select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,id,member.id()), "另一收件人未被个人删除");
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where id=?",Integer.class,id));
        var outsider=users.create(Role.EMPLOYEE);
        // 个人删除对无关系者幂等成功；标未读仍按收件关系拒绝。
        http.perform(delete("/api/notifications/"+id).header("Authorization",users.authorization(outsider)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(0));
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",users.authorization(outsider)))
                .andExpect(status().isForbidden());
        http.perform(delete("/api/notifications/"+id)).andExpect(status().isUnauthorized());
        http.perform(delete("/api/notifications/"+Long.MAX_VALUE).header("Authorization",auth)).andExpect(status().isNotFound());
    }

    @Test void authenticationMembershipAndNotFoundAreDistinct() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.FOUNDER);
        long request=request(task(owner.id()));
        var newcomer=users.create(Role.FOUNDER);
        http.perform(get("/api/notifications")).andExpect(status().isUnauthorized());
        http.perform(get("/api/notifications/"+request).header("Authorization",users.authorization(newcomer)))
                .andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+request+"/read").header("Authorization",users.authorization(newcomer)))
                .andExpect(status().isForbidden());
        http.perform(get("/api/notifications/"+Long.MAX_VALUE).header("Authorization",users.authorization(reviewer)))
                .andExpect(status().isNotFound());
        http.perform(get("/api/notifications?page=-1").header("Authorization",users.authorization(reviewer)))
                .andExpect(status().isBadRequest());
        assertEquals(0,notices.page(newcomer.id(),0,20).total());
    }
    @Test void equalTimePagingUsesIdTieBreakerAndGetNeverReads() throws Exception {
        var reviewer=users.create(Role.FOUNDER);
        var owner=users.create(Role.EMPLOYEE);
        // Fresh recipient has no earlier inbox rows, independent of suite execution order.
        List<Long> ids=List.of(request(task(owner.id())),request(task(owner.id())),request(task(owner.id())));
        for(long id:ids) jdbc.update("update notification set occurred_at='2026-11-03 00:00:00.000' where id=?",id);
        var first=notices.page(reviewer.id(),0,2);
        var second=notices.page(reviewer.id(),1,2);
        var expected=new ArrayList<>(ids);expected.sort(Comparator.reverseOrder());
        assertEquals(3,first.total());assertFalse(first.last());assertTrue(second.last());
        var actual=new ArrayList<Long>();first.items().forEach(n->actual.add(n.id()));second.items().forEach(n->actual.add(n.id()));
        assertEquals(expected,actual);
        String auth=users.authorization(reviewer);
        http.perform(get("/api/notifications?page=0&size=2").header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.total").value(3));
        http.perform(get("/api/notifications/"+ids.get(0)).header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.readAt").doesNotExist());
        http.perform(get("/api/notifications/unread-count").header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(3));
        http.perform(put("/api/notifications/"+ids.get(0)+"/read").header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(2));
    }
    @Test void processedTargetsDenyReadingForIneligibleRecipientsAndExcludeFromUnread() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var head=users.create(Role.TEAM_LEAD);
        users.manage(head,owner);
        long task=task(owner.id()), request=request(task);
        tasks.review(head.id(),task,ReviewDecision.ACCEPT);
        assertEquals(1,notices.unread(head.id()).unreadCount());
        assertEquals(1,notices.unread(owner.id()).unreadCount(), "结果收件人独立计未读");
        users.manage(head); // Role unchanged; current organization visibility was withdrawn.
        String auth=users.authorization(head);
        // 资格派生：失权收件人详情拒绝（403），不再脱敏放行。
        http.perform(get("/api/notifications/"+request).header("Authorization",auth))
                .andExpect(status().isForbidden());
        // 结果收件人仍保留结果通知未读；请求收件资格只属于当前审核人。
        assertEquals(1,notices.unread(owner.id()).unreadCount());
        // 归档由部门逻辑删除派生：普通 getter 与通知资格同时拒绝。
        jdbc.update("update department set status='DISABLED' "
                + "where dept_id=(select department_id from task where id=?)", task);
        try {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(head.id(),request)).getCode());
            assertEquals(0,notices.unread(head.id()).unreadCount(), "失权历史退出未读统计");
            assertEquals(0,notices.unread(owner.id()).unreadCount(), "归档目标结果通知退出未读");
            assertThrows(ApiException.class, () -> notices.read(head.id(),request), "标读资格同源拒绝");
        } finally {
            jdbc.update("update department set status='ENABLED' "
                    + "where dept_id=(select department_id from task where id=?)", task);
        }
    }
    @Test void concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var member=users.create(Role.EMPLOYEE);
        var author=users.create(Role.FOUNDER);
        long task=task(owner.id());
        long event=commentNotification(task, owner.id(), member.id(), author);
        var start=new CountDownLatch(1);var pool=Executors.newFixedThreadPool(2);
        try {
            var a=pool.submit(()->{start.await();return notices.read(owner.id(),event);});
            var b=pool.submit(()->{start.await();return notices.read(owner.id(),event);});
            start.countDown();
            assertEquals(a.get(20,TimeUnit.SECONDS).readAt(),b.get(20,TimeUnit.SECONDS).readAt());
            assertEquals(0,notices.unread(owner.id()).unreadCount());
            assertEquals(1,notices.unread(member.id()).unreadCount(), "其他真实收件人未读不受并发读影响");
            assertNull(notices.detail(member.id(),event).readAt(), "其他真实收件人读态独立");
        } finally {start.countDown();pool.shutdownNow();}
    }
    @Test void customerLiaisonEventsClassifiedAsReviewAndReadFromCurrentFacts() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "通知对接客户-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        var created = liaisons.create(employee, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(
                        java.time.Instant.now().minusSeconds(60), "员工对接正文"));
        long notificationId = jdbc.queryForObject("select id from notification "
                        + "where target_type='CUSTOMER_LIAISON' and target_id=? "
                        + "and event_type='CUSTOMER_LIAISON_REQUESTED'",
                Long.class, created.id());

        var review = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW);
        assertTrue(review.items().stream().anyMatch(row -> row.id() == notificationId));
        var comments = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.COMMENT);
        assertFalse(comments.items().stream().anyMatch(row -> row.id() == notificationId));
        var updates = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.UPDATE);
        assertFalse(updates.items().stream().anyMatch(row -> row.id() == notificationId));
        var pending = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.PENDING, NotificationDtos.EventCategory.REVIEW);
        assertTrue(pending.items().stream().anyMatch(row -> row.id() == notificationId));

        liaisons.review(founder, customerId, created.id(),
                new CustomerDtos.CustomerLiaisonReviewRequest(
                        com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT,
                        null));
        long approvedId = jdbc.queryForObject("select id from notification "
                        + "where target_type='CUSTOMER_LIAISON' and target_id=? "
                        + "and event_type='CUSTOMER_LIAISON_APPROVED'",
                Long.class, created.id());
        var afterReviewPending = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.PENDING, NotificationDtos.EventCategory.REVIEW);
        assertFalse(afterReviewPending.items().stream()
                .anyMatch(row -> row.id() == notificationId));
        var authorReview = notices.page(employee.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW);
        assertTrue(authorReview.items().stream().anyMatch(row -> row.id() == approvedId));

        users.role(founder.id(), Role.EMPLOYEE);
        try {
            var afterLosingManage = notices.page(founder.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW);
            assertFalse(afterLosingManage.items().stream()
                    .anyMatch(row -> row.id() == notificationId));
        } finally {
            users.role(founder.id(), Role.FOUNDER);
        }
    }

    @Test void processedLiaisonRequestKeepsEachFounderReadState() {
        var founder = users.create(Role.FOUNDER);
        var otherFounder = users.create(Role.FOUNDER);
        var author = users.create(Role.EMPLOYEE);
        assertNotEquals(founder.id(), otherFounder.id());
        jdbc.update("update app_user set position_name='创始人' where user_id=?", founder.id());
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "读态隔离客户-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                author.id(), false, false, false, false, null));
        var pending = liaisons.create(author, customerId, new CustomerDtos.CustomerLiaisonCreateRequest(
                java.time.Instant.now().minusSeconds(60), "读态隔离正文"));
        long requestId = jdbc.queryForObject("select id from notification"
                + " where target_type='CUSTOMER_LIAISON' and target_id=?"
                + " and event_type='CUSTOMER_LIAISON_REQUESTED'", Long.class, pending.id());
        var reviewerReadAt = notices.read(founder.id(), requestId).readAt();
        liaisons.review(founder, customerId, pending.id(), new CustomerDtos.CustomerLiaisonReviewRequest(
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT, null));

        var otherDetail = notices.detail(otherFounder.id(), requestId);
        assertNull(otherDetail.readAt());
        assertFalse(otherDetail.canProcess());
        long unreadBefore = notices.unread(otherFounder.id()).unreadCount();
        assertNotNull(notices.read(otherFounder.id(), requestId).readAt());
        assertEquals(unreadBefore - 1, notices.unread(otherFounder.id()).unreadCount());
        assertEquals(reviewerReadAt, notices.detail(founder.id(), requestId).readAt());
    }

    @Test void customerLiaisonRequestEligibilityReadFromCurrentFacts() throws Exception {
        var founder = users.create(Role.FOUNDER);
        var employee = users.create(Role.EMPLOYEE);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "通知对接资格客户-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                employee.id(), false, false, false, false, null));
        var created = liaisons.create(employee, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(
                        java.time.Instant.now().minusSeconds(30), "资格正文"));
        long notificationId = jdbc.queryForObject("select id from notification "
                        + "where target_type='CUSTOMER_LIAISON' and target_id=? "
                        + "and event_type='CUSTOMER_LIAISON_REQUESTED'",
                Long.class, created.id());
        assertTrue(notices.page(founder.id(), 0, 20, NotificationDtos.InboxFilter.ALL,
                NotificationDtos.EventCategory.REVIEW).items().stream()
                .anyMatch(row -> row.id() == notificationId));

        users.role(founder.id(), Role.EMPLOYEE);
        try {
            assertFalse(notices.page(founder.id(), 0, 20, NotificationDtos.InboxFilter.ALL,
                    NotificationDtos.EventCategory.REVIEW).items().stream()
                    .anyMatch(row -> row.id() == notificationId));
        } finally {
            users.role(founder.id(), Role.FOUNDER);
        }
    }

    @Test void delayedReadCannotRestoreDeletedMembership() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reader=users.create(Role.FOUNDER);
        long id=request(task(owner.id()));
        var beforeUpdate=new CountDownLatch(1);
        var deleted=new CountDownLatch(1);
        var first=new java.util.concurrent.atomic.AtomicBoolean(true);
        org.mockito.Mockito.doAnswer(invocation -> {
            if(first.compareAndSet(true,false)) {
                beforeUpdate.countDown();
                assertTrue(deleted.await(20,TimeUnit.SECONDS));
            }
            return invocation.callRealMethod();
        }).when(businessTime).now();
        var pool=Executors.newSingleThreadExecutor();
        try {
            var read=pool.submit(()->notices.read(reader.id(),id));
            assertTrue(beforeUpdate.await(20,TimeUnit.SECONDS));
            notices.delete(reader.id(),id);
            deleted.countDown();
            var failure=assertThrows(ExecutionException.class,()->read.get(20,TimeUnit.SECONDS));
            assertEquals(ErrorCode.FORBIDDEN,((ApiException)failure.getCause()).getCode());
            assertEquals(0,notices.page(reader.id(),0,20).total());
            assertEquals(0,notices.unread(reader.id()).unreadCount());
            assertEquals(1,jdbc.queryForObject("select count(*) from notification_user where notification_id=? and user_id=? and deleted_at is not null and read_at is null",Integer.class,id,reader.id()));
        } finally {deleted.countDown();pool.shutdownNow();}
    }

    @Test void losingReadSeesCommittedFirstTimeAndCountAfterEarlierSnapshot() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var member=users.create(Role.EMPLOYEE);
        var author=users.create(Role.FOUNDER);
        long task=task(owner.id());
        long event=commentNotification(task, owner.id(), member.id(), author);
        var beforeUpdate=new CountDownLatch(1);
        var winnerCommitted=new CountDownLatch(1);
        var first=new java.util.concurrent.atomic.AtomicBoolean(true);
        org.mockito.Mockito.doAnswer(invocation -> {
            if(first.compareAndSet(true,false)) {
                // Both membership and existence have already been read in this transaction.
                beforeUpdate.countDown();
                assertTrue(winnerCommitted.await(20,TimeUnit.SECONDS));
            }
            return invocation.callRealMethod();
        }).when(businessTime).now();
        var pool=Executors.newSingleThreadExecutor();
        try {
            var loser=pool.submit(()->notices.read(owner.id(),event));
            assertTrue(beforeUpdate.await(20,TimeUnit.SECONDS));
            var winner=notices.read(owner.id(),event);
            assertNotNull(winner.readAt());
            winnerCommitted.countDown();
            var result=loser.get(20,TimeUnit.SECONDS);
            assertEquals(winner.readAt(),result.readAt());
            assertEquals(0,result.unreadCount());
            assertEquals(1,notices.unread(member.id()).unreadCount(), "其他真实收件人未读不受赢家读影响");
            assertNull(notices.detail(member.id(),event).readAt(), "其他真实收件人读态独立");
        } finally {winnerCommitted.countDown();pool.shutdownNow();}
    }
    @Test void losingProcessingRightKeepsVisibleTargetButDisablesReview() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var head=users.create(Role.TEAM_LEAD);
        users.manage(head,owner);
        TestDatabaseFixtures.upsertUser(jdbc,head.id(),"notice-readonly-"+head.id(),"head","团队长");
        long task=tasks.create(owner.id(),users.inDepartment(owner.id(), TaskFixture.createRequest("read-only-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5),List.of(head.id())))).task().id();
        long request=request(task);
        users.role(head.id(),Role.EMPLOYEE);
        // 降级后不再是请求事件候选：详情与处理入口按同一资格谓词拒绝，不再脱敏放行；
        // 关联人身份仍保留任务的普通查看入口。
        http.perform(get("/api/notifications/"+request).header("Authorization",users.authorization(head)))
                .andExpect(status().isForbidden());
        assertNotNull(tasks.detail(head.id(),task).name(), "关联人仍可从任务入口查看目标");
        assertEquals(ErrorCode.FORBIDDEN,assertThrows(ApiException.class,
                ()->tasks.review(head.id(),task,ReviewDecision.ACCEPT,request)).getCode());
        assertEquals(1,jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class,request,head.id()), "历史关系行与读态保留");
        assertNull(jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,request,head.id()));
    }

    private long notificationIdFor(long targetId, String targetType, String eventType) {
        List<Long> ids = jdbc.queryForList(
                "select id from notification where target_type=? and target_id=? and event_type=? order by id desc",
                Long.class, targetType, targetId, eventType);
        return ids.isEmpty() ? -1L : ids.get(0);
    }

    private long relationCount(long notificationId, long userId) {
        return jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class, notificationId, userId);
    }

    private long createLiaisonRequest(UserFact founder, UserFact author, String prefix) {
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                prefix + "-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                author.id(), false, false, false, false, null));
        var created = liaisons.create(author, customerId,
                new CustomerDtos.CustomerLiaisonCreateRequest(
                        java.time.Instant.now().minusSeconds(60), prefix + "正文"));
        return notificationIdFor(created.id(), "CUSTOMER_LIAISON", "CUSTOMER_LIAISON_REQUESTED");
    }

    private long insertResultNotification(long userId, long taskId, long revision) {
        jdbc.update("insert into notification(event_type,target_type,target_id,task_revision,"
                        + "occurred_at,actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,"
                        + "resolution_state,created_at) values "
                        + "('TASK_REVIEW_APPROVED','TASK',?,?,current_timestamp,?,'测试','标题','摘要','任务',"
                        + "'NOT_REQUIRED',current_timestamp)",
                taskId, revision, userId);
        long id = jdbc.queryForObject(
                "select id from notification where event_type='TASK_REVIEW_APPROVED' and target_type='TASK' "
                        + "and target_id=? and task_revision=?",
                Long.class, taskId, revision);
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at) "
                + "values(?,?,current_timestamp)", id, userId);
        return id;
    }

    private static long sqlCount(List<String> statements, String fragment) {
        String needle = fragment.toLowerCase(Locale.ROOT);
        return statements.stream().filter(sql -> sql.toLowerCase(Locale.ROOT).contains(needle)).count();
    }

    private static Set<Long> idsOf(com.pandora.server.requests.PageResult<NotificationDtos.Summary> page) {
        Set<Long> ids = new LinkedHashSet<>();
        page.items().forEach(item -> ids.add(item.id()));
        return ids;
    }

    @Test void batchResourcePermissionsMatchSingleRuleResultsAcrossRolesAndFacts() {
        UserFact founder = users.create(Role.FOUNDER);
        UserFact leader = users.create(Role.TEAM_LEAD);
        UserFact owner = users.create(Role.EMPLOYEE);
        UserFact member = users.create(Role.EMPLOYEE);
        UserFact outsider = users.create(Role.EMPLOYEE);
        users.manage(leader, owner, member);
        long taskId = tasks.create(owner.id(), users.inDepartment(owner.id(),
                TaskFixture.createRequest("batch-rule-" + UUID.randomUUID(),
                        TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        assignees.replaceAssignees(owner.id(), taskId, List.of(member.id()));
        Task taskEntity = taskRepository.findById(taskId).orElseThrow();
        List<Long> actorIds = List.of(founder.id(), leader.id(), owner.id(), member.id(), outsider.id());

        for (long actorId : actorIds) {
            UserFact actor = users.find(actorId).orElseThrow();
            boolean single = taskPermissions.canView(actorId, taskEntity);
            boolean batch = taskPermissions.viewBatch(actorId, List.of(taskId), null).canView(taskId);
            assertEquals(single, batch, "task single/batch actor=" + actorId);
            assertEquals(targetAccess.canView(actor, TargetType.TASK, taskId),
                    targetAccess.viewBatch(actor, Map.of(TargetType.TASK, List.of(taskId)))
                            .canView(TargetType.TASK, taskId), "target task single/batch actor=" + actorId);
        }

        long journalId = journalWrites.save(owner, owner.id(), dates.today(),
                "batch-journal-" + UUID.randomUUID()).id();
        UserFact ownerFact = users.find(owner.id()).orElseThrow();
        for (long actorId : actorIds) {
            UserFact actor = users.find(actorId).orElseThrow();
            boolean single = journalAccess.can(actor, ownerFact, PermissionOperation.view);
            boolean batch = journalAccess.viewBatch(actor, List.of(journalId), null).canView(journalId);
            assertEquals(single, batch, "journal single/batch actor=" + actorId);
            assertEquals(targetAccess.canView(actor, TargetType.JOURNAL, journalId),
                    targetAccess.viewBatch(actor, Map.of(TargetType.JOURNAL, List.of(journalId)))
                            .canView(TargetType.JOURNAL, journalId), "target journal single/batch actor=" + actorId);
        }

        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "batch-customer-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                member.id(), false, false, false, false, null));
        for (long actorId : actorIds) {
            UserFact actor = users.find(actorId).orElseThrow();
            assertCustomerViewConsistent(actor, customerId);
        }
        customerUsers.remove(founder, customerId, member.id());
        try {
            UserFact memberFact = users.find(member.id()).orElseThrow();
            assertCustomerViewConsistent(memberFact, customerId);
            assertEquals(false, customerOperations.canViewBatch(memberFact, List.of(customerId))
                    .get(customerId), "revoked customer grant");
        } finally {
            customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    member.id(), false, false, false, false, null));
        }
        for (UserFact actor : List.of(founder, owner)) {
            PermissionCriterion criterion = customerOperations.managementCriterion(actor);
            assertEquals(customerOperations.canManage(actor),
                    customerOperations.canManage(actor, criterion), "management criterion reuse actor=" + actor.id());
        }

        long departmentId = jdbc.queryForObject(
                "select department_id from task where id=?", Long.class, taskId);
        jdbc.update("update department set status='DISABLED' where dept_id=?", departmentId);
        try {
            for (long actorId : actorIds) {
                assertEquals(taskPermissions.canView(actorId, taskEntity),
                        taskPermissions.viewBatch(actorId, List.of(taskId), null).canView(taskId),
                        "archived task single/batch actor=" + actorId);
            }
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?", departmentId);
        }
        jdbc.update("update journal set disabled=true where id=?", journalId);
        try {
            for (long actorId : actorIds) {
                UserFact actor = users.find(actorId).orElseThrow();
                assertFalse(journalAccess.viewBatch(actor, List.of(journalId), null).canView(journalId),
                        "disabled journal batch actor=" + actorId);
                assertFalse(targetAccess.canView(actor, TargetType.JOURNAL, journalId),
                        "disabled journal single target actor=" + actorId);
            }
        } finally {
            jdbc.update("update journal set disabled=false where id=?", journalId);
        }
        jdbc.update("update app_user set status='DISABLED' where user_id=?", owner.id());
        try {
            assertEquals(taskPermissions.canView(owner.id(), taskEntity),
                    taskPermissions.viewBatch(owner.id(), List.of(taskId), null).canView(taskId),
                    "departed owner single/batch");
            assertEquals(false, taskPermissions.viewBatch(owner.id(), List.of(taskId), null).canView(taskId));
        } finally {
            jdbc.update("update app_user set status='ENABLED' where user_id=?", owner.id());
        }
    }

    private void assertCustomerViewConsistent(UserFact actor, long customerId) {
        boolean single = customerOperations.canView(actor, customerId);
        boolean batch = customerOperations.canViewBatch(actor, List.of(customerId)).get(customerId);
        assertEquals(single, batch, "customer single/batch actor=" + actor.id());
    }

    @Test void sameResourceMultipleEventsReuseBatchPermissionButKeepEventFilters() {
        var owner = users.create(Role.EMPLOYEE);
        var member = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long taskId = task(owner.id());
        assignees.replaceAssignees(owner.id(), taskId, List.of(member.id()));
        long assignedEvent = notificationIdFor(taskId, "TASK", "TASK_ASSIGNED");
        comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "owner-comment"));
        long commentEvent = notificationIdFor(taskId, "TASK", "TASK_COMMENT_CREATED");
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        long resultEvent = notificationIdFor(taskId, "TASK", "TASK_REVIEW_APPROVED");
        long requestEvent = request(taskId);

        assertEquals(3, notices.unread(member.id()).unreadCount());
        var memberPage = notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
        assertEquals(Set.of(assignedEvent, commentEvent, resultEvent), idsOf(memberPage));
        assertTrue(memberPage.items().stream().allMatch(item -> "AVAILABLE".equals(item.targetAvailability())));
        assertTrue(notices.detail(member.id(), commentEvent).canVisitTarget());
        assertTrue(notices.detail(member.id(), resultEvent).canVisitTarget());

        assertEquals(1, notices.unread(owner.id()).unreadCount(), "评论作者排除");
        var ownerPage = notices.page(owner.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
        assertEquals(Set.of(resultEvent), idsOf(ownerPage));

        var reviewerPage = notices.page(reviewer.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
        assertTrue(idsOf(reviewerPage).contains(requestEvent));
        assertFalse(idsOf(reviewerPage).contains(resultEvent), "结果候选不含非负责人/非关联人");

        SqlCaptureStatementInspector.clear();
        assertEquals(3, notices.unread(member.id()).unreadCount());
        List<String> sql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(sql, "from task t1_0 where t1_0.id in"), "同一任务只查一次任务批次");
        assertEquals(1, sqlCount(sql, "from task_user tu1_0 where tu1_0.task_id in"), "同一任务只查一次关联批次");
        assertEquals(1, sqlCount(sql, "from role_permission"), "同一请求任务查看准则只读一次");
    }

    @Test void sameResourcePermissionEvaluatedOncePerRequestAndNextRequestReevaluates() {
        var owner = users.create(Role.EMPLOYEE);
        var member = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long taskId = task(owner.id());
        assignees.replaceAssignees(owner.id(), taskId, List.of(member.id()));
        comments.create(member, new CommentWrite(TargetType.TASK, taskId, "member-comment"));
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);

        SqlCaptureStatementInspector.clear();
        assertEquals(2, notices.unread(owner.id()).unreadCount());
        List<String> sql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(sql, "from task t1_0 where t1_0.id in"));
        assertEquals(1, sqlCount(sql, "from task_user tu1_0 where tu1_0.task_id in"));
        assertEquals(1, sqlCount(sql, "from role_permission"));

        jdbc.update("update role_permission set permission_entity_name='stp:view:task' "
                + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='task' and disabled=0");
        try {
            assertEquals(0, notices.unread(owner.id()).unreadCount(), "下一请求按新配置拒绝");
            assertEquals(0, notices.page(owner.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(owner.id(), notificationIdFor(taskId, "TASK", "TASK_REVIEW_APPROVED")))
                    .getCode());
        } finally {
            jdbc.update("update role_permission set permission_entity_name='hie:view:task' "
                    + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='task' and disabled=0");
        }
        assertEquals(2, notices.unread(owner.id()).unreadCount(), "下一请求读取恢复后的配置");
    }

    @Test void multiResourceBatchMatchesSingleRulesAcrossOrganizationDepartureAndRevocation() {
        UserFact founder = users.create(Role.FOUNDER);
        UserFact employee = users.create(Role.EMPLOYEE);
        UserFact archivedOwner = users.create(Role.EMPLOYEE);
        jdbc.update("insert into department(dept_name,leader_id,status,created_at,updated_at) "
                + "values(?,null,'ENABLED',current_timestamp,current_timestamp)",
                "test-dept-mixed-archive-" + UUID.randomUUID());
        long departmentId = jdbc.queryForObject(
                "select dept_id from department where dept_name like 'test-dept-mixed-archive-%' "
                        + "order by dept_id desc limit 1", Long.class);
        jdbc.update("update app_user set department_id=?, team_id=null where user_id=?",
                departmentId, archivedOwner.id());
        long taskId = task(archivedOwner.id());
        long taskRequest = request(taskId);

        long journalId = journalWrites.save(employee, employee.id(), dates.today(),
                "mixed-journal-" + UUID.randomUUID()).id();
        comments.create(founder, new CommentWrite(TargetType.JOURNAL, journalId, "prior-comment"));
        UserFact admin = users.create(Role.ADMIN);
        comments.create(admin, new CommentWrite(TargetType.JOURNAL, journalId, "journal-comment"));
        long journalEvent = notificationIdFor(journalId, "JOURNAL", "JOURNAL_COMMENT_CREATED");
        long liaisonRequest = createLiaisonRequest(founder, employee, "mixed-liaison");
        assertEquals(3, relationCount(taskRequest, founder.id()) + relationCount(journalEvent, founder.id())
                + relationCount(liaisonRequest, founder.id()));

        notices.read(founder.id(), journalEvent);
        assertEquals(2, notices.unread(founder.id()).unreadCount());
        assertEquals(3, notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total());

        users.remove(founder.id());
        assertEquals(0, notices.unread(founder.id()).unreadCount(), "用户事实缺失后未读为 0");
        assertEquals(0, notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total(),
                "用户事实缺失后列表为空");
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(founder.id(), liaisonRequest)).getCode());
        assertEquals(1, relationCount(taskRequest, founder.id()));
        assertEquals(1, relationCount(journalEvent, founder.id()));
        assertEquals(1, relationCount(liaisonRequest, founder.id()));
        assertNotNull(jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, journalEvent, founder.id()), "用户事实缺失不改写既有读态");
        users.role(founder.id(), Role.FOUNDER);
        assertEquals(2, notices.unread(founder.id()).unreadCount(), "恢复后未读重新计入");
        assertEquals(3, notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total());
        assertNotNull(notices.detail(founder.id(), journalEvent).readAt(), "恢复后读态保持");

        jdbc.update("update department set status='DISABLED' where dept_id=?", departmentId);
        try {
            assertEquals(2, notices.page(founder.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total(),
                    "混合资源中仅归档任务退出");
            assertEquals(1, notices.unread(founder.id()).unreadCount(),
                    "未读只保留仍可读的未读通知");
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(founder.id(), taskRequest)).getCode());
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?", departmentId);
        }
        assertEquals(3, notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total());

        UserFact member = users.create(Role.EMPLOYEE);
        long customerId = ((Number) customers.create(founder, new CustomerDtos.CreateRequest(
                "mixed-customer-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                member.id(), false, false, false, false, null));
        var liaison = liaisons.create(member, customerId, new CustomerDtos.CustomerLiaisonCreateRequest(
                java.time.Instant.now().minusSeconds(60), "混合对接正文"));
        liaisons.review(founder, customerId, liaison.id(),
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, null));
        long liaisonResult = notificationIdFor(liaison.id(), "CUSTOMER_LIAISON", "CUSTOMER_LIAISON_APPROVED");
        assertEquals(1, notices.unread(member.id()).unreadCount());
        assertTrue(notices.detail(member.id(), liaisonResult).canVisitTarget());
        customerUsers.remove(founder, customerId, member.id());
        try {
            assertEquals(0, notices.unread(member.id()).unreadCount(), "客户授权撤销后未读为 0");
            assertEquals(0, notices.page(member.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL).total());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(member.id(), liaisonResult)).getCode());
            assertEquals(1, relationCount(liaisonResult, member.id()), "收件关系保留");
        } finally {
            customerUsers.create(founder, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    member.id(), false, false, false, false, null));
        }
        assertEquals(1, notices.unread(member.id()).unreadCount(), "客户授权恢复后重新计入");
        assertTrue(notices.detail(member.id(), liaisonResult).canVisitTarget());
    }

    @Test void batchReadPathsKeepArchiveHistoryCommentAndDeletedRelationExclusions() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long readableTask = task(owner.id());
        long readableRequest = request(readableTask);

        long archivedTask = task(owner.id());
        long archivedRequest = request(archivedTask);
        jdbc.update("insert into department(dept_name,leader_id,status,created_at,updated_at) "
                + "values(?,null,'ENABLED',current_timestamp,current_timestamp)",
                "test-dept-archive-" + UUID.randomUUID());
        long archivedDept = jdbc.queryForObject(
                "select dept_id from department where dept_name like 'test-dept-archive-%' order by dept_id desc limit 1",
                Long.class);
        jdbc.update("update task set department_id=? where id=?", archivedDept, archivedTask);
        jdbc.update("update department set status='DISABLED' where dept_id=?", archivedDept);
        try {
            long taskId = task(owner.id());
            assignees.replaceAssignees(owner.id(), taskId, List.of(reviewer.id()));
            long assignedEvent = notificationIdFor(taskId, "TASK", "TASK_ASSIGNED");
            comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "disabled-comment"));
            long disabledComment = notificationIdFor(taskId, "TASK", "TASK_COMMENT_CREATED");
            jdbc.update("update comment set disabled=true where comment_id="
                            + "(select comment_id from notification where id=?)", disabledComment);
            comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "active-comment"));
            long activeComment = notificationIdFor(taskId, "TASK", "TASK_COMMENT_CREATED");
            long toDelete = notificationIdFor(taskId, "TASK", "TASK_REVIEW_REQUESTED");
            notices.delete(reviewer.id(), toDelete);

            var all = notices.page(reviewer.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
            assertEquals(Set.of(readableRequest, assignedEvent, activeComment), idsOf(all),
                    "同请求混合可读与不可读通知只保留可读项");
            assertEquals(3, notices.unread(reviewer.id()).unreadCount());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(reviewer.id(), archivedRequest)).getCode());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(reviewer.id(), disabledComment)).getCode());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(reviewer.id(), toDelete)).getCode());
            assertEquals("AVAILABLE", notices.detail(reviewer.id(), readableRequest).targetAvailability());
            assertEquals("AVAILABLE", notices.detail(reviewer.id(), activeComment).targetAvailability());
            assertEquals(1, relationCount(disabledComment, reviewer.id()), "评论不可用不删除收件关系");
            assertNotNull(jdbc.queryForObject(
                    "select deleted_at from notification_user where notification_id=? and user_id=?",
                    java.sql.Timestamp.class, toDelete, reviewer.id()), "个人删除保留 deletedAt");
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?", archivedDept);
        }
    }

    @Test void batchUnreadPageAndDetailStayConsistentWithRepeatedResourceEvents() {
        var owner = users.create(Role.EMPLOYEE);
        var member = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long taskId = task(owner.id());
        assignees.replaceAssignees(owner.id(), taskId, List.of(member.id()));
        comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "first-comment"));
        comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "second-comment"));
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        long commentOne = notificationIdFor(taskId, "TASK", "TASK_COMMENT_CREATED");
        List<Long> allIds = jdbc.queryForList(
                "select n.id from notification n join notification_user u on u.notification_id=n.id "
                        + "where u.user_id=? and n.target_type='TASK' and n.target_id=? and u.deleted_at is null "
                        + "order by n.id", Long.class, member.id(), taskId);
        assertEquals(4, allIds.size());
        assertEquals(4, notices.unread(member.id()).unreadCount());

        var first = notices.page(member.id(), 0, 2,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
        var second = notices.page(member.id(), 1, 2,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL);
        assertEquals(4, first.total());
        assertEquals(4, second.total());
        assertFalse(first.last());
        assertTrue(second.last());
        Set<Long> paged = new LinkedHashSet<>(idsOf(first));
        paged.addAll(idsOf(second));
        assertEquals(Set.copyOf(allIds), paged);
        assertEquals(4, notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.UNREAD, NotificationDtos.EventCategory.ALL).total());
        assertEquals(2, notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.COMMENT).total());
        assertEquals(1, notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.UPDATE).total());
        assertEquals(1, notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW).total());
        assertEquals(0, notices.page(member.id(), 0, 20,
                NotificationDtos.InboxFilter.PENDING, NotificationDtos.EventCategory.ALL).total());
        for (long id : allIds) {
            var detail = notices.detail(member.id(), id);
            assertEquals("AVAILABLE", detail.targetAvailability());
            assertEquals(taskId, detail.targetId());
            assertTrue(detail.canVisitTarget());
        }
        assertTrue(commentOne > 0);
    }

    @Test void unreadPermissionQueryCountScalesWithDistinctResourcesAndChunksNotDuplicates() {
        UserFact owner = users.create(Role.EMPLOYEE);
        UserFact reviewer = users.create(Role.FOUNDER);
        long firstTask = task(owner.id());
        long secondTask = task(owner.id());
        tasks.review(reviewer.id(), firstTask, ReviewDecision.ACCEPT);
        tasks.review(reviewer.id(), secondTask, ReviewDecision.ACCEPT);
        long firstResult = notificationIdFor(firstTask, "TASK", "TASK_REVIEW_APPROVED");
        long secondResult = notificationIdFor(secondTask, "TASK", "TASK_REVIEW_APPROVED");
        assertTrue(firstResult > 0 && secondResult > 0);

        SqlCaptureStatementInspector.clear();
        assertEquals(2, notices.unread(owner.id()).unreadCount());
        List<String> baseline = SqlCaptureStatementInspector.statements();
        long baselineTotal = baseline.size();
        long baselineTask = sqlCount(baseline, "from task t1_0 where t1_0.id in");
        long baselineAssignment = sqlCount(baseline, "from task_user tu1_0 where tu1_0.task_id in");
        long baselineCriterion = sqlCount(baseline, "from role_permission");
        assertEquals(1, baselineTask);
        assertEquals(1, baselineAssignment);
        assertEquals(1, baselineCriterion);

        insertResultNotification(owner.id(), firstTask, 9_000_001L);
        insertResultNotification(owner.id(), secondTask, 9_000_002L);
        SqlCaptureStatementInspector.clear();
        assertEquals(4, notices.unread(owner.id()).unreadCount(), "重复通知按条计数");
        List<String> duplicate = SqlCaptureStatementInspector.statements();
        assertEquals(baselineTotal, duplicate.size(), "重复通知不增加查询总数");
        assertEquals(baselineTask, sqlCount(duplicate, "from task t1_0 where t1_0.id in"));
        assertEquals(baselineAssignment, sqlCount(duplicate, "from task_user tu1_0 where tu1_0.task_id in"));
        assertEquals(baselineCriterion, sqlCount(duplicate, "from role_permission"));

        UserFact bulkOwner = users.create(Role.EMPLOYEE);
        long templateTask = task(bulkOwner.id());
        Long departmentId = jdbc.queryForObject(
                "select department_id from task where id=?", Long.class, templateTask);
        long base = 5_000_000_000L + (bulkOwner.id() % 100_000L) * 1_000L;
        List<Object[]> taskArgs = new ArrayList<>();
        for (int i = 0; i < 500; i++) {
            taskArgs.add(new Object[]{base + i, "bulk-task-" + bulkOwner.id() + "-" + i,
                    bulkOwner.id(), departmentId, bulkOwner.id(),
                    java.sql.Timestamp.from(java.time.Instant.now()),
                    java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(3600)),
                    java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(3600)),
                    "IN_PROGRESS", 0, java.sql.Timestamp.from(java.time.Instant.now()), 0L});
        }
        jdbc.batchUpdate("insert into task(id,name,detail,creator_id,department_id,responsible_user_id,"
                + "start_time,end_time,effective_end_time,status,all_day,created_time,notification_revision) "
                + "values(?,?,'bulk',?,?,?,?,?,?,?,?,?,?)", taskArgs);
        List<Object[]> notificationArgs = new ArrayList<>();
        for (int i = 0; i < 500; i++) {
            notificationArgs.add(new Object[]{base + i, bulkOwner.id()});
        }
        jdbc.batchUpdate("insert into notification(event_type,target_type,target_id,task_revision,occurred_at,"
                + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,resolution_state,created_at) "
                + "values('TASK_REVIEW_APPROVED','TASK',?,1,current_timestamp,?,'测试','标题','摘要','任务',"
                + "'NOT_REQUIRED',current_timestamp)", notificationArgs);
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at) "
                + "select n.id, ?, current_timestamp from notification n where n.target_type='TASK' "
                + "and n.target_id in (select id from task where name like ?)",
                bulkOwner.id(), "bulk-task-" + bulkOwner.id() + "-%");

        SqlCaptureStatementInspector.clear();
        assertEquals(500, notices.unread(bulkOwner.id()).unreadCount());
        List<String> chunkOne = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(chunkOne, "from task t1_0 where t1_0.id in"), "500 资源一个分块");
        assertEquals(1, sqlCount(chunkOne, "from task_user tu1_0 where tu1_0.task_id in"), "500 资源一个关联分块");

        taskArgs.clear();
        taskArgs.add(new Object[]{base + 500, "bulk-task-" + bulkOwner.id() + "-500",
                bulkOwner.id(), departmentId, bulkOwner.id(),
                java.sql.Timestamp.from(java.time.Instant.now()),
                java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(3600)),
                java.sql.Timestamp.from(java.time.Instant.now().plusSeconds(3600)),
                "IN_PROGRESS", 0, java.sql.Timestamp.from(java.time.Instant.now()), 0L});
        jdbc.update("insert into task(id,name,detail,creator_id,department_id,responsible_user_id,"
                + "start_time,end_time,effective_end_time,status,all_day,created_time,notification_revision) "
                + "values(?,?,'bulk',?,?,?,?,?,?,?,?,?,?)", taskArgs.get(0));
        jdbc.update("insert into notification(event_type,target_type,target_id,task_revision,occurred_at,"
                + "actor_id,actor_name_snapshot,title,body_summary,target_name_snapshot,resolution_state,created_at) "
                + "values('TASK_REVIEW_APPROVED','TASK',?,1,current_timestamp,?,'测试','标题','摘要','任务',"
                + "'NOT_REQUIRED',current_timestamp)", base + 500, bulkOwner.id());
        jdbc.update("insert into notification_user(notification_id,user_id,delivered_at) "
                + "select n.id, ?, current_timestamp from notification n where n.target_type='TASK' "
                + "and n.target_id=? and n.event_type='TASK_REVIEW_APPROVED'", bulkOwner.id(), base + 500);
        SqlCaptureStatementInspector.clear();
        assertEquals(501, notices.unread(bulkOwner.id()).unreadCount());
        List<String> chunkTwo = SqlCaptureStatementInspector.statements();
        assertEquals(2, sqlCount(chunkTwo, "from task t1_0 where t1_0.id in"), "501 资源跨分块两条任务查询");
        assertEquals(2, sqlCount(chunkTwo, "from task_user tu1_0 where tu1_0.task_id in"), "501 资源跨分块两条关联查询");
        assertEquals(1, sqlCount(chunkTwo, "from role_permission"), "分块不增加权限准则读取");
        long bulkFirstNotification = jdbc.queryForObject(
                "select id from notification where target_type='TASK' and target_id=? "
                        + "and event_type='TASK_REVIEW_APPROVED'", Long.class, base);
        assertEquals("AVAILABLE", notices.detail(bulkOwner.id(), bulkFirstNotification).targetAvailability());

        UserFact founder = users.create(Role.FOUNDER);
        UserFact author = users.create(Role.EMPLOYEE);
        for (int i = 0; i < 3; i++) {
            assertTrue(createLiaisonRequest(founder, author, "liaison-count-" + i) > 0);
        }
        SqlCaptureStatementInspector.clear();
        var page = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW);
        assertTrue(page.total() >= 3);
        List<String> listSql = SqlCaptureStatementInspector.statements();
        assertEquals(3, sqlCount(listSql, "from role_permission"),
                "列表 SQL 谓词、细筛和渲染合计只读一次 cust edit 管理准则");

        UserFact freshFounder = users.create(Role.FOUNDER);
        SqlCaptureStatementInspector.clear();
        org.mockito.Mockito.clearInvocations(organizationJdbc);
        assertEquals(0, notices.page(freshFounder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW).total());
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1))
                .findPerson(freshFounder.id());
        List<String> emptyListSql = SqlCaptureStatementInspector.statements();
        assertEquals(3, sqlCount(emptyListSql, "from role_permission"),
                "页内无对接通知也复用谓词前取得的同一判定");
    }

    @Test void nextRequestPicksUpPermissionConfigurationAndAuthorizationChanges() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long taskId = task(owner.id());
        tasks.review(reviewer.id(), taskId, ReviewDecision.ACCEPT);
        long resultId = notificationIdFor(taskId, "TASK", "TASK_REVIEW_APPROVED");
        assertTrue(idsOf(notices.page(owner.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL)).contains(resultId));

        jdbc.update("update role_permission set permission_entity_name='stp:view:task' "
                + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='task' and disabled=0");
        try {
            assertFalse(idsOf(notices.page(owner.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL)).contains(resultId));
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(owner.id(), resultId)).getCode());
        } finally {
            jdbc.update("update role_permission set permission_entity_name='hie:view:task' "
                    + "where role_name='EMPLOYEE' and operation_name='view' and resource_name='task' and disabled=0");
        }
        assertTrue(idsOf(notices.page(owner.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL)).contains(resultId));

        long departmentId = jdbc.queryForObject(
                "select department_id from task where id=?", Long.class, taskId);
        jdbc.update("update department set status='DISABLED' where dept_id=?", departmentId);
        try {
            assertFalse(idsOf(notices.page(owner.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL)).contains(resultId));
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(owner.id(), resultId)).getCode());
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?", departmentId);
        }
        assertTrue(notices.detail(owner.id(), resultId).canVisitTarget());

        UserFact member = users.create(Role.EMPLOYEE);
        long customerId = ((Number) customers.create(reviewer, new CustomerDtos.CreateRequest(
                "auth-change-" + UUID.randomUUID(), "ENTERPRISE", null, null, null, null))
                .get("id")).longValue();
        customerUsers.create(reviewer, customerId, new CustomerDtos.CustomerUserCreateRequest(
                member.id(), false, false, false, false, null));
        var liaison = liaisons.create(member, customerId, new CustomerDtos.CustomerLiaisonCreateRequest(
                java.time.Instant.now().minusSeconds(60), "授权变化正文"));
        liaisons.review(reviewer, customerId, liaison.id(),
                new CustomerDtos.CustomerLiaisonReviewRequest(ReviewDecision.ACCEPT, null));
        long liaisonResult = notificationIdFor(liaison.id(), "CUSTOMER_LIAISON", "CUSTOMER_LIAISON_APPROVED");
        assertTrue(notices.detail(member.id(), liaisonResult).canVisitTarget());
        customerUsers.remove(reviewer, customerId, member.id());
        try {
            assertFalse(idsOf(notices.page(member.id(), 0, 20,
                    NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.ALL)).contains(liaisonResult));
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(member.id(), liaisonResult)).getCode());
        } finally {
            customerUsers.create(reviewer, customerId, new CustomerDtos.CustomerUserCreateRequest(
                    member.id(), false, false, false, false, null));
        }
        assertTrue(notices.detail(member.id(), liaisonResult).canVisitTarget());
    }

    @Test void journalOnlyBatchUsesOneOrganizationSnapshot() {
        UserFact founder = users.create(Role.FOUNDER);
        UserFact employee = users.create(Role.EMPLOYEE);
        UserFact admin = users.create(Role.ADMIN);
        long journalId = journalWrites.save(employee, employee.id(), dates.today(),
                "journal-only-" + UUID.randomUUID()).id();
        comments.create(founder, new CommentWrite(TargetType.JOURNAL, journalId, "prior"));
        comments.create(admin, new CommentWrite(TargetType.JOURNAL, journalId, "event"));
        long journalEvent = notificationIdFor(journalId, "JOURNAL", "JOURNAL_COMMENT_CREATED");
        assertEquals(1, relationCount(journalEvent, founder.id()));

        SqlCaptureStatementInspector.clear();
        org.mockito.Mockito.clearInvocations(organizationJdbc);
        assertEquals(1, notices.unread(founder.id()).unreadCount());
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1)).snapshot();
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.never())
                .findPerson(org.mockito.ArgumentMatchers.anyLong());
        List<String> sql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(sql, "from journal j1_0 where j1_0.id in"));
        assertEquals(1, sqlCount(sql, "from role_permission"));
    }

    @Test void readAndMarkUnreadReuseRequestSnapshotAndIncrementalFacts() {
        UserFact founder = users.create(Role.FOUNDER);
        UserFact employee = users.create(Role.EMPLOYEE);
        UserFact admin = users.create(Role.ADMIN);
        long taskId = task(employee.id());
        long taskRequest = request(taskId);
        long journalId = journalWrites.save(employee, employee.id(), dates.today(),
                "incremental-journal-" + UUID.randomUUID()).id();
        comments.create(founder, new CommentWrite(TargetType.JOURNAL, journalId, "prior"));
        comments.create(admin, new CommentWrite(TargetType.JOURNAL, journalId, "event"));
        long journalEvent = notificationIdFor(journalId, "JOURNAL", "JOURNAL_COMMENT_CREATED");
        assertEquals(1, relationCount(taskRequest, founder.id()));
        assertEquals(1, relationCount(journalEvent, founder.id()));
        assertEquals(2, notices.unread(founder.id()).unreadCount());

        SqlCaptureStatementInspector.clear();
        org.mockito.Mockito.clearInvocations(organizationJdbc);
        assertEquals(1, notices.read(founder.id(), taskRequest).unreadCount());
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1)).snapshot();
        List<String> readSql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(readSql, "from task t1_0 where t1_0.id in"));
        assertEquals(1, sqlCount(readSql, "from task_user tu1_0 where tu1_0.task_id in"));
        assertEquals(1, sqlCount(readSql, "from journal j1_0 where j1_0.id in"));

        SqlCaptureStatementInspector.clear();
        org.mockito.Mockito.clearInvocations(organizationJdbc);
        assertEquals(2, notices.markUnread(founder.id(), taskRequest).unreadCount());
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1)).snapshot();
        List<String> markUnreadSql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(markUnreadSql, "from task t1_0 where t1_0.id in"));
        assertEquals(1, sqlCount(markUnreadSql, "from task_user tu1_0 where tu1_0.task_id in"));
        assertEquals(1, sqlCount(markUnreadSql, "from journal j1_0 where j1_0.id in"));
    }

    @Test void pageSharesCandidateReviewerAndRenderFactsWithOneSnapshot() {
        UserFact owner = users.create(Role.EMPLOYEE);
        UserFact founder = users.create(Role.FOUNDER);
        long taskId = task(owner.id());
        assignees.replaceAssignees(owner.id(), taskId, List.of(founder.id()));
        comments.create(owner, new CommentWrite(TargetType.TASK, taskId, "page-comment"));
        assertTrue(relationCount(request(taskId), founder.id()) == 1);

        SqlCaptureStatementInspector.clear();
        org.mockito.Mockito.clearInvocations(organizationJdbc);
        var page = notices.page(founder.id(), 0, 20,
                NotificationDtos.InboxFilter.ALL, NotificationDtos.EventCategory.REVIEW);
        assertTrue(page.total() >= 1);
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1)).snapshot();
        org.mockito.Mockito.verify(organizationJdbc, org.mockito.Mockito.times(1))
                .findPerson(founder.id());
        List<String> sql = SqlCaptureStatementInspector.statements();
        assertEquals(1, sqlCount(sql, "from task t1_0 where t1_0.id in"),
                "候选审核人与页内渲染共享同一任务批次");
        assertEquals(1, sqlCount(sql, "from task_user tu1_0 where tu1_0.task_id in"),
                "候选审核人与页内渲染共享同一关联批次");
        assertEquals(3, sqlCount(sql, "from role_permission"),
                "列表任务查看与客户准则各只读取一次");
    }
}
