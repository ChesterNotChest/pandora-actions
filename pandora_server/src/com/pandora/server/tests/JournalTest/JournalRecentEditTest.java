package com.pandora.server.tests.JournalTest;


import com.pandora.server.services.UserModule.UserFactsPort;
import com.pandora.server.repositories.JournalRepository.JournalRepository;
import com.pandora.server.schema.Journal;
import com.pandora.server.schema.Role;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.JournalModule.JournalAccess;
import com.pandora.server.services.JournalModule.JournalWriter;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

/**
 * 日志窗口的单元级守卫：新建窗口为 D、D-1、D-2；已有日志只按「新建后 24 小时」判定
 * 可否编辑，与业务日期、是否补写无关。
 *
 * <p>真实事务、行锁与唯一约束由 MySQL 测试覆盖；本类只固定服务层的窗口状态机。
 */
public class JournalRecentEditTest {
    final JournalRepository journals = mock(JournalRepository.class);
    final UserFactsPort users = mock(UserFactsPort.class);
    final JournalAccess access = mock(JournalAccess.class);
    final LocalDate today = LocalDate.of(2026, 10, 22);
    final Instant now = Instant.parse("2026-10-22T02:00:00Z");
    final BusinessDate dates = mock(BusinessDate.class);
    final PermissionEvaluator.UserFact owner = new PermissionEvaluator.UserFact(1, Role.EMPLOYEE);
    final JournalWriter writer = new JournalWriter(journals, users, access, dates);
    final AtomicLong ids = new AtomicLong(100);

    void setup() {
        when(users.find(1)).thenReturn(Optional.of(owner));
        when(users.findFresh(1)).thenReturn(Optional.of(owner));
        when(dates.today()).thenReturn(today);
        when(dates.now()).thenReturn(now);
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
        Journal existing = new Journal("原文", 1, today, now.minus(Duration.ofHours(1)));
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

    @Test void backfillCreatesMissingHistoryOnly() {
        setup();
        for (int age = 1; age <= 2; age++) {
            LocalDate day = today.minusDays(age);
            when(journals.lockDaily(1, day)).thenReturn(Optional.empty());
            assertEquals(day, writer.save(owner, 1, day, "补写").date());
        }
    }

    @Test void backfilledJournalStaysEditableWithinWindow() {
        setup();
        LocalDate yesterday = today.minusDays(1);
        Journal existing = new Journal("历史原文", 1, yesterday, now.minus(Duration.ofHours(2)));
        ReflectionTestUtils.setField(existing, "id", 88L);
        when(journals.lockDaily(1, yesterday)).thenReturn(Optional.of(existing));
        when(journals.find(88L)).thenReturn(Optional.of(existing));

        assertEquals("补写后仍可改", writer.rewrite(owner, 88L, "补写后仍可改").content());
        assertEquals("按 id 重写也允许", writer.rewrite(owner, 88L, "按 id 重写也允许").content());
    }

    @Test void existingJournalOlderThanWindowIsRejected() {
        setup();
        LocalDate yesterday = today.minusDays(1);
        Journal existing = new Journal("历史原文", 1, yesterday, now.minus(Duration.ofHours(25)));
        ReflectionTestUtils.setField(existing, "id", 89L);
        when(journals.lockDaily(1, yesterday)).thenReturn(Optional.of(existing));
        when(journals.find(89L)).thenReturn(Optional.of(existing));

        code(409, () -> writer.save(owner, 1, yesterday, "超窗不得再改"));
        code(409, () -> writer.rewrite(owner, 89L, "超窗不得再改"));
    }

    @Test void todayJournalOlderThanWindowIsRejected() {
        setup();
        Journal existing = new Journal("今天的旧记录", 1, today, now.minus(Duration.ofHours(30)));
        ReflectionTestUtils.setField(existing, "id", 90L);
        when(journals.lockDaily(1, today)).thenReturn(Optional.of(existing));

        code(409, () -> writer.save(owner, 1, today, "今天也按 24 小时"));
    }

    @Test void futureAndOlderThanBackfillWindowAreRejectedBeforeWriting() {
        setup();
        for (LocalDate day : new LocalDate[]{today.plusDays(1), today.minusDays(3)}) {
            code(409, () -> writer.save(owner, 1, day, "不得写入"));
        }
        verify(journals, never()).save(any(Journal.class));
    }

    @Test void updateAcrossMidnightWithinWindowSucceeds() {
        setup();
        Journal existing = new Journal("原文", 1, today, now.minus(Duration.ofHours(3)));
        ReflectionTestUtils.setField(existing, "id", 99L);
        when(journals.lockDaily(1, today)).thenReturn(Optional.of(existing));
        when(journals.find(99L)).thenReturn(Optional.of(existing));
        // 业务日跨到次日，但距创建只有 3 小时，编辑窗口仍然有效。
        when(dates.today()).thenReturn(today, today.plusDays(1));

        assertEquals("跨日后仍在窗口内",
                writer.rewrite(owner, 99L, "跨日后仍在窗口内").content());
        assertEquals(today, existing.getDate());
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
