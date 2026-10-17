package com.pandora.server.tests;

import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionEvaluator;
import com.pandora.server.services.TaskActorFacts;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 职位事实的内存替身，按职位登记，避免测试里到处出现层级数字。
 *
 * <p>它只回答「这个人是什么职位」以及由职位导出的层级比较；权限矩阵由
 * {@link FakePermissionCriteria} 提供。两者分开，矩阵抄错与职位判断写错才不会互相掩盖。
 */
final class FakeActorFacts implements TaskActorFacts {

    private final Map<Long, Role> roles = new LinkedHashMap<>();

    FakeActorFacts admin(long userId) {
        return role(userId, Role.ADMIN);
    }

    FakeActorFacts founder(long userId) {
        return role(userId, Role.FOUNDER);
    }

    FakeActorFacts departmentHead(long userId) {
        return role(userId, Role.DEPARTMENT_HEAD);
    }

    FakeActorFacts teamLead(long userId) {
        return role(userId, Role.TEAM_LEAD);
    }

    FakeActorFacts employee(long userId) {
        return role(userId, Role.EMPLOYEE);
    }

    FakeActorFacts role(long userId, Role role) {
        roles.put(userId, role);
        return this;
    }

    /** 移除一个已登记账号，用于模拟「原审核人已离开、无人可审」。 */
    FakeActorFacts remove(long userId) {
        roles.remove(userId);
        return this;
    }

    @Override
    public Role roleOf(long userId) {
        return roles.getOrDefault(userId, Role.EMPLOYEE);
    }

    @Override
    public int levelOf(long userId) {
        return switch (roleOf(userId)) {
            case ADMIN, FOUNDER -> LEVEL_ADMIN;
            case DEPARTMENT_HEAD -> LEVEL_DEPARTMENT_HEAD;
            case TEAM_LEAD -> LEVEL_TEAM_LEAD;
            case EMPLOYEE -> LEVEL_EMPLOYEE;
        };
    }

    @Override
    public boolean isStrictlyHigher(long actorUserId, long otherUserId) {
        return PermissionEvaluator.strictlyHigher(roleOf(actorUserId), roleOf(otherUserId));
    }

    @Override
    public boolean existsAccountStrictlyHigherThan(long userId) {
        int level = levelOf(userId);
        return roles.keySet().stream().anyMatch(candidate -> levelOf(candidate) > level);
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        int level = levelOf(userId);
        return roles.keySet().stream()
                .filter(candidate -> levelOf(candidate) < level)
                .sorted()
                .toList();
    }
}
