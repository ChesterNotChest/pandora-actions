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
                when(journals.lockOrCreate(1, day, "修改")).thenReturn(journal);
            var saved = writer.save(owner, 1, day, "修改");
            assertEquals(100L + age, saved.id());
            assertEquals(day, saved.date());
            assertEquals(1, saved.creatorId());
            assertEquals("修改", saved.content());
        }
    }
    @Test void rejectsFutureAndOldBeforeWriting() {
        setup();
        for (LocalDate day : new LocalDate[]{today.plusDays(1), today.minusDays(3)}) {
            assertThrows(BusinessException.class, () -> writer.save(owner, 1, day, "修改"));
        }
        verify(journals, never()).lockOrCreate(anyLong(), any(), anyString());
    }
    @Test void createsMissingJournalsForAllThreeDays() {
        setup();
        for (int age = 0; age <= 2; age++) {
            LocalDate day = today.minusDays(age);
            Journal created = spy(new Journal("补写", 1, day));
            when(created.getId()).thenReturn(200L + age);
            when(journals.lockOrCreate(1, day, "补写")).thenReturn(created);
            assertEquals(day, writer.save(owner, 1, day, "补写").date());
        }
    }
    @Test void rechecksWindowAfterLockAcrossMidnight() {
        setup();
        LocalDate oldest = today.minusDays(2);
        Journal journal = new Journal("原文", 1, oldest);
        when(journals.lockOrCreate(1, oldest, "修改")).thenReturn(journal);
        when(dates.today()).thenReturn(today, today.plusDays(1));
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, oldest, "修改"));
        assertEquals("原文", journal.getContent());
    }
    @Test void allowsNewJournalAcrossMidnightWhileInWindow() {
        setup();
        Journal created = spy(new Journal("新日志", 1, today));
        when(created.getId()).thenReturn(300L);
        when(journals.lockOrCreate(1, today, "新日志")).thenReturn(created);
        when(dates.today()).thenReturn(today, today.plusDays(1));
        assertEquals(today, writer.save(owner, 1, today, "新日志").date());
    }
    @Test void rechecksWindowAfterContentChange() {
        setup();
        LocalDate oldest = today.minusDays(2);
        Journal journal = new Journal("原文", 1, oldest);
        when(journals.lockOrCreate(1, oldest, "修改")).thenReturn(journal);
        when(dates.today()).thenReturn(today, today, today.plusDays(1));
        assertThrows(BusinessException.class, () -> writer.save(owner, 1, oldest, "修改"));
    }
}
