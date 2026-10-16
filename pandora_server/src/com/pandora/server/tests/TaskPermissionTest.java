package com.pandora.server.tests;

import com.pandora.server.services.TaskActorFacts;
import com.pandora.server.services.TaskActorFacts.Grant;
import com.pandora.server.services.TaskActorFacts.Operation;
import com.pandora.server.services.TaskPermission;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 放行准则在任务这一种资源上的解释，以及审核资格的独立性。
 *
 * <p>本测试<b>不</b>校验矩阵本身（哪一职位对应哪一准则），那是
 * {@link ConfiguredTaskActorFactsTest} 的事。这里用桩把准则直接喂进来，
 * 只验「拿到 `crt` 该放行谁、拿到 `hie` 该放行谁」这一层。
 * 两者分开，矩阵抄错与解释写错才不会被同一个测试同时放过。
 */
class TaskPermissionTest {

    private static final int EMPLOYEE = 0;
    private static final int TEAM_LEAD = 1;

    private static final long 员工 = 1L;
    private static final long 上级 = 2L;
    private static final long 同级同事 = 3L;
    private static final long 老总 = 4L;

    /** 只按喂进来的准则与层级回答的桩，不含任何矩阵知识。 */
    private static final class StubFacts implements TaskActorFacts {

        private final Map<Long, Grant> viewGrants = new HashMap<>();
        private final Map<Long, Grant> editGrants = new HashMap<>();
        private final Map<Long, Integer> levels = new HashMap<>();

        StubFacts actor(long userId, int level, Grant view, Grant edit) {
            levels.put(userId, level);
            viewGrants.put(userId, view);
            editGrants.put(userId, edit);
            return this;
        }

        @Override
        public Grant grantFor(long userId, Operation operation) {
            Map<Long, Grant> table = operation == Operation.VIEW ? viewGrants : editGrants;
            return table.getOrDefault(userId, Grant.STP);
        }

        @Override
        public int levelOf(long userId) {
            return levels.getOrDefault(userId, 0);
        }

        @Override
        public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
            return levelOf(actorUserId) > levelOf(otherUserId);
        }

        @Override
        public boolean existsAccountStrictlyHigherThan(long userId) {
            int level = levelOf(userId);
            return levels.values().stream().anyMatch(candidate -> candidate > level);
        }

        @Override
        public List<Long> userIdsStrictlyBelow(long userId) {
            int level = levelOf(userId);
            return levels.entrySet().stream()
                    .filter(entry -> entry.getValue() < level)
                    .map(Map.Entry::getKey)
                    .sorted()
                    .toList();
        }
    }

    @Test
    @DisplayName("完全放行准则：对任何人的任务都放行")
    void mngAlwaysAllows() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(员工, EMPLOYEE, Grant.MNG, Grant.MNG)
                        .actor(上级, TEAM_LEAD, Grant.HIE, Grant.CRT));

        assertTrue(permission.canView(员工, 上级));
        assertTrue(permission.canEdit(员工, 上级));
    }

    @Test
    @DisplayName("自己或下级准则：自己的与严格下级的任务放行，同级与他人的任务拒绝")
    void hieAllowsSelfAndSubordinatesOnly() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(上级, TEAM_LEAD, Grant.HIE, Grant.HIE)
                        .actor(员工, EMPLOYEE, Grant.HIE, Grant.HIE)
                        .actor(同级同事, TEAM_LEAD, Grant.HIE, Grant.HIE));

        assertTrue(permission.canView(上级, 上级), "自己");
        assertTrue(permission.canView(上级, 员工), "严格下级");
        assertFalse(permission.canView(上级, 同级同事), "同级不算下级");
        // 员工看老总：不是自己、也不比老总高
        assertFalse(permission.canView(员工, 老总));
    }

    @Test
    @DisplayName("创建者准则：只认创建者，连下级也不放行")
    void crtAllowsCreatorOnly() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(上级, TEAM_LEAD, Grant.HIE, Grant.CRT)
                        .actor(员工, EMPLOYEE, Grant.HIE, Grant.CRT));

        assertTrue(permission.canEdit(员工, 员工), "自己创建的");
        assertFalse(permission.canEdit(员工, 上级), "员工改不了别人建的");
        assertFalse(permission.canEdit(上级, 员工), "团队长用创建者准则，改不了下属建的");
    }

    @Test
    @DisplayName("拦截准则：即便是自己的任务也拒绝")
    void stpDeniesEvenOwn() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(员工, EMPLOYEE, Grant.STP, Grant.STP));

        assertFalse(permission.canView(员工, 员工));
        assertFalse(permission.canEdit(员工, 员工));
    }

    @Test
    @DisplayName("审核资格独立于增改：团队长改不了下属的任务，却能审核它")
    void reviewIsIndependentOfEdit() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(上级, TEAM_LEAD, Grant.HIE, Grant.CRT)
                        .actor(员工, EMPLOYEE, Grant.HIE, Grant.CRT));

        assertFalse(permission.canEdit(上级, 员工), "增改按创建者准则被拦");
        assertTrue(permission.canReview(上级, 员工), "审核按严格更高职位放行");
    }

    @Test
    @DisplayName("审核资格要求严格更高：本人与同级一律不合格")
    void reviewRequiresStrictlyHigher() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(员工, EMPLOYEE, Grant.MNG, Grant.MNG)
                        .actor(同级同事, EMPLOYEE, Grant.MNG, Grant.MNG)
                        .actor(上级, TEAM_LEAD, Grant.MNG, Grant.MNG));

        assertFalse(permission.canReview(员工, 员工), "本人不能审自己的");
        assertFalse(permission.canReview(同级同事, 员工), "同级不能审");
        assertFalse(permission.canReview(上级, 上级), "本人不能审自己的");
        assertTrue(permission.canReview(上级, 员工), "严格更高可以审");
    }

    @Test
    @DisplayName("管理员与创始人同级：管理员审不了创始人创建的任务，即便其增改是完全放行")
    void adminCannotReviewFounder() {
        TaskPermission permission = new TaskPermission(
                new StubFacts().actor(员工, 3, Grant.HIE, Grant.MNG)
                        .actor(老总, 3, Grant.HIE, Grant.HIE));

        assertTrue(permission.canEdit(员工, 老总), "增改完全放行");
        assertFalse(permission.canReview(员工, 老总), "同级不是上级，完全放行不由审核资格绕过");
    }

    @Test
    @DisplayName("没有可用上级：只在确有更高职位账号时才有审核人")
    void reviewerAvailabilityFollowsAccounts() {
        StubFacts lonely = new StubFacts().actor(员工, EMPLOYEE, Grant.HIE, Grant.CRT);
        assertFalse(new TaskPermission(lonely).hasAvailableReviewer(员工), "只有员工一人，无人可审");

        StubFacts withLead = new StubFacts()
                .actor(员工, EMPLOYEE, Grant.HIE, Grant.CRT)
                .actor(上级, TEAM_LEAD, Grant.HIE, Grant.CRT);
        assertTrue(new TaskPermission(withLead).hasAvailableReviewer(员工));

        StubFacts topOnly = new StubFacts().actor(老总, 3, Grant.MNG, Grant.MNG);
        assertFalse(new TaskPermission(topOnly).hasAvailableReviewer(老总), "最高层之上没有人");
    }
}
