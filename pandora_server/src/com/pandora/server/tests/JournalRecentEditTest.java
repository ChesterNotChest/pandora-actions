package com.pandora.server.tests;

import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.schema.*;
import com.pandora.server.services.*;
import org.junit.jupiter.api.Test;
import java.time.*;
import java.util.Optional;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class JournalRecentEditTest {
    final JournalRepository journals = mock(JournalRepository.class);
    final UserFactsPort users = mock(UserFactsPort.class);
    final JournalAccess access = mock(JournalAccess.class);
    final LocalDate today = LocalDate.of(2026, 10, 22);
    final BusinessDate dates = mock(BusinessDate.class);
    final PermissionEvaluator.UserFact owner = new PermissionEvaluator.UserFact(1, Role.EMPLOYEE);
    final JournalWriter writer = new JournalWriter(journals, users, access, dates);

    void setup() {
        when(users.find(1)).thenReturn(Optional.of(owner));
        when(dates.today()).thenReturn(today);
    }
    @Test void allowsAllThreeDaysAndKeepsOriginalIdentity() {
        setup();
        for (int age = 0; age <= 2; age++) {
            LocalDate day = today.minusDays(age);
            Journal journal = spy(new Journal("原文", 1, day));
            when(journal.getId()).thenReturn(100L + age);
            when(journals.daily(1, day)).thenReturn(Optional.of(journal));
            when(journals.lockOrCreate(1, day, "修改")).thenReturn(journal);
            var saved = writer.save(owner, 1, day, "修改");
            assertEquals(100L + age, saved.id());
            assertEquals(day, saved.date());
            assertEquals(1, saved.creatorId());
            assertEquals("修改", saved.content());
        }
    }
    @Test void rejectsFutureOldMissingAndDeletedHistoryBeforeWriting() {
        setup();
        for (LocalDate day : new LocalDate[]{today.plusDays(1), today.minusDays(3)}) {
            assertThrows(BusinessException.class, () -> writer.save(owner, 1, day, "修改"));
        }
        when(journals.daily(1, today.minusDays(1))).thenReturn(Optional.empty());
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, today.minusDays(1), "补写"));
        Journal deleted = mock(Journal.class);
        when(deleted.isDisabled()).thenReturn(true);
        when(journals.daily(1, today.minusDays(2))).thenReturn(Optional.of(deleted));
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, today.minusDays(2), "恢复"));
        verify(journals, never()).lockOrCreate(anyLong(), any(), anyString());
    }
    @Test void rechecksWindowAfterLockAcrossMidnight() {
        setup();
        LocalDate oldest = today.minusDays(2);
        Journal journal = new Journal("原文", 1, oldest);
        when(journals.daily(1, oldest)).thenReturn(Optional.of(journal));
        when(journals.lockOrCreate(1, oldest, "修改")).thenReturn(journal);
        when(dates.today()).thenReturn(today, today, today.plusDays(1));
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, oldest, "修改"));
        assertEquals("原文", journal.getContent());
    }
    @Test void rejectsNewJournalCreatedAcrossMidnight() {
        setup();
        when(journals.daily(1, today)).thenReturn(Optional.empty());
        Journal created = mock(Journal.class);
        when(journals.lockOrCreate(1, today, "新日志")).thenReturn(created);
        when(dates.today()).thenReturn(today, today, today.plusDays(1), today.plusDays(1));
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, today, "新日志"));
        verify(journals).lockOrCreate(1, today, "新日志");
        verify(created, never()).restore(anyString());
    }
}
