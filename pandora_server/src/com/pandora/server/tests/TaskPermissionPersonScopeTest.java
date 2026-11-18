package com.pandora.server.tests;

import com.pandora.server.schema.PermissionCriterion;
import com.pandora.server.schema.PermissionOperation;
import com.pandora.server.schema.PermissionResource;
import com.pandora.server.schema.Role;
import com.pandora.server.services.TaskPermission;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

/** 任务权限中人员级授权与审核范围集合的边界输入。 */
class TaskPermissionPersonScopeTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long HEAD = 3L;
    private static final long LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long SECOND_EMPLOYEE = 6L;

    private final FakeActorFacts actors = new FakeActorFacts()
            .admin(ADMIN).founder(FOUNDER).departmentHead(HEAD)
            .teamLead(LEAD).employee(EMPLOYEE).employee(SECOND_EMPLOYEE);
    private final FakeTaskRepository tasks = new FakeTaskRepository();
    private final FakeTaskUserRepository taskUsers = new FakeTaskUserRepository(tasks);
    private final TaskPermission permission = new TaskPermission(actors,
            FakePermissionCriteria.authoritativeMatrix(), taskUsers);

    @Test void canViewPersonCalendarAllowsSelfAndManagerScope() {
        assertTrue(permission.canViewPersonCalendar(EMPLOYEE, EMPLOYEE),
                "本人目标始终允许");
        assertTrue(permission.canViewPersonCalendar(ADMIN, EMPLOYEE),
                "mng 准则允许他人目标");
        assertTrue(permission.canViewPersonCalendar(HEAD, LEAD),
                "hie 准则允许严格下级目标");
        assertFalse(permission.canViewPersonCalendar(HEAD, FOUNDER),
                "hie 不允许同级或更高职位目标");
        assertTrue(permission.canViewPersonCalendar(LEAD, LEAD),
                "本人目标始终允许，不因 hie 与自身同级而误拒");
    }

    @Test void canViewPersonCalendarRejectsMissingTargetAndInterceptedCriterion() {
        FakeActorFacts missing = new FakeActorFacts().unknownUsersAreMissing();
        TaskPermission isolated = new TaskPermission(missing,
                FakePermissionCriteria.authoritativeMatrix(), taskUsers);
        assertFalse(isolated.canViewPersonCalendar(ADMIN, 999L),
                "目标不存在时不得放行");
        assertFalse(isolated.canViewPersonCalendar(999L, 999L),
                "本人目标也必须存在");

        FakePermissionCriteria crt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskPermission createdOnly = new TaskPermission(actors, crt, taskUsers);
        assertFalse(createdOnly.canViewPersonCalendar(EMPLOYEE, SECOND_EMPLOYEE),
                "crt 不因人员目录可见而放行他人目标");
    }

    @Test void canReviewMissingCreatorIsFalse() {
        FakeActorFacts missing = new FakeActorFacts().unknownUsersAreMissing();
        TaskPermission isolated = new TaskPermission(missing,
                FakePermissionCriteria.authoritativeMatrix(), taskUsers);
        assertFalse(isolated.canReview(ADMIN, 999L));
    }

    @Test void reviewableCreatorIdsFiltersDeniedAndPeerAccounts() {
        actors.denySuperior(LEAD, SECOND_EMPLOYEE);
        assertEquals(List.of(EMPLOYEE), permission.reviewableCreatorIds(LEAD),
                "只保留当前组织范围内严格下级，且与 canReview 同源");

        assertEquals(List.of(), permission.reviewableCreatorIds(EMPLOYEE),
                "员工没有严格下级");
        assertEquals(List.of(HEAD, LEAD, EMPLOYEE, SECOND_EMPLOYEE),
                permission.reviewableCreatorIds(ADMIN),
                "管理员范围包含全体下级，按标识去重排序");
    }

    @Test void canViewAndEditRemainIndependentForCreatedOnlyCriterion() {
        FakePermissionCriteria crt = FakePermissionCriteria.authoritativeMatrix()
                .put(Role.EMPLOYEE, PermissionOperation.view, PermissionResource.task,
                        PermissionCriterion.crt)
                .put(Role.EMPLOYEE, PermissionOperation.edit, PermissionResource.task,
                        PermissionCriterion.crt);
        TaskPermission createdOnly = new TaskPermission(actors, crt, taskUsers);
        taskUsers.seed(11L, EMPLOYEE, null);

        assertTrue(createdOnly.canView(EMPLOYEE, 11L, EMPLOYEE));
        assertFalse(createdOnly.canView(EMPLOYEE, 12L, LEAD),
                "crt 只看创建者，关联他人不授予查看");
        assertTrue(createdOnly.canEdit(EMPLOYEE, 11L, EMPLOYEE));
        assertFalse(createdOnly.canEdit(EMPLOYEE, 12L, LEAD));
    }
}
