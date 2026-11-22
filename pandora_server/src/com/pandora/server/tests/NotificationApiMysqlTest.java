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
        assertEquals(0,notices.page(reviewer.id(),0,1,pending,any).total());
        assertEquals(4,notices.page(reviewer.id(),0,1,all,any).total());
        assertEquals(3,notices.unread(reviewer.id()).unreadCount());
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
    @Test void resourceDenialHasNoMaskedDetailFallback() throws Exception {
        var owner=users.create(Role.EMPLOYEE);
        var head=users.create(Role.TEAM_LEAD);
        // 测试身份和当前组织事实落到真实 app_user/department/team：任务负责人是员工，
        // 当前唯一审核人（团队长）是真实收件人；不再用 ADMIN 审核或旧脱敏详情。
        TestDatabaseFixtures.upsertUser(jdbc,owner.id(),"notice-owner-"+owner.id(),"owner","员工");
        TestDatabaseFixtures.upsertUser(jdbc,head.id(),"notice-head-"+head.id(),"head","团队长");
        int departmentId=jdbc.queryForObject(
                "select coalesce(max(dept_id),0)+1 from department",Integer.class);
        int teamId=jdbc.queryForObject(
                "select coalesce(max(team_id),0)+1 from team",Integer.class);
        jdbc.update("insert into department(dept_id,dept_name,status,created_at,updated_at) "
                        +"values(?,?, 'ENABLED',current_timestamp(3),current_timestamp(3))",
                departmentId,"notice-dept-"+owner.id());
        jdbc.update("insert into team(team_id,team_name,dept_id,leader_id,status,created_at,updated_at) "
                        +"values(?,?,?,?, 'ENABLED',current_timestamp(3),current_timestamp(3))",
                teamId,"notice-team-"+owner.id(),departmentId,head.id());
        jdbc.update("update app_user set department_id=?,team_id=? where user_id=?",
                departmentId,teamId,owner.id());
        jdbc.update("update app_user set department_id=?,team_id=? where user_id=?",
                departmentId,teamId,head.id());

        long task=tasks.create(owner.id(),TaskFixture.createRequest(
                "resource-denial-"+UUID.randomUUID(),TaskFixture.at(1),TaskFixture.at(5),
                List.of(),departmentId)).task().id();
        long request=request(task);
        String auth=users.authorization(head);
        assertEquals(1,jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=? and deleted_at is null",
                Integer.class,request,head.id()),"初始应有历史收件关系");

        Map<String,Object> relationBefore=relationSnapshot(request,head.id());
        Map<String,Object> eventBefore=eventSnapshot(request);
        try {
            // 资源失权：本人仍保留历史关系，但已不在该任务的团队锚点上。
            jdbc.update("update app_user set team_id=NULL where user_id=?",head.id());
            assertNoActiveNotification(head.id(),request,auth);
            assertEquals(relationBefore,relationSnapshot(request,head.id()),
                    "失权查询不得读取或改写历史关系 read_at/deleted_at");
            assertEquals(eventBefore,eventSnapshot(request),"失权查询不得改写事件处理事实");

            // 恢复组织锚点后，部门归档派生普通 getter 不可见；详情/标读同样拒绝，不返回占位详情。
            jdbc.update("update app_user set team_id=? where user_id=?",teamId,head.id());
            jdbc.update("update department set status='DISABLED' where dept_id=?",departmentId);
            assertNoActiveNotification(head.id(),request,auth);
            assertEquals(relationBefore,relationSnapshot(request,head.id()),
                    "归档查询不得读取或改写历史关系 read_at/deleted_at");
            assertEquals(eventBefore,eventSnapshot(request),"归档查询不得改写事件处理事实");
        } finally {
            jdbc.update("update department set status='ENABLED' where dept_id=?",departmentId);
            jdbc.update("update app_user set team_id=? where user_id=?",teamId,head.id());
        }
    }

    private void assertNoActiveNotification(long userId,long request,String auth) throws Exception {
        for (var filter:List.of(
                com.pandora.server.requests.NotificationDtos.InboxFilter.ALL,
                com.pandora.server.requests.NotificationDtos.InboxFilter.UNREAD,
                com.pandora.server.requests.NotificationDtos.InboxFilter.PENDING)) {
            assertEquals(0,notices.page(userId,0,20,filter,
                            com.pandora.server.requests.NotificationDtos.EventCategory.ALL).total(),
                    "失权/归档后 "+filter+" total 必须排除");
        }
        assertEquals(0,notices.unread(userId).unreadCount(),"失权/归档后未读数必须排除");
        assertNotificationDenied(()->notices.detail(userId,request));
        assertNotificationDenied(()->notices.read(userId,request));
        http.perform(get("/api/notifications/"+request).header("Authorization",auth))
                .andExpect(status().is4xxClientError());
        http.perform(put("/api/notifications/"+request+"/read").header("Authorization",auth))
                .andExpect(status().is4xxClientError());
    }

    private static void assertNotificationDenied(Runnable action) {
        ApiException failure=assertThrows(ApiException.class,action::run);
        assertTrue(failure.getCode()==ErrorCode.FORBIDDEN
                        ||failure.getCode()==ErrorCode.NOT_FOUND,
                "失权/归档通知详情与标读必须按当前权限或不存在拒绝，实际 "+failure.getCode());
    }

    private Map<String,Object> relationSnapshot(long notificationId,long userId) {
        return jdbc.queryForMap("select read_at,deleted_at,delivered_at from notification_user "
                +"where notification_id=? and user_id=?",notificationId,userId);
    }

    private Map<String,Object> eventSnapshot(long notificationId) {
        return jdbc.queryForMap("select resolution_state,processed_by,processed_at,"
                +"request_notification_id from notification where id=?",notificationId);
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
        http.perform(get("/api/notifications/"+request).header("Authorization",users.authorization(head)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data.canVisitTarget").value(true))
                .andExpect(jsonPath("$.data.canProcess").value(false));
        assertEquals(ErrorCode.FORBIDDEN,assertThrows(ApiException.class,
                ()->tasks.review(head.id(),task,ReviewDecision.ACCEPT,request)).getCode());
        assertNull(notices.detail(head.id(),request).readAt());
    }
}
