package com.pandora.server.services.TaskHistoryModule;

import com.pandora.server.services.*;

/** 同步恢复事务内合并子操作的审计、版本和重审；退出（含异常）立即清理。 */
public final class TaskRestoreContext implements AutoCloseable {
    private static final ThreadLocal<Boolean> ACTIVE = new ThreadLocal<>();
    private TaskRestoreContext() { ACTIVE.set(true); }
    public static TaskRestoreContext open() {
        if (active()) throw new IllegalStateException("不允许嵌套任务恢复");
        return new TaskRestoreContext();
    }
    public static boolean active() { return Boolean.TRUE.equals(ACTIVE.get()); }
    @Override public void close() { ACTIVE.remove(); }
}
