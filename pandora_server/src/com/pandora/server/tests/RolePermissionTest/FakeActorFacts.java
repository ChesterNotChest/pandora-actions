package com.pandora.server.tests.RolePermissionTest;

import com.pandora.server.schema.Role;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import com.pandora.server.services.TaskModule.TaskActorFacts;

import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

/**
 * 职位事实的内存替身，按职位登记，避免测试里到处出现层级数字。
 *
 * <p>它只回答「这个人是什么职位」以及由职位导出的层级比较；权限矩阵由
 * {@link FakePermissionCriteria} 提供。两者分开，矩阵抄错与职位判断写错才不会互相掩盖。
 */
public final class FakeActorFacts implements TaskActorFacts {

    private final Map<Long, Role> roles = new LinkedHashMap<>();
    private final Map<Long, Set<Long>> deniedSuperiorPairs = new HashMap<>();
    private boolean failOnActualAccountCollectionQuery;
    private boolean unknownUsersAreMissing;

    /**
     * 未登记的用户按“不存在”处理；默认仍按员工处理，避免改变既有测试身份语义。
     */
    public FakeActorFacts unknownUsersAreMissing() {
        this.unknownUsersAreMissing = true;
        return this;
    }

    public FakeActorFacts admin(long userId) {
        return role(userId, Role.ADMIN);
    }

    public FakeActorFacts founder(long userId) {
        return role(userId, Role.FOUNDER);
    }

    public FakeActorFacts departmentHead(long userId) {
        return role(userId, Role.DEPARTMENT_HEAD);
    }

    public FakeActorFacts teamLead(long userId) {
        return role(userId, Role.TEAM_LEAD);
    }

    public FakeActorFacts employee(long userId) {
        return role(userId, Role.EMPLOYEE);
    }

    public FakeActorFacts role(long userId, Role role) {
        roles.put(userId, role);
        return this;
    }

    /** 移除一个已登记账号，用于模拟账号集合变化。 */
    public FakeActorFacts remove(long userId) {
        roles.remove(userId);
        return this;
    }

    /** 模拟职位更高但当前组织范围不允许审核某人的服务端判定。 */
    public FakeActorFacts denySuperior(long actorUserId, long otherUserId) {
        deniedSuperiorPairs.computeIfAbsent(actorUserId, ignored -> new HashSet<>())
                .add(otherUserId);
        return this;
    }

    /**
     * 让所有实际账号集合查询失败。
     *
     * <p>审核判定只按职位层级，不应读取「实际有哪些账号」；创建、重提与关键内容重判
     * 一旦走到集合查询，测试会在这里直接失败。
     */
    public FakeActorFacts failOnActualAccountCollectionQuery() {
        this.failOnActualAccountCollectionQuery = true;
        return this;
    }

    @Override
    public Role roleOf(long userId) {
        return roles.getOrDefault(userId, Role.EMPLOYEE);
    }

    @Override
    public java.util.Optional<PermissionEvaluator.UserFact> findUserFact(long userId) {
        if (unknownUsersAreMissing && !roles.containsKey(userId)) {
            return java.util.Optional.empty();
        }
        return java.util.Optional.of(new PermissionEvaluator.UserFact(userId, roleOf(userId)));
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
        if (deniedSuperiorPairs.getOrDefault(actorUserId, Set.of()).contains(otherUserId)) {
            return false;
        }
        return PermissionEvaluator.strictlyHigher(roleOf(actorUserId), roleOf(otherUserId));
    }

    @Override
    public List<Long> userIdsStrictlyBelow(long userId) {
        if (failOnActualAccountCollectionQuery) {
            throw new AssertionError("审核判定不应查询实际账号集合");
        }
        int level = levelOf(userId);
        return roles.keySet().stream()
                .filter(candidate -> levelOf(candidate) < level)
                .sorted()
                .toList();
    }
}
