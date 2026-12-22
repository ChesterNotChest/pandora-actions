package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.schema.EmployeeContract;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderClassifier;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractReminderKind;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus;
import org.junit.jupiter.api.Test;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class EmployeeContractReminderClassifierTest {
    private static final LocalDate TODAY = LocalDate.of(2026, 12, 4);

    @Test void webReminderWindowRemainsZeroToThirty() {
        assertEquals(30, EmployeeContractStatus.REMINDER_WINDOW_DAYS);
        var start = TODAY.minusDays(1);
        for (int days : new int[]{0, 1, 30, 31, 60}) {
            var end = TODAY.plusDays(days);
            var result = EmployeeContractReminderClassifier.classify(List.of(contract(1, start, end, false)), TODAY);
            var remaining = EmployeeContractStatus.daysUntilExpiry(null, start, end, TODAY);
            if (days <= 30) {
                assertEquals(EmployeeContractReminderKind.EXPIRING, result.kind());
                assertEquals(days, result.daysRemaining());
                assertEquals(days, remaining);
            } else {
                assertNull(result);
                assertNull(remaining);
            }
        }
    }
    private static EmployeeContract contract(long id, LocalDate start, LocalDate end, boolean disabled) {
        EmployeeContract c = mock(EmployeeContract.class);
        when(c.getId()).thenReturn(id);
        when(c.getStartsOn()).thenReturn(start);
        when(c.getEndsOn()).thenReturn(end);
        when(c.getDisabledAt()).thenReturn(disabled ? Instant.parse("2026-01-01T00:00:00Z") : null);
        return c;
    }
    @Test void noContractAndLatestExpired() {
        var none = EmployeeContractReminderClassifier.classify(List.of(), TODAY);
        assertEquals(EmployeeContractReminderKind.NO_CONTRACT, none.kind());
        assertNull(none.contractId()); assertNull(none.daysRemaining());
        var old = contract(1, TODAY.minusYears(2), TODAY.minusDays(30), false);
        var recent = contract(2, TODAY.minusYears(1), TODAY.minusDays(1), false);
        var result = EmployeeContractReminderClassifier.classify(List.of(old, recent), TODAY);
        assertEquals(EmployeeContractReminderKind.EXPIRED, result.kind());
        assertEquals(2L, result.contractId()); assertNull(result.daysRemaining());
    }
    @Test void disabledHistoryAndFutureContract() {
        var disabled = contract(1, TODAY.minusYears(1), TODAY, true);
        var disabledResult = EmployeeContractReminderClassifier.classify(List.of(disabled), TODAY);
        assertEquals(EmployeeContractReminderKind.NO_VALID_CONTRACT, disabledResult.kind());
        assertNull(disabledResult.contractId());
        assertNull(disabledResult.daysRemaining());
        var future = contract(2, TODAY.plusDays(1), TODAY.plusYears(1), false);
        assertNull(EmployeeContractReminderClassifier.classify(List.of(future), TODAY));
        assertNull(EmployeeContractReminderClassifier.classify(List.of(disabled, future), TODAY));
    }
    @Test void activeAndFutureTakePrecedenceOverExpired() {
        var expired = contract(1, TODAY.minusYears(1), TODAY.minusDays(1), false);
        for (int days : new int[]{0, 1, 30}) {
            var active = contract(2, TODAY.minusDays(1), TODAY.plusDays(days), false);
            var result = EmployeeContractReminderClassifier.classify(List.of(expired, active), TODAY);
            assertEquals(EmployeeContractReminderKind.EXPIRING, result.kind());
            assertEquals(days, result.daysRemaining());
        }
        assertNull(EmployeeContractReminderClassifier.classify(List.of(expired,
                contract(3, TODAY.minusDays(1), TODAY.plusDays(31), false)), TODAY));
        assertNull(EmployeeContractReminderClassifier.classify(List.of(expired,
                contract(4, TODAY.minusDays(1), null, false)), TODAY));
        assertNull(EmployeeContractReminderClassifier.classify(List.of(expired,
                contract(5, TODAY.plusDays(1), null, false)), TODAY));
    }
    @Test void stableSelectionForOverlappingFacts() {
        var laterStart = contract(3, TODAY.minusDays(1), TODAY.plusDays(10), false);
        var earliestHighId = contract(2, TODAY.minusDays(5), TODAY.plusDays(20), false);
        var earliestLowId = contract(1, TODAY.minusDays(5), TODAY.plusDays(30), false);
        var result = EmployeeContractReminderClassifier.classify(
                List.of(laterStart, earliestHighId, earliestLowId), TODAY);
        assertEquals(1L, result.contractId());
        assertEquals(30, result.daysRemaining());
        var older = contract(4, TODAY.minusYears(1), TODAY.minusDays(1), false);
        var tieHigherId = contract(5, TODAY.minusYears(1), TODAY.minusDays(1), false);
        assertEquals(5L, EmployeeContractReminderClassifier.classify(List.of(older, tieHigherId), TODAY).contractId());
    }

}
