package com.pandora.server.tests.TaskTest;

import com.pandora.server.repositories.DepartmentRepository.DepartmentRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.requests.TaskAccessSnapshot;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.services.RolePermissionModule.OrganizationHierarchy;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;
import java.util.List;
import java.util.Optional;
import static org.mockito.Mockito.*;

class TaskWritePreparationTest {
    @Test void locksAllCandidatesInOrderAfterGuardAndBeforeDepartment() {
        var tasks = mock(TaskRepository.class);
        var departments = mock(DepartmentRepository.class);
        var users = mock(UserLifecycleLockPort.class);
        var hierarchy = mock(OrganizationHierarchy.class);
        var lock = new TaskWriteDepartmentLock(tasks, departments);
        ReflectionTestUtils.setField(lock, "users", users);
        ReflectionTestUtils.setField(lock, "hierarchy", hierarchy);
        when(tasks.findAccessSnapshotById(7L)).thenReturn(Optional.of(
                new TaskAccessSnapshot(7, 5, 10, 5, TaskStatus.IN_PROGRESS)));
        when(hierarchy.activeDepartment(10)).thenReturn(Optional.of(
                new TaskOrganizationFacts.DepartmentFact(10, 3L, true)));
        lock.prepareTaskWrite(7, () -> List.of(8L, 2L));
        var ordered = inOrder(users);
        // 新规则：附加用户 + 当前负责人 + 部门负责人，按 id 升序去重；无门闩、无无条件创始人。
        for (long id : List.of(2L, 3L, 5L, 8L)) ordered.verify(users).lock(id);
        verifyNoMoreInteractions(users);
        verifyNoInteractions(departments);
    }
}
