package com.pandora.server.tests;

import com.pandora.server.schema.Role;
import com.pandora.server.services.*;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import static org.junit.jupiter.api.Assertions.*;

/**
 * 通知收件修正编排的真实 MySQL 回归：
 * 离职级联把收件置无效但历史保留、待处理排除无效收件、权限恢复翻回有效且不补发。
 */
@SpringBootTest @ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named="PANDORA_MYSQL_TEST",matches="true")
class NotificationDeliveryMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired UserService users;
    @Autowired NotificationDeliveryCorrectionService corrections;
    @Autowired RelationLifecycleService relationLifecycle;
    @Autowired ModuleTestConfiguration.TestUsers identities;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager transactionManager;

    TransactionTemplate tx() { return new TransactionTemplate(transactionManager); }

    long task(long owner) {
        return tasks.create(owner,TaskFixture.createRequest("delivery-correction-"+UUID.randomUUID(),
                TaskFixture.at(1),TaskFixture.at(5))).task().id();
    }

    long requestNotification(long task) {
        return jdbc.queryForObject("select active_request_notification_id from task where id=?",Long.class,task);
    }

    int deliveryActive(long notification,long user) {
        return jdbc.queryForObject(
                "select delivery_active from notification_user where notification_id=? and user_id=?",
                Integer.class,notification,user);
    }

    int relationRows(long notification,long user) {
        return jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class,notification,user);
    }

    @Test void departureMarksDeliveriesInactiveWhileHistoryStaysReadable() {
        var owner=identities.create(Role.EMPLOYEE);
        var reviewer=identities.create(Role.ADMIN);
        var admin=identities.create(Role.ADMIN);
        long taskId=task(owner.id());
        long request=requestNotification(taskId);

        assertEquals(1,notices.page(reviewer.id(),0,20).total());
        assertEquals(1,notices.unread(reviewer.id()).unreadCount());

        // 离职级联：关系失效后统一刷新通知收件（同一事务、幂等、只翻转标记）。
        users.disable(new UserFact(admin.id(),Role.ADMIN),reviewer.id());

        assertEquals(0,deliveryActive(request,reviewer.id()));
        assertEquals(1,relationRows(request,reviewer.id()),"历史关系行保留，不物理删除");

        // 历史状态保留：默认列表与未读总数不变，详情仍可读（无处理入口，也不自动标读）。
        assertEquals(1,notices.page(reviewer.id(),0,20).total());
        assertEquals(1,notices.unread(reviewer.id()).unreadCount());
        var detail=notices.detail(reviewer.id(),request);
        assertEquals("OPEN",detail.resolutionState());
        assertFalse(detail.canProcess(),"无效收件的处理入口关闭");

        // 待处理筛选排除无效收件；任务既有状态与审核轮次不受修正影响。
        assertEquals(0,notices.page(reviewer.id(),0,20,
                com.pandora.server.requests.NotificationDtos.InboxFilter.PENDING,
                com.pandora.server.requests.NotificationDtos.EventCategory.ALL).total());
        assertEquals(request,jdbc.queryForObject(
                "select active_request_notification_id from task where id=?",Long.class,taskId));
        assertEquals("PENDING_REVIEW",jdbc.queryForObject(
                "select status from task where id=?",String.class,taskId));
    }

    @Test void restoredRightsReactivateDeliveriesWithoutBackfill() {
        var owner=identities.create(Role.EMPLOYEE);
        var reviewer=identities.create(Role.ADMIN);
        var admin=identities.create(Role.ADMIN);
        long taskId=task(owner.id());
        long request=requestNotification(taskId);
        long notificationCount=jdbc.queryForObject("select count(*) from notification",Long.class);

        users.disable(new UserFact(admin.id(),Role.ADMIN),reviewer.id());
        assertEquals(0,deliveryActive(request,reviewer.id()));

        // 权限恢复（在岗事实恢复）：修正编排按当前事实翻回有效。
        jdbc.update("update app_user set status='ENABLED' where user_id=?",reviewer.id());
        tx().executeWithoutResult(status -> relationLifecycle.reconcileUserViewRelations(reviewer.id()));

        assertEquals(1,deliveryActive(request,reviewer.id()),"重新满足候选∩权限后收件置回有效");
        assertEquals(1,relationRows(request,reviewer.id()),"翻回有效不补发新关系");
        assertEquals(notificationCount,jdbc.queryForObject("select count(*) from notification",Long.class),
                "刷新不产生新事件");
        assertEquals(1,notices.unread(reviewer.id()).unreadCount());
        assertTrue(notices.detail(reviewer.id(),request).canProcess());
        assertEquals(1,notices.page(reviewer.id(),0,20,
                com.pandora.server.requests.NotificationDtos.InboxFilter.PENDING,
                com.pandora.server.requests.NotificationDtos.EventCategory.ALL).total());
    }

    @Test void directCorrectionEntryIsIdempotent() {
        var owner=identities.create(Role.EMPLOYEE);
        var reviewer=identities.create(Role.ADMIN);
        var admin=identities.create(Role.ADMIN);
        long taskId=task(owner.id());
        long request=requestNotification(taskId);

        tx().executeWithoutResult(status -> corrections.refreshForUser(reviewer.id()));
        assertEquals(1,deliveryActive(request,reviewer.id()));
        tx().executeWithoutResult(status -> corrections.refreshForUser(reviewer.id()));
        assertEquals(1,deliveryActive(request,reviewer.id()),"重复刷新无写变化");

        users.disable(new UserFact(admin.id(),Role.ADMIN),reviewer.id());
        tx().executeWithoutResult(status -> corrections.refreshForUsers(List.of(reviewer.id(),0L,-1L)));
        assertEquals(0,deliveryActive(request,reviewer.id()),"不在职收件重判为无效");
    }
}
