package com.pandora.server.tests.EmployeeContractTest;

import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus;
import com.pandora.server.services.EmployeeContractModule.EmployeeContractStatus.Status;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Set;
import java.util.stream.IntStream;

import static com.pandora.server.tests.EmployeeContractTest.EmployeeContractReminderBatchTest.contract;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoMoreInteractions;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

/**
 * 合同状态纯函数：业务自然日边界、开放结束与提醒窗口。
 */
public class EmployeeContractStatusTest {

    private static final LocalDate TODAY = LocalDate.of(2026, 11, 27);

    @Test
    void adminReminderTargetDatesCoverToday30And60() {
        var batch = new EmployeeContractReminderBatchTest.Batch();
        var today = EmployeeContractReminderBatchTest.TODAY;
        var rows = IntStream.of(-1, 0, 29, 30, 31, 59, 60, 61)
                .mapToObj(days -> contract(days + 2, batch.employee, days))
                .toArray(com.pandora.server.schema.EmployeeContract[]::new);
        batch.candidates(rows);
        assertEquals("""
                Pandora 劳动合同到期提醒（2026-12-04），共 3 份
                李明，合同 HT-2，2026-12-04 到期，剩余 0 天
                李明，合同 HT-32，2027-01-03 到期，剩余 30 天
                李明，合同 HT-62，2027-02-02 到期，剩余 60 天""", batch.dailyText());
        verify(batch.contracts).findByEndsOnIn(Set.of(today, today.plusDays(30), today.plusDays(60)));
        verifyNoMoreInteractions(batch.contracts);
        for (var row : rows) {
            assertEquals(today.plusDays(row.getId() - 2), row.getEndsOn());
            assertNull(row.getDisabledAt());
        }
    }

    @Test
    @DisplayName("日期边界与开放结束")
    void dateBoundariesAndOpenEnd() {
        LocalDate start = LocalDate.of(2026, 11, 1);
        LocalDate end = LocalDate.of(2026, 12, 31);

        assertEquals(Status.PENDING,
                EmployeeContractStatus.of(null, start, end, start.minusDays(1)));
        assertEquals(Status.ACTIVE,
                EmployeeContractStatus.of(null, start, end, start));
        assertEquals(Status.ACTIVE,
                EmployeeContractStatus.of(null, start, end, end));
        assertEquals(Status.EXPIRED,
                EmployeeContractStatus.of(null, start, end, end.plusDays(1)));

        assertEquals(Status.ACTIVE,
                EmployeeContractStatus.of(null, start, null, start.plusYears(10)));
        assertEquals(Status.DISABLED,
                EmployeeContractStatus.of(Instant.parse("2026-11-20T10:00:00Z"),
                        start, end, TODAY));
        assertNull(EmployeeContractStatus.daysUntilExpiry(null, start, null, TODAY));
    }

    @Test
    @DisplayName("签订日期和时区不歧义")
    void signedBeforeStartDoesNotActivate() {
        LocalDate signed = LocalDate.of(2026, 10, 1);
        LocalDate start = LocalDate.of(2026, 12, 1);

        assertEquals(Status.PENDING,
                EmployeeContractStatus.of(null, start, null, TODAY));
        assertEquals(Status.PENDING,
                EmployeeContractStatus.of(null, start, null, start.minusDays(1)));
        assertEquals(Status.ACTIVE,
                EmployeeContractStatus.of(null, start, null, start));
        // 签订日期本身不参与判定。
        assertEquals(Status.PENDING,
                EmployeeContractStatus.of(null, start, null, signed.plusDays(1)));
    }

    @Test
    @DisplayName("提醒窗口只覆盖 0 到 30 天")
    void reminderWindow() {
        LocalDate start = LocalDate.of(2026, 1, 1);
        LocalDate today = TODAY;

        assertEquals(30, EmployeeContractStatus.daysUntilExpiry(null, start,
                today.plusDays(30), today));
        assertEquals(1, EmployeeContractStatus.daysUntilExpiry(null, start,
                today.plusDays(1), today));
        assertEquals(0, EmployeeContractStatus.daysUntilExpiry(null, start, today, today));
        assertNull(EmployeeContractStatus.daysUntilExpiry(null, start,
                today.plusDays(31), today));
        assertNull(EmployeeContractStatus.daysUntilExpiry(null, start,
                today.minusDays(1), today));
        assertNull(EmployeeContractStatus.daysUntilExpiry(Instant.parse("2026-11-20T10:00:00Z"),
                start, today.plusDays(1), today));
    }

    @Test
    @DisplayName("附件文件名按编号安全化")
    void safeFileName() {
        assertEquals("HT-2026-001.pdf",
                EmployeeContractStatus.safePdfFileName("HT-2026-001"));
        assertEquals("a_b_c.pdf",
                EmployeeContractStatus.safePdfFileName("a/b\\c"));
        assertEquals("contract.pdf", EmployeeContractStatus.safePdfFileName(" \u0001 "));
    }
}
