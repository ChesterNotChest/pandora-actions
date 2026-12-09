package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.repositories.EmployeeContractRepository.EmployeeContractRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.User;
import com.pandora.server.services.AdminAuditLogModule.AdminAuditRecorder;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractAttachments;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractOperations;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind;
import com.pandora.server.services.UserModule.UserLifecycleLockPort;
import com.pandora.server.services.shared.BusinessDate;
import org.junit.jupiter.api.Test;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class EmployeeContractReminderBatchTest {
    @Test void filtersActiveUsersBeforeSingleContractQuery() {
        var contracts = mock(EmployeeContractRepository.class);
        var users = mock(UserRepository.class);
        var dates = mock(BusinessDate.class);
        var active = mock(User.class);
        when(active.getId()).thenReturn(7L);
        when(dates.today()).thenReturn(LocalDate.of(2026, 12, 4));
        when(users.findByIdInAndStatus(List.of(7L, 8L, 404L), AccountStatus.ENABLED)).thenReturn(List.of(active));
        when(contracts.findByUserIdIn(List.of(7L))).thenReturn(List.of());
        var operations = new EmployeeContractOperations(contracts, users, mock(UserLifecycleLockPort.class), dates,
                mock(EmployeeContractAttachments.class), mock(AdminAuditRecorder.class), Clock.systemUTC());
        var result = operations.reminders(List.of(7L, 8L, 404L, 7L, 0L));
        assertEquals(1, result.items().size());
        assertEquals(7L, result.items().get(0).userId());
        assertEquals(EmployeeContractReminderKind.NO_CONTRACT, result.items().get(0).kind());
        verify(users, times(1)).findByIdInAndStatus(anyList(), eq(AccountStatus.ENABLED));
        verify(contracts, times(1)).findByUserIdIn(List.of(7L));
    }
}
