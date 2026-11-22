package com.pandora.server.tests;

import com.pandora.server.requests.NotificationDtos.EventCategory;
import com.pandora.server.requests.NotificationDtos.InboxFilter;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.Role;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.NotificationDeliveryCorrectionService;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * Real MySQL 修正入口与派生读取集成回归：A/B 写事务内调用修正入口补齐缺失关系，
 * 失权由读取派生剔除（不脱敏放行），资格恢复重新计入且不复活个人删除、不改写读态。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
class NotificationDeliveryMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired NotificationDeliveryCorrectionService correction;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager txManager;
    @Autowired TaskUserService assignees;

    TransactionTemplate tx() {
        return new TransactionTemplate(txManager);
    }

    @Test
    void roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility() {
        var owner = users.create(Role.EMPLOYEE);
        var head = users.create(Role.TEAM_LEAD);
        long task = tasks.create(owner.id(), TaskFixture.createRequest("corr-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);

        // 任命前：无收件关系，知道 id 也不放行。
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(head.id(), request)).getCode());

        // 职位变化（任命）：A/B 在其写事务内调用修正编排入口补齐。
        users.manage(head, owner);
        tx().executeWithoutResult(status -> correction.refreshForUser(head.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, request, head.id()));

        var detail = notices.detail(head.id(), request);
        assertTrue(detail.canProcess());
        assertEquals(NotificationResolution.OPEN, detail.resolutionState());
        assertEquals(1, notices.unread(head.id()).unreadCount());
        assertTrue(notices.page(head.id(), 0, 20, InboxFilter.PENDING, EventCategory.REVIEW)
                .total() >= 1, "开放且当前可处理的请求进入待处理");

        // 幂等：重复刷新不产生新行、不改既有行。
        java.sql.Timestamp deliveredAt = jdbc.queryForObject(
                "select delivered_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, request, head.id());
        tx().executeWithoutResult(status -> correction.refreshForUser(head.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, request, head.id()));
        assertEquals(deliveredAt, jdbc.queryForObject(
                "select delivered_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, request, head.id()));

        // 标读后失权：详情与标读拒绝，列表、未读、待处理全部剔除；历史行与读态保留。
        notices.read(head.id(), request);
        assertEquals(0, notices.unread(head.id()).unreadCount());
        users.manage(head);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(head.id(), request)).getCode());
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.read(head.id(), request)).getCode());
        assertEquals(0, notices.page(head.id(), 0, 20).total(), "失权历史从全部列表剔除");
        assertEquals(0, notices.unread(head.id()).unreadCount(), "失权历史退出未读统计");
        assertEquals(0, notices.page(head.id(), 0, 20, InboxFilter.PENDING, EventCategory.REVIEW).total());
        java.sql.Timestamp readAt = jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, request, head.id());
        assertNotNull(readAt, "资格失效不重置既有读态");

        // 资格恢复：重新计入列表与详情，读态保持原值，刷新不产生新行。
        users.manage(head, owner);
        tx().executeWithoutResult(status -> correction.refreshForUser(head.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, request, head.id()));
        assertEquals(readAt.toInstant(), notices.detail(head.id(), request).readAt(), "恢复后读态不复活为未读");
        assertEquals(0, notices.unread(head.id()).unreadCount());
    }

    @Test
    void correctionBackfillsTaskHistoryForNewAssociateAndNeverRevivesDeletion() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.ADMIN);
        var member = users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc, member.id(),
                "corr-member-" + member.id(), "member", "员工");
        long task = tasks.create(owner.id(), TaskFixture.createRequest("corr-hist-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
        tasks.review(reviewer.id(), task, com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT, request);
        long approval = jdbc.queryForObject(
                "select id from notification where target_id=? and event_type='TASK_REVIEW_APPROVED' order by id desc limit 1",
                Long.class, task);

        // 新关联人在结果发布后加入：历史结果事件对其无收件关系。
        assertEquals(0, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, approval, member.id()));
        assignees.replaceAssignees(owner.id(), task, java.util.List.of(member.id()));
        tx().executeWithoutResult(status -> correction.refreshForUser(member.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, approval, member.id()), "修正入口为新合格者补齐任务历史事件");
        var resultDetail = notices.detail(member.id(), approval);
        assertFalse(resultDetail.canProcess());
        assertEquals(reviewer.id(), resultDetail.processedBy());

        // 个人删除后再次刷新：不复活、不重建、不恢复可见。
        notices.delete(member.id(), approval);
        tx().executeWithoutResult(status -> correction.refreshForUser(member.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, approval, member.id()), "不插入重复关系绕过个人删除");
        assertNotNull(jdbc.queryForObject(
                "select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, member.id()));
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(member.id(), approval)).getCode());
    }

    @Test
    void archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.ADMIN);
        long task = tasks.create(owner.id(), TaskFixture.createRequest("corr-arch-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
        tasks.review(reviewer.id(), task,
                com.pandora.server.requests.TaskReviewRequest.ReviewDecision.ACCEPT, request);
        long approval = jdbc.queryForObject(
                "select id from notification where target_id=? and event_type='TASK_REVIEW_APPROVED' order by id desc limit 1",
                Long.class, task);
        jdbc.update("update task set disabled=true where id=?", task);

        // 归档目标跳过刷新：修正入口不为其补齐或改写收件关系（发布时既有行原样保留）。
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, request, reviewer.id()), "发布时既有的请求关系行不受归档刷新改写");
        tx().executeWithoutResult(status -> correction.refreshForUser(owner.id()));
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, request, reviewer.id()), "归档任务的历史事件不补投、不新建关系");
        assertNull(jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, owner.id()), "归档不改写既有关系读态");
        // 读取走普通资源权限：归档任务资格不成立，详情拒绝且关系行保留。
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(owner.id(), approval)).getCode());
        assertEquals(1, jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Integer.class, approval, owner.id()));
    }
}
