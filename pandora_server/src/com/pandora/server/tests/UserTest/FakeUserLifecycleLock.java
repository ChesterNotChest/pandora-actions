package com.pandora.server.tests.UserTest;

import com.pandora.server.services.UserModule.UserLifecycleLockPort;

import java.util.ArrayList;
import java.util.List;

/** 用户生命周期锁的测试替身：只记录调用，真实 SQL 锁由 SQLite 测试验证。 */
public final class FakeUserLifecycleLock implements UserLifecycleLockPort {

    private final List<Long> locked = new ArrayList<>();

    @Override
    public void lock(long id) {
        locked.add(id);
    }

    public List<Long> locked() {
        return List.copyOf(locked);
    }

    public void clear() {
        locked.clear();
    }
}
