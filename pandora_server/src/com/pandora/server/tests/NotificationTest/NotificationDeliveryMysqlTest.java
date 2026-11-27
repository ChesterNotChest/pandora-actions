package com.pandora.server.tests.NotificationTest;

import com.pandora.server.tests.shared.ModuleTestConfiguration;
import com.pandora.server.tests.TaskTest.TaskFixture;
import com.pandora.server.tests.shared.TestDatabaseFixtures;

import com.pandora.server.services.NotificationModule.OrganizationFactCorrection;
import com.pandora.server.requests.CommentWrite;
import com.pandora.server.requests.NotificationDtos.EventCategory;
import com.pandora.server.requests.NotificationDtos.InboxFilter;
import com.pandora.server.requests.TaskReviewRequest.ReviewDecision;
import com.pandora.server.schema.NotificationResolution;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.shared.ApiException;
import com.pandora.server.services.CommentService;
import com.pandora.server.services.shared.ErrorCode;
import com.pandora.server.services.TaskNotificationService;
import com.pandora.server.services.TaskService;
import com.pandora.server.services.TaskUserService;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfEnvironmentVariable;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import com.pandora.server.requests.NotificationDtos;
import com.pandora.server.requests.TaskReviewRequest;

/**
 * Real MySQL 修正编排与派生读取集成回归（C SPEC 收窄版）：写命令经统一修正端口
 * {@link OrganizationFactCorrection}（D8）只为开放审核/验收请求补建当前合格审核人关系，
 * 结果、评论与历史关联事件不因后续变化重建；普通读取门不产生任何通知写入；
 * 失权由读取派生剔除（不脱敏放行），资格恢复重新计入且不复活个人删除、不改写读态；
 * 个人删除幂等（关系存在写入 deletedAt、关系不存在成功无操作）。
 */
@SpringBootTest
@ActiveProfiles("test")
@Import(ModuleTestConfiguration.class)
@EnabledIfEnvironmentVariable(named = "PANDORA_MYSQL_TEST", matches = "true")
public class NotificationDeliveryMysqlTest {
    @Autowired TaskService tasks;
    @Autowired TaskNotificationService notices;
    @Autowired OrganizationFactCorrection factCorrection;
    @Autowired CommentService comments;
    @Autowired ModuleTestConfiguration.TestUsers users;
    @Autowired JdbcTemplate jdbc;
    @Autowired PlatformTransactionManager txManager;
    @Autowired TaskUserService assignees;
    @BeforeEach void enableDatabaseIdentities() { users.enableDatabaseIdentities(jdbc); }
    @AfterEach void cleanupDatabaseIdentities() { users.cleanupDatabase(); }

    TransactionTemplate tx() {
        return new TransactionTemplate(txManager);
    }

    private long count(long notificationId, long userId) {
        return jdbc.queryForObject(
                "select count(*) from notification_user where notification_id=? and user_id=?",
                Long.class, notificationId, userId);
    }

    private long latestEvent(long taskId, String eventType) {
        return jdbc.queryForObject(
                "select id from notification where target_id=? and event_type=? order by id desc limit 1",
                Long.class, taskId, eventType);
    }

    @Test
    void roleChangeBackfillsOpenRequestAndDerivedReadingFollowsEligibility() {
        var owner = users.create(Role.EMPLOYEE);
        var head = users.create(Role.TEAM_LEAD);
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);

