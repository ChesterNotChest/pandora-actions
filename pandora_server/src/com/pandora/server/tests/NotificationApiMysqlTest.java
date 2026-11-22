package com.pandora.server.tests;

import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import java.util.*;
import java.util.concurrent.*;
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

@SpringBootTest @AutoConfigureMockMvc @ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class NotificationApiMysqlTest {
    @Autowired MockMvc http;
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @org.springframework.test.context.bean.override.mockito.MockitoSpyBean
    BusinessTime businessTime;

    long task(long owner) {
        return tasks.create(owner,TaskFixture.createRequest("api-notice-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))).task().id();
    }
    long request(long task) {
        return jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
    }
    @Autowired CommentService comments;
    @Test void filtersIntersectBeforePagingAndPendingUsesCurrentRights() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.ADMIN);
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
        var newcomer=users.create(Role.ADMIN);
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
        var first=users.create(Role.ADMIN);
        var second=users.create(Role.ADMIN);
        long id=request(task(owner.id()));
        String auth=users.authorization(first);
        notices.read(first.id(),id);
        assertEquals(0,notices.unread(first.id()).unreadCount());
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(1));
        assertNull(notices.detail(first.id(),id).readAt());
        notices.markUnread(first.id(),id);
        assertEquals(1,notices.unread(first.id()).unreadCount());
        http.perform(delete("/api/notifications/"+id).header("Authorization",auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.unreadCount").value(0));
        var deletedAt=jdbc.queryForObject("select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,id,first.id());
        assertNotNull(deletedAt);
        notices.delete(first.id(),id);
        assertEquals(deletedAt,jdbc.queryForObject("select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class,id,first.id()));
        for(var filter:com.pandora.server.requests.NotificationDtos.InboxFilter.values())
            assertEquals(0,notices.page(first.id(),0,1,filter,com.pandora.server.requests.NotificationDtos.EventCategory.ALL).total());
        http.perform(get("/api/notifications/"+id).header("Authorization",auth)).andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+id+"/read").header("Authorization",auth)).andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",auth)).andExpect(status().isForbidden());
        assertEquals(1,notices.unread(second.id()).unreadCount());
        assertEquals("OPEN",notices.detail(second.id(),id).resolutionState().name());
        assertEquals(1,jdbc.queryForObject("select count(*) from notification where id=?",Integer.class,id));
        var outsider=users.create(Role.ADMIN);
        http.perform(delete("/api/notifications/"+id).header("Authorization",users.authorization(outsider))).andExpect(status().isForbidden());
        http.perform(put("/api/notifications/"+id+"/unread").header("Authorization",users.authorization(outsider))).andExpect(status().isForbidden());
        http.perform(delete("/api/notifications/"+id)).andExpect(status().isUnauthorized());
        http.perform(delete("/api/notifications/"+Long.MAX_VALUE).header("Authorization",auth)).andExpect(status().isNotFound());
    }

    @Test void authenticationMembershipAndNotFoundAreDistinct() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reviewer=users.create(Role.ADMIN);
        long request=request(task(owner.id()));
        var newcomer=users.create(Role.ADMIN);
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
        var reviewer=users.create(Role.ADMIN);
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
        var second=users.create(Role.ADMIN);
        users.manage(head,owner);
        long task=task(owner.id()), request=request(task);
        tasks.review(second.id(),task,ReviewDecision.ACCEPT);
        assertEquals(1,notices.unread(head.id()).unreadCount());
        users.manage(head); // Role unchanged; current organization visibility was withdrawn.
        String auth=users.authorization(head);
        // 资格派生：失权收件人详情拒绝（403），不再脱敏放行。
        http.perform(get("/api/notifications/"+request).header("Authorization",auth))
                .andExpect(status().isForbidden());
        // 资格未变的另一收件人：已处理请求仍可读取，读态独立。
        assertNull(notices.detail(second.id(),request).readAt(), "资格未变的收件人读态独立");
        // 归档由部门逻辑删除派生：普通 getter 与通知资格同时拒绝。
        jdbc.update("update department set status='DISABLED' "
                + "where dept_id=(select department_id from task where id=?)", task);
        try {
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(head.id(),request)).getCode());
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(second.id(),request)).getCode(), "归档目标对所有收件人同源拒绝");
            assertEquals(0,notices.unread(head.id()).unreadCount(), "失权历史退出未读统计");
            assertThrows(ApiException.class, () -> notices.read(head.id(),request), "标读资格同源拒绝");
        } finally {
            jdbc.update("update department set status='ENABLED' "
                    + "where dept_id=(select department_id from task where id=?)", task);
        }
    }
    @Test void concurrentPersonalReadsKeepFirstTimeAndDoNotReadOtherRecipient() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var first=users.create(Role.ADMIN);
        var second=users.create(Role.FOUNDER);
        long request=request(task(owner.id()));
        var start=new CountDownLatch(1);var pool=Executors.newFixedThreadPool(2);
        try {
            var a=pool.submit(()->{start.await();return notices.read(first.id(),request);});
            var b=pool.submit(()->{start.await();return notices.read(first.id(),request);});
            start.countDown();
            assertEquals(a.get(20,TimeUnit.SECONDS).readAt(),b.get(20,TimeUnit.SECONDS).readAt());
            assertEquals(0,notices.unread(first.id()).unreadCount());
            assertNull(notices.detail(second.id(),request).readAt());
        } finally {start.countDown();pool.shutdownNow();}
    }
    @Test void delayedReadCannotRestoreDeletedMembership() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var reader=users.create(Role.ADMIN);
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
        var reader=users.create(Role.ADMIN);
        var other=users.create(Role.FOUNDER);
        long request=request(task(owner.id()));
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
            var loser=pool.submit(()->notices.read(reader.id(),request));
            assertTrue(beforeUpdate.await(20,TimeUnit.SECONDS));
            var winner=notices.read(reader.id(),request);
            assertNotNull(winner.readAt());
            winnerCommitted.countDown();
            var result=loser.get(20,TimeUnit.SECONDS);
            assertEquals(winner.readAt(),result.readAt());
            assertEquals(0,result.unreadCount());
            assertNull(notices.detail(other.id(),request).readAt());
        } finally {winnerCommitted.countDown();pool.shutdownNow();}
    }
    @Test void losingProcessingRightKeepsVisibleTargetButDisablesReview() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var head=users.create(Role.TEAM_LEAD);
        users.manage(head,owner);
        TestDatabaseFixtures.upsertUser(jdbc,head.id(),"notice-readonly-"+head.id(),"head","团队长");
        long task=tasks.create(owner.id(),TaskFixture.createRequest("read-only-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5),List.of(head.id()))).task().id();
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
}
