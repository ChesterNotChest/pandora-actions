package com.pandora.server.tests;

import com.pandora.server.schema.Role;
import com.pandora.server.services.ConfiguredTaskActorFacts;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 临时职位接缝：配置解析、层级比较与「可用审核人」计数。
 *
 * <p>权限矩阵不在这里校验 —— 它已迁到 {@code role_permission} 表，由
 * {@link TaskPermissionTest} 用权威取值验证解释层，由权限模块的
 * {@code PermissionEvaluatorTest} 与 MySQL 契约测试验证矩阵本身。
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
    @DisplayName("配置的职位名解析为职位枚举，未知值与未知用户按员工处理")
    void roleResolutionFallsBackToEmployee() {
        ConfiguredTaskActorFacts facts = 默认人员();
        facts.setActors(Map.of(管理员, "ADMIN", 员工, "NOT_A_ROLE"));

        assertEquals(Role.ADMIN, facts.roleOf(管理员));
        assertEquals(Role.EMPLOYEE, facts.roleOf(员工), "拼错的职位名不比员工更宽");
        assertEquals(Role.EMPLOYEE, facts.roleOf(999L), "未登记的用户按员工处理");
    }

    @Test
    @DisplayName("层级依次为管理员=创始人 > 部门老总 > 团队长 > 员工")
    void hierarchyIsOrdered() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertEquals(ConfiguredTaskActorFacts.LEVEL_ADMIN, facts.levelOf(管理员));
        assertEquals(ConfiguredTaskActorFacts.LEVEL_ADMIN, facts.levelOf(创始人));
        assertEquals(ConfiguredTaskActorFacts.LEVEL_DEPARTMENT_HEAD, facts.levelOf(老总));
        assertEquals(ConfiguredTaskActorFacts.LEVEL_TEAM_LEAD, facts.levelOf(队长));
        assertEquals(ConfiguredTaskActorFacts.LEVEL_EMPLOYEE, facts.levelOf(员工));
    }

    @Test
    @DisplayName("管理员与创始人同级：互不为下级")
    void adminAndFounderArePeers() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertFalse(facts.isStrictlyHigher(管理员, 创始人));
        assertFalse(facts.isStrictlyHigher(创始人, 管理员));
        assertFalse(facts.isStrictlyHigher(队长, 队长), "同级不算下级");
    }

    @Test
    @DisplayName("严格高于关系覆盖全部层级")
    void strictlyHigherFollowsHierarchy() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertTrue(facts.isStrictlyHigher(老总, 队长));
        assertTrue(facts.isStrictlyHigher(队长, 员工));
        assertTrue(facts.isStrictlyHigher(创始人, 老总));
        assertFalse(facts.isStrictlyHigher(员工, 队长));
    }

    @Test
    @DisplayName("未登记的用户在最低层：不算任何人的下级，也不会比员工更宽")
    void unknownUserFallsBackToEmployee() {
        ConfiguredTaskActorFacts facts = 默认人员();
        long 陌生人 = 999L;

        assertFalse(facts.isStrictlyHigher(陌生人, 员工));
        assertTrue(facts.isStrictlyHigher(队长, 陌生人));
        assertEquals(Role.EMPLOYEE, facts.roleOf(陌生人));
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

    @Test
    @DisplayName("严格下级的集合与管理员的空集合一致")
    void strictlyBelowListsLowerRanks() {
        ConfiguredTaskActorFacts facts = 默认人员();

        assertEquals(java.util.List.of(队长, 员工), facts.userIdsStrictlyBelow(老总));
        assertEquals(java.util.List.of(老总, 队长, 员工), facts.userIdsStrictlyBelow(管理员),
                "创始人同级，不在管理员的下级集合里");
    }
}
