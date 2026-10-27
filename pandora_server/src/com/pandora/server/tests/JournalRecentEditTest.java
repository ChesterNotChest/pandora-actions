package com.pandora.server.tests;

import com.pandora.server.ports.UserFactsPort;
import com.pandora.server.repositories.JournalRepository;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Role;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.BusinessException;
import com.pandora.server.services.JournalAccess;
import com.pandora.server.services.JournalWriter;
import com.pandora.server.services.PermissionEvaluator;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

/**
 * 日志窗口的单元级守卫：今天可建/可改，D-1/D-2 只可补写缺失，补写后只读。
 *
 * <p>真实事务、行锁与唯一约束由 MySQL 测试覆盖；本类只固定服务层的日期状态机。
 */
class JournalRecentEditTest {
    final JournalRepository journals = mock(JournalRepository.class);
    final UserFactsPort users = mock(UserFactsPort.class);
    final JournalAccess access = mock(JournalAccess.class);
    final LocalDate today = LocalDate.of(2026, 10, 22);
    final BusinessDate dates = mock(BusinessDate.class);
    final PermissionEvaluator.UserFact owner = new PermissionEvaluator.UserFact(1, Role.EMPLOYEE);
    final JournalWriter writer = new JournalWriter(journals, users, access, dates);
    final AtomicLong ids = new AtomicLong(100);

    void setup() {
        when(users.find(1)).thenReturn(Optional.of(owner));
        when(users.findFresh(1)).thenReturn(Optional.of(owner));
        when(dates.today()).thenReturn(today);
        doAnswer(invocation -> {
            Journal journal = invocation.getArgument(0);
            ReflectionTestUtils.setField(journal, "id", ids.incrementAndGet());
            return journal;
        }).when(journals).save(any(Journal.class));
    }

    private void code(int expected, Runnable work) {
        assertEquals(expected, assertThrows(BusinessException.class, work::run).status());
    }

    @Test void todayCreateAndUpdateReuseOneRow() {
        setup();
        Journal existing = new Journal("原文", 1, today);
        ReflectionTestUtils.setField(existing, "id", 77L);
        when(journals.lockDaily(1, today)).thenReturn(Optional.of(existing));

        var updated = writer.save(owner, 1, today, "改写");
        assertEquals(77L, updated.id());
        assertEquals("改写", updated.content());
        assertEquals(today, updated.date());
        assertEquals(1, updated.creatorId());
        verify(journals, never()).save(any(Journal.class));
    }

    @Test void missingTodayIsCreated() {
        setup();
        when(journals.lockDaily(1, today)).thenReturn(Optional.empty());
        var created = writer.save(owner, 1, today, "新日志");
        assertEquals(today, created.date());
        assertEquals(1, created.creatorId());
        assertEquals("新日志", created.content());
        verify(journals).save(any(Journal.class));
    }

    @Test void backfillIsOnlyForMissingHistory() {
        setup();
        for (int age = 1; age <= 2; age++) {
            LocalDate day = today.minusDays(age);
            when(journals.lockDaily(1, day)).thenReturn(Optional.empty());
            assertEquals(day, writer.save(owner, 1, day, "补写").date());
        }
        Journal existing = new Journal("历史原文", 1, today.minusDays(1));
        ReflectionTestUtils.setField(existing, "id", 88L);
        when(journals.lockDaily(1, today.minusDays(1))).thenReturn(Optional.of(existing));
        when(journals.find(88L)).thenReturn(Optional.of(existing));
        code(409, () -> writer.save(owner, 1, today.minusDays(1), "不得再改"));
        code(409, () -> writer.rewrite(owner, 88L, "不得再改"));
    }

    @Test void futureAndOlderThanBackfillWindowAreRejectedBeforeWriting() {
        setup();
        for (LocalDate day : new LocalDate[]{today.plusDays(1), today.minusDays(3)}) {
            code(409, () -> writer.save(owner, 1, day, "不得写入"));
        }
        verify(journals, never()).lockDaily(anyLong(), any());
        verify(journals, never()).save(any(Journal.class));
    }

    @Test void updateAcrossMidnightRollsBackAndDoesNotDowngradeToBackfill() {
        setup();
        Journal existing = new Journal("原文", 1, today);
        ReflectionTestUtils.setField(existing, "id", 99L);
        when(journals.lockDaily(1, today)).thenReturn(Optional.of(existing));
        // 初始窗口 -> 行锁后 -> 正文变更后（跨到次日）。
        when(dates.today()).thenReturn(today, today, today.plusDays(1));

        code(409, () -> writer.save(owner, 1, today, "跨日修改"));
        assertEquals(99L, existing.getId());
        assertEquals(today, existing.getDate());
        // 失败时没有“创建”路径的落库。
        verify(journals, never()).save(any(Journal.class));
    }

    @Test void createAcrossMidnightInsideBackfillWindowCommitsAsBackfill() {
        setup();
        LocalDate target = today.minusDays(1);
        when(journals.lockDaily(1, target)).thenReturn(Optional.empty());
        java.util.concurrent.atomic.AtomicReference<LocalDate> now =
                new java.util.concurrent.atomic.AtomicReference<>(today);
        when(dates.today()).thenAnswer(invocation -> now.get());
        doAnswer(invocation -> {
            Journal journal = invocation.getArgument(0);
            ReflectionTestUtils.setField(journal, "id", ids.incrementAndGet());
            now.set(today.plusDays(1));
            return journal;
        }).when(journals).save(any(Journal.class));

        assertEquals(target, writer.save(owner, 1, target, "跨日补写").date());
    }

    @Test void createAcrossMidnightOutsideWindowRollsBack() {
        setup();
        LocalDate target = today.minusDays(1);
        when(journals.lockDaily(1, target)).thenReturn(Optional.empty());
        java.util.concurrent.atomic.AtomicReference<LocalDate> now =
                new java.util.concurrent.atomic.AtomicReference<>(today);
        when(dates.today()).thenAnswer(invocation -> now.get());
        doAnswer(invocation -> {
            Journal journal = invocation.getArgument(0);
            ReflectionTestUtils.setField(journal, "id", ids.incrementAndGet());
            now.set(today.plusDays(2));
            return journal;
        }).when(journals).save(any(Journal.class));

        code(409, () -> writer.save(owner, 1, target, "跨出窗口"));
    }
}
