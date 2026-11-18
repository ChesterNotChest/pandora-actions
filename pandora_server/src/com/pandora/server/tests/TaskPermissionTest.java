package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskPermission;
import com.pandora.server.services.TaskPermission.TaskViewScope;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 放行准则在任务这一种资源上的解释，以及审核资格的独立性。
 *
 * <p>矩阵取值来自 {@link FakePermissionCriteria#authoritativeMatrix()}（与
 * {@code role_permission} 种子同源）；职位事实来自 {@link FakeActorFacts}，
 * 关联事实来自 {@link FakeTaskUserRepository}。
 *
 * <p>本测试覆盖三条容易混淆的边界：关联人参与 {@code hie}/{@code slf}，但
 * {@code crt} 仍只认创建者；失效关系不参与判定；创建资格不读取请求体关联人。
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
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository taskUsers = new FakeTaskUserRepository(tasks);

    private TaskPermission permission() {
        return new TaskPermission(actors, criteria, taskUsers);
    }

    private TaskPermission permission(FakePermissionCriteria matrix) {
        return new TaskPermission(actors, matrix, taskUsers);
    }

    @Test
    @DisplayName("完全放行准则：对任何人的任务都放行")
    void mngAlwaysAllows() {
        TaskPermission permission = permission();

        assertTrue(permission.canView(管理员, 101, 员工));
        assertTrue(permission.canEdit(管理员, 101, 员工));
        assertTrue(permission.canEdit(管理员, 102, 创始人));
    }

    @Test
    @DisplayName("自己或下级准则：自己的与严格下级的任务放行，同级与他人的任务拒绝")
    void hieAllowsSelfAndSubordinatesOnly() {
        TaskPermission permission = permission();

        assertTrue(permission.canView(老总, 101, 老总), "自己");
        assertTrue(permission.canView(老总, 102, 队长), "严格下级");
        assertFalse(permission.canView(老总, 103, 创始人), "上级");
        assertFalse(permission.canView(员工, 104, 老总), "不是自己、也不比老总高");
        assertFalse(permission.canView(队长, 105, 老总), "团队长看不了老总");
    }

    @Test
    @DisplayName("hie 的关联人一侧：自己的关联与下级的关联放行，同级的关联不放行")
    void hieIncludesAssociatedSelfAndSubordinates() {
        TaskPermission permission = permission();
        taskUsers.seed(201, 老总, null);
        taskUsers.seed(202, 队长, null);
        taskUsers.seed(203, 创始人, null);

        assertTrue(permission.canView(老总, 201, 创始人), "任务关联给老总自己");
        assertTrue(permission.canView(老总, 202, 创始人), "任务关联给老总的下级");
        assertFalse(permission.canView(老总, 203, 创始人), "关联人是同级，不因关联放行");
        assertFalse(permission.canView(老总, 204, 创始人), "没有关联，创建者又高于自己");
    }

    @Test
    @DisplayName("hie 的增改也读取同一份关联事实：关联人可编辑自己相关的任务")
    void hieEditUsesTheSameAssociationFacts() {
        TaskPermission permission = permission();
        taskUsers.seed(211, 老总, null);

        assertTrue(permission.canEdit(老总, 211, 创始人),
                "部门老总的任务增改准则为 hie，关联事实与查看同源");
    }

    @Test
    @DisplayName("创建者准则：只认创建者，关联人不因 crt 放行")
    void crtAllowsCreatorOnly() {
        TaskPermission permission = permission();
        taskUsers.seed(301, 员工, null);

        assertTrue(permission.canEdit(员工, 302, 员工), "自己创建的");
        assertFalse(permission.canEdit(员工, 301, 队长), "员工改不了别人建的，即便自己被关联");
        assertFalse(permission.canEdit(队长, 303, 员工), "团队长用创建者准则，改不了下属建的");
    }

    @Test
    @DisplayName("slf 的关联人一侧只认自己，同级或他人的关联不放行")
    void slfIncludesAssociatedSelfOnly() {
        FakePermissionCriteria slf = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.slf);
        TaskPermission permission = permission(slf);
        taskUsers.seed(401, 员工, null);
        taskUsers.seed(402, 队长, null);

        assertTrue(permission.canView(员工, 401, 创始人), "任务关联给员工自己");
        assertFalse(permission.canView(员工, 402, 创始人), "关联给团队长不是员工自己");
        assertTrue(permission.canView(员工, 403, 员工), "创建者仍是资源本身关联人");
    }

    @Test
    @DisplayName("失效关联不参与任何放行：disabled 的关系等同不存在")
    void disabledAssociationDoesNotGrant() {
        TaskPermission permission = permission();
        taskUsers.seedDisabled(501, 员工);

        assertFalse(permission.canView(员工, 501, 创始人),
                "创建者高于员工，失效关联不能再让员工查看");
    }

    @Test
    @DisplayName("拦截准则：即便是自己的任务或已关联的任务也拒绝")
    void stpDeniesEvenOwn() {
        FakePermissionCriteria stp = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        TaskPermission permission = permission(stp);
        taskUsers.seed(601, 员工, null);

        assertFalse(permission.canView(员工, 601, 员工));
        assertFalse(permission.canEdit(员工, 601, 员工));
    }

    @Test
    @DisplayName("创建资格只比较本人创建者身份，不读取请求体关联人")
    void createQualificationIgnoresAssociations() {
        assertTrue(permission().canCreate(员工), "员工可以创建自己的任务");

        FakePermissionCriteria intercepted = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        TaskPermission blocked = permission(intercepted);
        taskUsers.seed(701, 员工, null);

        assertFalse(blocked.canCreate(员工),
                "创建资格被拦截时，预先存在的关联事实也不能把它提升回来");
    }

    @Test
    @DisplayName("审核资格独立于增改：团队长改不了下属的任务，却能审核它")
    void reviewIsIndependentOfEdit() {
        TaskPermission permission = permission();

        assertFalse(permission.canEdit(队长, 101, 员工), "增改按创建者准则被拦");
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
    @DisplayName("关联人不因关联获得审核资格")
    void associationDoesNotGrantReview() {
        TaskPermission permission = permission();
        taskUsers.seed(801, 队长, null);

        assertFalse(permission.canReview(队长, 老总),
                "即便任务关联给团队长，审核仍只比较职位且需严格高于创建者");
    }

    @Test
    @DisplayName("管理员与创始人同级：管理员审不了创始人创建的任务，即便其增改是完全放行")
    void adminCannotReviewFounder() {
        TaskPermission permission = permission();

        assertTrue(permission.canEdit(管理员, 101, 创始人), "增改完全放行");
        assertFalse(permission.canReview(管理员, 创始人),
                "同级不是上级，完全放行不由审核资格绕过");
    }

    @Test
    @DisplayName("集合读取的范围与查看准则同源：创建者与关联人两侧都进入范围")
    void viewScopeFollowsCriterion() {
        TaskPermission permission = permission();

        TaskViewScope all = permission.viewScope(管理员);
        assertTrue(all.unrestricted(), "完全放行不受创建者或关联人限制");
        assertTrue(all.allowed());

        TaskViewScope hie = permission.viewScope(老总);
        assertTrue(hie.allowed());
        assertFalse(hie.unrestricted());
        assertEquals(List.of(老总, 队长, 员工), hie.creatorIds());
        assertEquals(List.of(老总, 队长, 员工), hie.associatedUserIds(),
                "hie 的关联人一侧含自己或下级");

        TaskViewScope employee = permission.viewScope(员工);
        assertEquals(List.of(员工), employee.creatorIds());
        assertEquals(List.of(员工), employee.associatedUserIds());
        assertTrue(employee.associationOf(员工));
    }

    @Test
    @DisplayName("crt 的集合范围不含关联人，stp 一条也看不到")
    void crtAndStpScopesDoNotIncludeAssociations() {
        FakePermissionCriteria crt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskViewScope crtScope = permission(crt).viewScope(员工);
        assertEquals(List.of(员工), crtScope.creatorIds());
        assertTrue(crtScope.associatedUserIds().isEmpty(), "crt 不因关联放行");
        assertFalse(crtScope.associationOf(员工));

        FakePermissionCriteria stp = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.stp);
        TaskViewScope none = permission(stp).viewScope(员工);
        assertFalse(none.allowed());
        assertFalse(none.unrestricted());
    }

    @Test
    @DisplayName("创建资格按本人编辑准则分区：crt 的本人分区可建，仅 stp 拦截")
    void createQualificationFollowsOwnEditCriterion() {
        FakePermissionCriteria crt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.crt);
        assertTrue(permission(crt).canCreate(员工), "创建者是自己，crt 的本人分区放行");

        FakePermissionCriteria stp = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.stp);
        assertFalse(permission(stp).canCreate(员工), "stp 的空分区不放行创建");
    }
}
