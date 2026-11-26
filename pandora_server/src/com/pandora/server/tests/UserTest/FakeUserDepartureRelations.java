package com.pandora.server.tests.UserTest;



import java.util.ArrayList;
import java.util.List;

/** 离职组织清理端口的测试替身：只记录调用；真实清理由 SQLite 集成测试验证。 */
public final class FakeUserDepartureRelations {

    private final List<Long> cascaded = new ArrayList<>();

    private final List<Long> reconciled = new ArrayList<>();

    public void cascadeDeparture(long userId) {
        cascaded.add(userId);
    }

    public void reconcileViewRelationsAfterPositionChange(long userId) {
        reconciled.add(userId);
    }

    public List<Long> cascaded() {
        return List.copyOf(cascaded);
    }

    public List<Long> reconciled() {
        return List.copyOf(reconciled);
    }
}
