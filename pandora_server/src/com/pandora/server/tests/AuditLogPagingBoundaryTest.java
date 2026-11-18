package com.pandora.server.tests;

import com.pandora.server.repositories.BusinessAuditLogRepository;
import com.pandora.server.requests.AuditLogItem;
import com.pandora.server.requests.PageResult;
import com.pandora.server.schema.Role;
import com.pandora.server.services.AuditLogService;
import com.pandora.server.services.BusinessDate;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.PermissionService;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/** 系统日志查询的超出末页边界：同一结果筛选只计一次，超出末页返回空集合且结束分页。 */
class AuditLogPagingBoundaryTest {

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
}
