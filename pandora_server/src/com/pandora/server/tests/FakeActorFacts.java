package com.pandora.server.tests;

import com.pandora.server.services.TaskActorFacts;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 职位事实的内存替身，按职位名登记，避免测试里到处出现层级数字。
 *
 * <p>与 {@code ConfiguredTaskActorFacts} 用的是同一套层级与准则 —— 那套表的正确性由
 * {@link ConfiguredTaskActorFactsTest} 逐格对照矩阵验证，本替身只负责让上层测试
 * 用「一个员工」「一个老总」这样的说法表达场景。
 */
final class FakeActorFacts implements TaskActorFacts {

    private final Map<Long, Integer> levels = new LinkedHashMap<>();
    private final Map<Long, Grant> viewGrants = new LinkedHashMap<>();
    private final Map<Long, Grant> editGrants = new LinkedHashMap<>();

    FakeActorFacts admin(long userId) {
        return actor(userId, LEVEL_ADMIN, Grant.MNG, Grant.MNG);
    }

    FakeActorFacts founder(long userId) {
        return actor(userId, LEVEL_ADMIN, Grant.HIE, Grant.MNG);
    }

    FakeActorFacts departmentHead(long userId) {
        return actor(userId, LEVEL_DEPARTMENT_HEAD, Grant.HIE, Grant.HIE);
    }

    FakeActorFacts teamLead(long userId) {
        return actor(userId, LEVEL_TEAM_LEAD, Grant.HIE, Grant.CRT);
    }

    FakeActorFacts employee(long userId) {
        return actor(userId, LEVEL_EMPLOYEE, Grant.HIE, Grant.CRT);
    }

    FakeActorFacts actor(long userId, int level, Grant view, Grant edit) {
        levels.put(userId, level);
        viewGrants.put(userId, view);
        editGrants.put(userId, edit);
        return this;
    }

    @Override
    public Grant grantFor(long userId, Operation operation) {
        Map<Long, Grant> table = operation == Operation.VIEW ? viewGrants : editGrants;
        return table.getOrDefault(userId, Grant.CRT);
    }

    @Override
    public int levelOf(long userId) {
        return levels.getOrDefault(userId, LEVEL_EMPLOYEE);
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
