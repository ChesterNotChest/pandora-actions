package com.pandora.server.tests.TaskTest;

import com.pandora.server.tests.*;

import com.pandora.server.schema.Role;
import com.pandora.server.schema.Task;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskReviewerResolver;
import org.junit.jupiter.api.Test;

import java.time.Instant;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 唯一审核人解析在组织树各锚点边界上的取值。
 *
 * <p>原按创建者/操作者 rank 的审核范围边界已退役；这里覆盖团队成员、部门直属
 * 成员、团队负责人、部门负责人、创始人、管理员与空组织事实的当前解析结果。
 */
public class TaskReviewPolicyLevelBoundaryTest {

    private static final long ADMIN = 1L;
    private static final long FOUNDER = 2L;
    private static final long HEAD = 3L;
    private static final long LEAD = 4L;
    private static final long EMPLOYEE = 5L;
    private static final long DIRECT = 6L;
    private static final Instant AT = Instant.parse("2026-10-01T00:00:00Z");

    private final FakeTaskOrganizationFacts facts = new FakeTaskOrganizationFacts()
            .person(ADMIN, Role.ADMIN, true, null, null)
            .person(FOUNDER, Role.FOUNDER, true, null, null)
            .person(HEAD, Role.DEPARTMENT_HEAD, true, 10, null)
            .person(LEAD, Role.TEAM_LEAD, true, 10, 20)
            .person(EMPLOYEE, Role.EMPLOYEE, true, 10, 20)
            .person(DIRECT, Role.EMPLOYEE, true, 10, null)
            .department(10, HEAD, true)
            .team(20, 10, LEAD, true);
    private final TaskReviewerResolver reviewers =
            new TaskReviewerResolver(facts, new OrganizationHierarchy(facts));

    @Test
    void reviewerAtEachAnchorBoundary() {
        assertEquals(LEAD, reviewer(EMPLOYEE, 10));
        assertEquals(HEAD, reviewer(DIRECT, 10));
        assertEquals(HEAD, reviewer(LEAD, 10));
        assertEquals(FOUNDER, reviewer(HEAD, 10));
        assertEquals(FOUNDER, reviewer(FOUNDER, 10));
        assertEquals(FOUNDER, reviewer(ADMIN, 10));
    }

    @Test
    void unknownOrMissingOrganizationBoundarySafelyDenied() {
        assertTrue(reviewers.resolve((Task) null).isEmpty());
        assertTrue(reviewers.resolve(null, EMPLOYEE).isEmpty());
        assertTrue(reviewers.resolve(10, null).isEmpty());
        assertTrue(reviewers.resolve(999, EMPLOYEE).isEmpty(), "任务部门不存在");

        facts.department(10, HEAD, false);
        assertTrue(reviewers.resolve(10, EMPLOYEE).isEmpty(),
                "停用部门不提供审核人路径");
        facts.department(10, HEAD, true);

        facts.team(20, 10, LEAD, false);
        assertTrue(reviewers.resolve(10, EMPLOYEE).isEmpty(),
                "停用团队使成员归属失效，不退回部门负责人");
        facts.team(20, 10, LEAD, true);

        facts.person(EMPLOYEE, Role.EMPLOYEE, false, 10, 20);
        assertTrue(reviewers.resolve(10, EMPLOYEE).isEmpty(),
                "离职负责人不得解析审核人");
    }

    private Long reviewer(long responsible, int departmentId) {
        return reviewers.resolve(departmentId, responsible).orElse(null);
    }
}
