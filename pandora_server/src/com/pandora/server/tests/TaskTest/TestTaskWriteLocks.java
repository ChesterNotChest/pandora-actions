package com.pandora.server.tests.TaskTest;


import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;

import static org.mockito.ArgumentMatchers.anyLong;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;

/** 单元/替身装配用的锁协调器；真实 MySQL 测试使用 Spring 的 DepartmentRepository。 */
public final class TestTaskWriteLocks {
    private TestTaskWriteLocks() {
    }

    public static TaskWriteDepartmentLock with(TaskRepository tasks) {
        TaskWriteDepartmentLock lock = mock(TaskWriteDepartmentLock.class);
        when(lock.tryLockTaskForWrite(anyLong())).thenReturn(true);
        when(lock.tryPrepareTaskWrite(anyLong(), org.mockito.ArgumentMatchers.anyCollection()))
                .thenReturn(new TaskWriteDepartmentLock.PreparedTaskWrite(0, null, 0, java.util.Set.of()));
        return lock;
    }
}
