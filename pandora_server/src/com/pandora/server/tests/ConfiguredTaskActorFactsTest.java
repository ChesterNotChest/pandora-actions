package com.pandora.server.tests;

import com.pandora.server.services.ConfiguredTaskActorFacts;
import com.pandora.server.services.TaskActorFacts.Grant;
import com.pandora.server.services.TaskActorFacts.Operation;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 临时接缝所内置的矩阵抄写是否正确，以及职位层级的比较。
 *
 * <p>这些断言逐格对照 {@code backend--role-permission} 的权威矩阵「任务」两列。
 * 矩阵改动时，此处必须同步 —— 这正是该实现被要求尽早替换的原因：
 * 规格是权威来源，抄在代码里的表不是。
 */
class ConfiguredTaskActorFactsTest {

    private static final long 管理员 = 1L;
    private static final long 创始人 = 2L;
    private static final long 老总 = 3L;
    private static final long 队长 = 4L;
    private static final long 员工 = 5L;

    private static ConfiguredTaskActorFacts 默认人员() {
        ConfiguredTaskActorFacts facts = new ConfiguredTaskActorFacts();
        facts.setActors(Map.of(
                管理员, "ADMIN",
                创始人, "FOUNDER",
                老总, "DEPARTMENT_HEAD",
                队长, "TEAM_LEAD",
                员工, "EMPLOYEE"));
        return facts;
    }

    @Test
    @DisplayName("矩阵「任务 看」一列：管理完全放行，其余自己或下级")
    void viewColumnMatchesMatrix() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertEquals(Grant.MNG, facts.grantFor(管理员, Operation.VIEW));
        assertEquals(Grant.HIE, facts.grantFor(创始人, Operation.VIEW));
        assertEquals(Grant.HIE, facts.grantFor(老总, Operation.VIEW));
        assertEquals(Grant.HIE, facts.grantFor(队长, Operation.VIEW));
        assertEquals(Grant.HIE, facts.grantFor(员工, Operation.VIEW));
    }

    @Test
    @DisplayName("矩阵「任务 增改」一列：管理/创始完全放行、老总自己或下级、队长与员工用创建者")
    void editColumnMatchesMatrix() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertEquals(Grant.MNG, facts.grantFor(管理员, Operation.EDIT));
        assertEquals(Grant.MNG, facts.grantFor(创始人, Operation.EDIT));
        assertEquals(Grant.HIE, facts.grantFor(老总, Operation.EDIT));
        assertEquals(Grant.CRT, facts.grantFor(队长, Operation.EDIT));
        assertEquals(Grant.CRT, facts.grantFor(员工, Operation.EDIT));
    }

    @Test
    @DisplayName("管理员与创始人同级：互不为下级")
    void adminAndFounderArePeers() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertFalse(facts.isStrictlyHigher(管理员, 创始人));
        assertFalse(facts.isStrictlyHigher(创始人, 管理员));
    }

    @Test
    @DisplayName("层级依次为管理员=创始人 > 部门老总 > 团队长 > 员工")
    void hierarchyIsOrdered() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertTrue(facts.isStrictlyHigher(老总, 队长));
        assertTrue(facts.isStrictlyHigher(队长, 员工));
        assertTrue(facts.isStrictlyHigher(创始人, 老总));
        assertFalse(facts.isStrictlyHigher(员工, 队长));
        assertFalse(facts.isStrictlyHigher(队长, 队长), "同级不算下级");
    }

    @Test
    @DisplayName("未登记的用户按员工处理：认不出来的人不该比员工更宽")
    void unknownUserFallsBackToEmployee() {
        ConfiguredTaskActorFacts facts = 默认人员();

        long 陌生人 = 999L;
        assertEquals(Grant.HIE, facts.grantFor(陌生人, Operation.VIEW));
        assertEquals(Grant.CRT, facts.grantFor(陌生人, Operation.EDIT));
        assertFalse(facts.isStrictlyHigher(陌生人, 员工), "不入表的人在最低层");
        assertTrue(facts.isStrictlyHigher(队长, 陌生人));
    }

    @Test
    @DisplayName("可用审核人看账号而非职位：只有员工一人时无人可审")
    void reviewerAvailabilityCountsAccounts() {
        ConfiguredTaskActorFacts 只有员工 = new ConfiguredTaskActorFacts();
        只有员工.setActors(Map.of(员工, "EMPLOYEE"));

        assertFalse(只有员工.existsAccountStrictlyHigherThan(员工));

        ConfiguredTaskActorFacts 有人 = 默认人员();
        assertTrue(有人.existsAccountStrictlyHigherThan(员工));
        assertFalse(有人.existsAccountStrictlyHigherThan(管理员), "管理员与创始人之上没有人");
    }
}