        // 任命前：无收件关系，知道 id 也不放行。
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(head.id(), request)).getCode());

        // 职位变化（任命）：A/B 写命令在同一写事务末位经统一修正端口接入。
        users.manage(head, owner);
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(head.id(), head.id()));
        assertEquals(1, count(request, head.id()));

        var detail = notices.detail(head.id(), request);
        assertTrue(detail.canProcess());
        assertEquals(NotificationResolution.OPEN, detail.resolutionState());
        assertEquals(1, notices.unread(head.id()).unreadCount());
        assertTrue(notices.page(head.id(), 0, 20, InboxFilter.PENDING, EventCategory.REVIEW)
                .total() >= 1, "开放且当前可处理的请求进入待处理");

        // 幂等：重复经端口刷新不产生新行、不改既有行。
        java.sql.Timestamp deliveredAt = jdbc.queryForObject(
                "select delivered_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, request, head.id());
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(head.id(), head.id()));
        assertEquals(1, count(request, head.id()));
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

        // 资格恢复：重新计入列表与详情，读态保持原值，端口刷新不产生新行。
        users.manage(head, owner);
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(head.id(), head.id()));
        assertEquals(1, count(request, head.id()));
        assertEquals(readAt.toInstant(), notices.detail(head.id(), request).readAt(), "恢复后读态不复活为未读");
        assertEquals(0, notices.unread(head.id()).unreadCount());
    }

    @Test
    void ordinaryReadNeverWritesNotificationRelations() {
        var owner = users.create(Role.EMPLOYEE);
        var head = users.create(Role.TEAM_LEAD);
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-read-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);

        // 事实变化后、修正端口触发前：新合格者尚无关系。
        users.manage(head, owner);
        assertEquals(0, count(request, head.id()));

        // 请求式读取不补建收件关系、不更新资格、不创建事件。
        notices.page(head.id(), 0, 20);
        notices.unread(head.id());
        assertEquals(0, count(request, head.id()), "普通读取不产生通知关系写入");

        // 只有业务写命令经统一修正端口才补齐。
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(head.id(), head.id()));
        assertEquals(1, count(request, head.id()), "写命令经修正端口补齐缺失关系");
    }

    @Test
    void taskWritesRouteThroughCorrectionPortWithoutRebuildingResultRelations() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        var other = users.create(Role.EMPLOYEE);
        var member = users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc, other.id(),
                "corr-other-" + other.id(), "other", "员工");
        TestDatabaseFixtures.upsertUser(jdbc, member.id(),
                "corr-member-" + member.id(), "member", "员工");
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-hist-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);

        // 第一轮关联 other：ASSIGNED 事件只投本次新增的关联人（时点合同）。
        assignees.replaceAssignees(owner.id(), task, List.of(other.id()));
        long assignedFirst = latestEvent(task, "TASK_ASSIGNED");
        assertEquals(1, count(assignedFirst, other.id()));
        assertEquals(0, count(assignedFirst, member.id()));

        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT, request);
        long approval = latestEvent(task, "TASK_REVIEW_APPROVED");

        // 第二轮新增 member：任务写命令经统一端口只刷新开放请求；
        // 历史结果事件与第一轮 ASSIGNED 均不向后来者重建关系（发布时刻候选合同）。
        java.sql.Timestamp ownerDelivered = jdbc.queryForObject(
                "select delivered_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, owner.id());
        assignees.replaceAssignees(owner.id(), task, List.of(other.id(), member.id()));
        long assignedSecond = latestEvent(task, "TASK_ASSIGNED");
        assertEquals(0, count(approval, member.id()), "后来取得关联权者不收到历史结果通知");
        assertEquals(0, count(assignedFirst, member.id()), "TASK_ASSIGNED 不向后来者回补");
        assertEquals(1, count(assignedSecond, member.id()), "本次新增关联人按发布合同收到 ASSIGNED");
        assertEquals(1, count(approval, owner.id()), "既有结果关系保留");
        assertEquals(ownerDelivered, jdbc.queryForObject(
                "select delivered_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, owner.id()), "既有关系不改写投递时间");
    }

    @Test
    void refreshKeepsAuthorExclusionAndResultCandidatesExcludeCommentOnlyUsers() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        // 仅评论者须能查看目标才能评论：用当前创始人（非创建者、非关联人），确保其不在结果候选集。
        var commenter = reviewer;
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-author-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT, request);
        long approval = latestEvent(task, "TASK_REVIEW_APPROVED");

        // 仅评论者（非创建者、非关联人）对任务评论：作者被发布合同排除。
        var comment = comments.create(commenter,
                new CommentWrite(TargetType.TASK, task, "corr comment"));
        long commentEvent = jdbc.queryForObject(
                "select id from notification where target_id=? and event_type='TASK_COMMENT_CREATED' and comment_id=?",
                Long.class, task, comment.commentId());
        assertEquals(0, count(commentEvent, commenter.id()));
        assertEquals(0, count(approval, commenter.id()));

        // 刷新同样保留作者排除与结果候选拆分：评论作者不被补回自己的评论通知，
        // 仅评论者也不是结果候选；结果候选只有创建者 ∪ 有效关联人。
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(commenter.id(), commenter.id()));
        assertEquals(0, count(commentEvent, commenter.id()), "评论作者不因刷新被补回自己的评论通知");
        assertEquals(0, count(approval, commenter.id()), "仅评论者不是结果候选，刷新不补投");
        assertEquals(1, count(commentEvent, owner.id()), "创建者仍是评论候选");
        assertEquals(1, count(approval, owner.id()), "创建者是结果候选");
    }

    @Test
    void archivedTaskIsSkippedByCorrectionAndPlainViewRightApplies() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-arch-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT, request);
        long approval = latestEvent(task, "TASK_REVIEW_APPROVED");
        jdbc.update("update department set status='DISABLED' "
                + "where dept_id=(select department_id from task where id=?)", task);

        try {
            // 归档目标跳过刷新：修正入口不为其补齐或改写收件关系（发布时既有行原样保留）。
            assertEquals(1, count(request, reviewer.id()), "发布时既有的请求关系行不受归档刷新改写");
            tx().executeWithoutResult(status -> factCorrection.userFactChanged(owner.id(), owner.id()));
            assertEquals(1, count(request, reviewer.id()), "归档任务的历史事件不补投、不新建关系");
            assertNull(jdbc.queryForObject(
                    "select read_at from notification_user where notification_id=? and user_id=?",
                    java.sql.Timestamp.class, approval, owner.id()), "归档不改写既有关系读态");
            // 读取走普通资源权限：归档任务资格不成立，详情拒绝且关系行保留。
            assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                    () -> notices.detail(owner.id(), approval)).getCode());
            assertEquals(1, count(approval, owner.id()));
        } finally {
            jdbc.update("update department set status='ENABLED' "
                    + "where dept_id=(select department_id from task where id=?)", task);
        }
    }

    @Test
    void refreshPreservesDeletionProcessingMetadataAndNonReviewerRead() {
        var owner = users.create(Role.EMPLOYEE);
        var reviewer = users.create(Role.FOUNDER);
        var member = users.create(Role.EMPLOYEE);
        TestDatabaseFixtures.upsertUser(jdbc, member.id(),
                "corr-del-" + member.id(), "member", "员工");
        long task = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-del-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long request = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, task);
        assignees.replaceAssignees(owner.id(), task, List.of(member.id()));
        tasks.review(reviewer.id(), task, ReviewDecision.ACCEPT, request);
        long approval = latestEvent(task, "TASK_REVIEW_APPROVED");
        assertEquals(1, count(approval, member.id()));

        // 非审核人（有效关联人）可读结果但无处理入口；审核人侧共享处理元数据为真实快照。
        var memberDetail = notices.detail(member.id(), approval);
        assertFalse(memberDetail.canProcess(), "无审核资格者不出现处理入口");
        assertEquals(reviewer.id(), memberDetail.processedBy(), "有效结果收件人共享真实处理快照");
        var ownerDetail = notices.detail(owner.id(), approval);
        assertEquals(reviewer.id(), ownerDetail.processedBy(), "处理人取共享请求记录真实快照");
        assertNotNull(ownerDetail.processedAt());

        // 个人删除后再次经统一端口刷新：不复活删除、不产生新行、不改写他人读态。
        notices.delete(member.id(), approval);
        assertEquals(ErrorCode.FORBIDDEN, assertThrows(ApiException.class,
                () -> notices.detail(member.id(), approval)).getCode(), "个人删除后读取拒绝");
        tx().executeWithoutResult(status -> factCorrection.userFactChanged(member.id(), member.id()));
        assertEquals(1, count(approval, member.id()), "个人删除行保留，不产生重复关系");
        assertNotNull(jdbc.queryForObject(
                "select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, member.id()), "个人删除不复活");
        assertEquals(reviewer.id(), notices.detail(owner.id(), approval).processedBy(),
                "刷新不改写共享处理元数据");
        assertNull(jdbc.queryForObject(
                "select read_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, owner.id()), "刷新不改写他人读态");

        // 个人删除幂等（Q4）：关系不存在时成功无操作——不报错、不建关系；
        // 重复删除同样成功且删除时间不回写为空。
        long otherTask = tasks.create(owner.id(), users.inDepartment(owner.id(), TaskFixture.createRequest("corr-absent-" + UUID.randomUUID(),
                TaskFixture.at(1), TaskFixture.at(5)))).task().id();
        long otherRequest = jdbc.queryForObject(
                "select active_request_notification_id from task where id=?", Long.class, otherTask);
        assertEquals(0, count(otherRequest, member.id()));
        var absent = notices.delete(member.id(), otherRequest);
        assertEquals(0, count(otherRequest, member.id()), "关系不存在时删除不建关系");
        assertTrue(absent.unreadCount() >= 0);
        java.sql.Timestamp firstDeletedAt = jdbc.queryForObject(
                "select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, member.id());
        notices.delete(member.id(), approval);
        notices.delete(member.id(), approval);
        assertEquals(firstDeletedAt, jdbc.queryForObject(
                "select deleted_at from notification_user where notification_id=? and user_id=?",
                java.sql.Timestamp.class, approval, member.id()), "重复删除幂等，不改写删除时间");
        assertEquals(1, count(approval, owner.id()), "删除不影响其他收件人关系");
    }
}
