package com.pandora.server.tests.AdminAuditLogTest;

import com.pandora.server.repositories.AdminAuditLogRepository.BusinessAuditLogRepository;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.shared.BusinessDate;
import com.pandora.server.services.shared.BusinessTime;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.mockito.Mockito.verifyNoInteractions;
import com.pandora.server.services.shared.BusinessException;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator;

/** 系统日志查询的超出末页边界：同一结果筛选只计一次，超出末页返回空集合且结束分页。 */
public class AuditLogPagingBoundaryTest {

    private static final Clock FIXED_CLOCK =
            Clock.fixed(Instant.parse("2026-11-17T00:00:00Z"), ZoneOffset.UTC);
    private static final UserFact ADMIN = new UserFact(1L, Role.ADMIN);

    private final BusinessAuditLogRepository logs = mock(BusinessAuditLogRepository.class);
    private final PermissionService permissions = mock(PermissionService.class);
    private final AuditLogService service = new AuditLogService(
            logs, permissions,
            new BusinessDate(FIXED_CLOCK, "+08:00"),
            new BusinessTime(FIXED_CLOCK, ZoneId.of("+08:00")));

    @Test
    void pageBeyondLastKeepsFilteredTotalAndEndsPagination() {
        when(logs.count(any(), any(), any(), any(), any(), eq(false))).thenReturn(1L);

        PageResult<AuditLogItem> result = service.page(
                ADMIN, null, null, null, null, null, false, 2, 2);

        assertTrue(result.items().isEmpty(), "超出末页不读取也不返回任何记录");
        assertEquals(1L, result.total(), "total 仍来自同一过滤集合");
        assertEquals(2, result.page());
        assertEquals(2, result.size());
        assertTrue(result.last(), "超出末页必须给出结束判据");

        verify(logs).count(any(), any(), any(), any(), any(), eq(false));
        verify(logs, never()).page(any(), any(), any(), any(), any(), eq(false),
                anyInt(), anyInt());
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 50, 99, 100})
    void pageAcceptsFivePointSizes(int size) {
        when(logs.count(any(), any(), any(), any(), any(), eq(false))).thenReturn(100L);
        when(logs.page(any(), any(), any(), any(), any(), eq(false), eq(0), eq(size)))
                .thenReturn(java.util.List.of());
        var page = service.page(ADMIN, null, null, null, null, null, false, 0, size);
        assertEquals(0, page.page());
        assertEquals(size, page.size());
        assertEquals(100L, page.total());
        assertTrue(page.items().isEmpty());
        assertEquals(size == 100, page.last());
        verify(logs).page(any(), any(), any(), any(), any(), eq(false), eq(0), eq(size));
    }

    @org.junit.jupiter.params.ParameterizedTest
    @org.junit.jupiter.params.provider.ValueSource(ints = {1, 2, 16, 30, 31})
    void dateRangeAcceptsFivePointDayCounts(int days) {
        LocalDate end = LocalDate.of(2026, 11, 17);
        LocalDate start = end.minusDays(days - 1L);
        Instant from = start.atStartOfDay(ZoneOffset.ofHours(8)).toInstant();
        Instant to = end.plusDays(1).atStartOfDay(ZoneOffset.ofHours(8)).toInstant();
        when(logs.count(from, to, null, null, null, false)).thenReturn(0L);
        var page = service.page(ADMIN, start.toString(), end.toString(), null, null, null, false, 0, 20);
        assertEquals(0L, page.total());
        assertTrue(page.items().isEmpty());
        assertTrue(page.last());
        verify(logs).count(from, to, null, null, null, false);
        verify(logs, never()).page(any(), any(), any(), any(), any(), any(), anyInt(), anyInt());
    }

    @Test
    void dateRangeRejectsReverseAndThirtyTwoDays() {
        for (String start : new String[]{"2026-11-18", "2026-10-17"}) {
            var ex = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                    () -> service.page(ADMIN, start, "2026-11-17", null, null, null, false, 0, 20));
            assertEquals("VALIDATION_FAILED", ex.code());
            assertEquals(400, ex.status());
            assertTrue(ex.fields().keySet().containsAll(java.util.Set.of("start", "end")));
        }
        verifyNoInteractions(logs);
    }

    @Test
    void pageRejectsInvalidPagingBeforeRepository() {
        for (int[] input : new int[][]{{-1, 20}, {0, 0}, {0, 101}}) {
            var ex = assertThrows(com.pandora.server.services.shared.BusinessException.class,
                    () -> service.page(ADMIN, null, null, null, null, null, false, input[0], input[1]));
            assertEquals("VALIDATION_FAILED", ex.code());
            assertEquals(400, ex.status());
            assertTrue(ex.fields().containsKey(input[0] < 0 ? "page" : "size"));
        }
        verifyNoInteractions(logs);
    }

    @Test
    void overflowingOffsetWithHugeTotalSkipsQuery() {
        when(logs.count(any(), any(), any(), any(), any(), eq(false))).thenReturn(4_000_000_000L);

        PageResult<AuditLogItem> result = service.page(
                ADMIN, null, null, null, null, null, false, 30_000_000, 100);

        assertTrue(result.items().isEmpty(), "偏移超出整型范围时不得查询仓储");
        assertTrue(result.last(), "超大总数下仍必须结束分页");
        assertEquals(4_000_000_000L, result.total());
        verify(logs, never()).page(any(), any(), any(), any(), any(), eq(false), anyInt(), anyInt());
    }

}
