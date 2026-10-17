package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskPermission;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 放行准则在任务这一种资源上的解释，以及审核资格的独立性。
 *
 * <p>矩阵取值来自 {@link FakePermissionCriteria#authoritativeMatrix()}（与
 * {@code role_permission} 种子同源）；职位事实来自 {@link FakeActorFacts}。
 * 本测试只验「拿到 {@code crt}/{@code hie}/{@code stp} 该放行谁」这一层，
 * 矩阵本身由权限模块的测试守卫。
 */
class TaskPermissionTest {

    private static final long 管理员 = 1L;
    private static final long 创始人 = 2L;
    private static final long 老总 = 3L;
    private static final long 队长 = 4L;
    private static final long 员工 = 5L;

    private final FakeActorFacts actors = new FakeActorFacts()
            .admin(管理员)
            .founder(创始人)
            .departmentHead(老总)
            .teamLead(队长)
            .employee(员工);
    private final FakePermissionCriteria criteria = FakePermissionCriteria.authoritativeMatrix();

    private TaskPermission permission() {
        return new TaskPermission(actors, criteria);
    }

    @Test
    @DisplayName("完全放行准则：对任何人的任务都放行")
    void mngAlwaysAllows() {
        TaskPermission permission = permission();

        assertTrue(permission.canView(管理员, 员工));
        assertTrue(permission.canEdit(管理员, 员工));
        assertTrue(permission.canEdit(管理员, 创始人));
    }

    @Test
    @DisplayName("自己或下级准则：自己的与严格下级的任务放行，同级与他人的任务拒绝")
    void hieAllowsSelfAndSubordinatesOnly() {
        TaskPermission permission = permission();

        assertTrue(permission.canView(老总, 老总), "自己");
        assertTrue(permission.canView(老总, 队长), "严格下级");
        assertFalse(permission.canView(老总, 创始人), "上级");
        assertFalse(permission.canView(员工, 老总), "不是自己、也不比老总高");
        assertFalse(permission.canView(队长, 老总), "团队长看不了老总");
    }

    @Test
    @DisplayName("创建者准则：只认创建者，连下级也不放行")
    void crtAllowsCreatorOnly() {
        TaskPermission permission = permission();

        assertTrue(permission.canEdit(员工, 员工), "自己创建的");
        assertFalse(permission.canEdit(员工, 队长), "员工改不了别人建的");
        assertFalse(permission.canEdit(队长, 员工), "团队长用创建者准则，改不了下属建的");
    }

    @Test
    @DisplayName("拦截准则：即便是自己的任务也拒绝")
    void stpDeniesEvenOwn() {
        FakePermissionCriteria stp = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        TaskPermission permission = new TaskPermission(actors, stp);

        assertFalse(permission.canView(员工, 员工));
        assertFalse(permission.canEdit(员工, 员工));
    }

    @Test
    @DisplayName("审核资格独立于增改：团队长改不了下属的任务，却能审核它")
    void reviewIsIndependentOfEdit() {
        TaskPermission permission = permission();

        assertFalse(permission.canEdit(队长, 员工), "增改按创建者准则被拦");
        assertTrue(permission.canReview(队长, 员工), "审核按严格更高职位放行");
    }

    @Test
    @DisplayName("审核资格要求严格更高：本人与同级一律不合格")
    void reviewRequiresStrictlyHigher() {
        TaskPermission permission = permission();

        assertFalse(permission.canReview(员工, 员工), "本人不能审自己的");
        assertFalse(permission.canReview(队长, 队长), "本人不能审自己的");
        assertTrue(permission.canReview(队长, 员工), "严格更高可以审");
    }

    @Test
    @DisplayName("管理员与创始人同级：管理员审不了创始人创建的任务，即便其增改是完全放行")
    void adminCannotReviewFounder() {
        TaskPermission permission = permission();

        assertTrue(permission.canEdit(管理员, 创始人), "增改完全放行");
        assertFalse(permission.canReview(管理员, 创始人),
                "同级不是上级，完全放行不由审核资格绕过");
    }

    @Test
    @DisplayName("没有可用上级：只在确有更高职位账号时才有审核人")
    void reviewerAvailabilityFollowsAccounts() {
        FakeActorFacts lonely = new FakeActorFacts().employee(员工);
        assertFalse(new TaskPermission(lonely, criteria).hasAvailableReviewer(员工));

        FakeActorFacts withLead = new FakeActorFacts().employee(员工).teamLead(队长);
        assertTrue(new TaskPermission(withLead, criteria).hasAvailableReviewer(员工));

        FakeActorFacts topOnly = new FakeActorFacts().admin(管理员);
        assertFalse(new TaskPermission(topOnly, criteria).hasAvailableReviewer(管理员),
                "最高层之上没有人");
    }

    @Test
    @DisplayName("集合读取的创建者范围与查看准则同源")
    void visibleCreatorScopeFollowsCriterion() {
        TaskPermission permission = permission();

        assertNull(permission.visibleCreatorIds(管理员), "完全放行不受创建者限制");
        assertEquals(List.of(老总, 队长, 员工), permission.visibleCreatorIds(老总));
        assertEquals(List.of(员工), permission.visibleCreatorIds(员工));
    }
}
