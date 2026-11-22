package com.pandora.server.tests;

import com.pandora.server.ports.UserDepartureRelationsPort;

import java.util.ArrayList;
import java.util.List;

/** 离职组织清理端口的测试替身：只记录调用；真实清理由 SQLite 集成测试验证。 */
final class FakeUserDepartureRelations implements UserDepartureRelationsPort {

    private final List<Long> cascaded = new ArrayList<>();

    private final List<Long> reconciled = new ArrayList<>();

    @Override
    public void cascadeDeparture(long userId, long actorId) {
        cascaded.add(userId);
    }

    @Override
    public void reconcileViewRelationsAfterPositionChange(long userId) {
        reconciled.add(userId);
    }

    List<Long> cascaded() {
        return List.copyOf(cascaded);
    }

    List<Long> reconciled() {
        return List.copyOf(reconciled);
    }
}
