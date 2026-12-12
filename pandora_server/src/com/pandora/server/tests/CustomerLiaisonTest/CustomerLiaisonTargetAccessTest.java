package com.pandora.server.tests.CustomerLiaisonTest;

import com.pandora.server.repositories.CustomerLiaisonRepository.CustomerLiaisonRepository;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.schema.Liaison;
import com.pandora.server.schema.Role;
import com.pandora.server.schema.TargetType;
import com.pandora.server.services.CustomerModule.CustomerOperations;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TagTargetModule.TargetAccess;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.TaskModule.TaskWriteDepartmentLock;
import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Instant;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

/** 通知/评论共享目标授权：CUSTOMER_LIAISON 只读看权，写入口显式拒绝。 */
public class CustomerLiaisonTargetAccessTest {

    private final CustomerLiaisonRepository liaisons = mock(CustomerLiaisonRepository.class);
    private final CustomerOperations customers = mock(CustomerOperations.class);
    private final TargetAccess access = new TargetAccess(
            mock(JournalRepository.class), mock(TaskRepository.class), mock(TaskPermission.class),
            mock(JournalAccess.class), mock(UserFactsPort.class), mock(BusinessDate.class),
            mock(TaskWriteDepartmentLock.class), liaisons, customers);

    @Test
    @DisplayName("customerLiaisonTargetReadsThroughCustomerViewOnly")
    void customerLiaisonTargetReadsThroughCustomerViewOnly() {
        UserFact actor = new UserFact(7L, Role.EMPLOYEE);
        Liaison liaison = Liaison.pending(9L, 7L, Instant.now(), "正文");
        ReflectionTestUtils.setField(liaison, "id", 31L);
        when(liaisons.findById(31L)).thenReturn(Optional.of(liaison));
        when(customers.canView(actor, 9L)).thenReturn(true);

        assertTrue(access.canView(actor, TargetType.CUSTOMER_LIAISON, 31L));
        assertThrows(BusinessException.class,
                () -> access.require(actor, TargetType.CUSTOMER_LIAISON, 31L, false, false));
        assertThrows(BusinessException.class,
                () -> access.canEdit(actor, TargetType.CUSTOMER_LIAISON, 31L));
    }

    @Test
    @DisplayName("customerLiaisonTargetMissingIsDenied")
    void customerLiaisonTargetMissingIsDenied() {
        when(liaisons.findById(99L)).thenReturn(Optional.empty());
        assertFalse(access.canView(new UserFact(7L, Role.EMPLOYEE),
                TargetType.CUSTOMER_LIAISON, 99L));
    }
}
