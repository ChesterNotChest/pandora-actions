package com.pandora.server.tests.TaskUserTest;

import com.pandora.server.tests.*;
import com.pandora.server.repositories.TaskRepository.TaskRepository;
import com.pandora.server.repositories.UserRepository.UserRepository;
import com.pandora.server.requests.PersonCalendarOverview;
import com.pandora.server.schema.AccountStatus;
import com.pandora.server.schema.TaskStatus;
import com.pandora.server.schema.User;
import com.pandora.server.services.ApiException;
import com.pandora.server.services.BusinessTime;
import com.pandora.server.services.ErrorCode;
import com.pandora.server.services.PersonCalendarService;
import com.pandora.server.services.TaskModule.TaskPermission;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import tools.jackson.databind.json.JsonMapper;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

/**
 * 目标员工月概览的服务层合同：人员级授权、最小字段、计数口径与月份校验。
 *
 * <p>真实 SQL 与目标有效关联由 TaskTargetOverviewMysqlTest 覆盖；本类只验证
 * 服务层不会扩大字段、不会在零分母时伪造百分比。
 */
public class TaskTargetOverviewApiTest {

    private static final long ACTOR = 11L;
    private static final long TARGET = 22L;
    private static final Clock CLOCK = Clock.fixed(
            Instant.parse("2026-10-16T02:00:00Z"), ZoneOffset.UTC);

    private final UserRepository users = mock(UserRepository.class);
    private final TaskRepository tasks = mock(TaskRepository.class);
    private final TaskPermission permission = mock(TaskPermission.class);
    private final PersonCalendarService service = new PersonCalendarService(
            users, tasks, permission, new BusinessTime(CLOCK, ZoneOffset.ofHours(8)));

    private User target(AccountStatus status) {
        User user = mock(User.class);
        when(user.getId()).thenReturn(TARGET);
        when(user.getStatus()).thenReturn(status);
        when(user.getRealName()).thenReturn("张三");
        when(user.getPhone()).thenReturn("13800000000");
        when(user.getEmail()).thenReturn("zhang@example.com");
        return user;
    }

    private void allowed() {
        User user = target(AccountStatus.ENABLED);
        when(users.findById(TARGET)).thenReturn(Optional.of(user));
        when(permission.canViewPersonCalendar(ACTOR, TARGET)).thenReturn(true);
        when(permission.targetAssociationScope(TARGET))
                .thenReturn(TaskPermission.TargetAssociationScope.department(10));
        when(permission.viewScope(ACTOR)).thenReturn(TaskPermission.TaskViewScope.self(ACTOR, 10));
    }

    private void counts(long completed, long executable) {
        when(tasks.countTargetTasksInWindow(anyCollection(), eq(Long.valueOf(TARGET)),
                anyBoolean(), anyBoolean(), any(), any(), any(),
                anyBoolean(), anyBoolean(), anyBoolean(), anyBoolean(), anyBoolean(), any(), anyCollection(), any()))
                .thenAnswer(invocation -> {
                    Collection<?> statuses = invocation.getArgument(0);
                    return statuses.size() == 1 ? completed : executable;
                });
    }

    @Test void supervisorReadsOverviewCountsAndAllowedProfileFields() throws Exception {
        allowed();
        counts(1, 2);
        PersonCalendarOverview result = service.overview(ACTOR, TARGET, "2026-10");
        assertEquals(TARGET, result.userId());
        assertEquals("张三", result.name());
        assertEquals("13800000000", result.phone());
        assertEquals("zhang@example.com", result.email());
        assertEquals("2026-10", result.month());
        assertEquals(1, result.completed());
        assertEquals(2, result.executable());
        assertTrue(result.applicable());

        String json = JsonMapper.builder().build().writeValueAsString(result);
        assertFalse(json.contains("ratePercent"));
        assertFalse(json.contains("idCard"));
        assertFalse(json.contains("birthday"));
        assertFalse(json.contains("mbti"));
    }

    @Test void missingOrDisabledTargetIsNotFound() {
        when(users.findById(TARGET)).thenReturn(Optional.empty());
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class,
                        () -> service.overview(ACTOR, TARGET, "2026-10")).getCode());

        User disabled = target(AccountStatus.DISABLED);
        when(users.findById(TARGET)).thenReturn(Optional.of(disabled));
        assertEquals(ErrorCode.NOT_FOUND,
                assertThrows(ApiException.class,
                        () -> service.overview(ACTOR, TARGET, "2026-10")).getCode());
    }

    @Test void unauthorizedTargetIsForbidden() {
        User user = target(AccountStatus.ENABLED);
        when(users.findById(TARGET)).thenReturn(Optional.of(user));
        when(permission.canViewPersonCalendar(ACTOR, TARGET)).thenReturn(false);
        assertEquals(ErrorCode.FORBIDDEN,
                assertThrows(ApiException.class,
                        () -> service.overview(ACTOR, TARGET, "2026-10")).getCode());
    }

    @Test void invalidMonthIsValidationFailed() {
        allowed();
        ApiException failure = assertThrows(ApiException.class,
                () -> service.overview(ACTOR, TARGET, "2026-13"));
        assertEquals(ErrorCode.VALIDATION_FAILED, failure.getCode());
        assertTrue(failure.getFields().containsKey("month"));
    }

    @Test void zeroDenominatorAndNoRatePercent() throws Exception {
        allowed();
        counts(0, 0);
        PersonCalendarOverview result = service.overview(ACTOR, TARGET, "2026-10");
        assertEquals(0, result.completed());
        assertEquals(0, result.executable());
        assertFalse(result.applicable());
        String json = JsonMapper.builder().build().writeValueAsString(result);
        assertFalse(json.contains("ratePercent"));
        assertFalse(json.contains("0%"));
    }

    @Test void omittedMonthUsesCurrentBusinessMonth() {
        allowed();
        counts(0, 0);
        clearInvocations(tasks);
        // UTC 仍是 2026-09-30，业务时区 +08:00 已是 2026-10-01；默认月必须是 2026-10。
        Clock boundaryClock = Clock.fixed(
                Instant.parse("2026-09-30T16:30:00Z"), ZoneOffset.UTC);
        PersonCalendarService boundaryService = new PersonCalendarService(
                users, tasks, permission,
                new BusinessTime(boundaryClock, ZoneOffset.ofHours(8)));

        PersonCalendarOverview omitted = boundaryService.overview(ACTOR, TARGET, null);
        PersonCalendarOverview blank = boundaryService.overview(ACTOR, TARGET, "   ");
        assertEquals("2026-10", omitted.month());
        assertEquals("2026-10", blank.month());

        ArgumentCaptor<Instant> from = ArgumentCaptor.forClass(Instant.class);
        ArgumentCaptor<Instant> to = ArgumentCaptor.forClass(Instant.class);
        verify(tasks, times(4)).countTargetTasksInWindow(anyCollection(),
                eq(Long.valueOf(TARGET)), anyBoolean(), anyBoolean(), any(),
                from.capture(), to.capture(),
                anyBoolean(), anyBoolean(), anyBoolean(), anyBoolean(), anyBoolean(), any(), anyCollection(), any());
        assertEquals(Instant.parse("2026-09-30T16:00:00Z"), from.getAllValues().get(0));
        assertEquals(Instant.parse("2026-10-31T16:00:00Z"), to.getAllValues().get(0));
        assertTrue(from.getAllValues().stream()
                .allMatch(value -> value.equals(Instant.parse("2026-09-30T16:00:00Z"))));
        assertTrue(to.getAllValues().stream()
                .allMatch(value -> value.equals(Instant.parse("2026-10-31T16:00:00Z"))));
    }

    @Test void responseOnlyAllowedFieldsNoIdCardBirthdayMbti() throws Exception {
        allowed();
        counts(3, 3);
        String json = JsonMapper.builder().build().writeValueAsString(
                service.overview(ACTOR, TARGET, "2026-10"));
        assertTrue(json.contains("\"name\""));
        assertTrue(json.contains("\"phone\""));
        assertTrue(json.contains("\"email\""));
        assertTrue(json.contains("\"completed\""));
        assertTrue(json.contains("\"executable\""));
        assertTrue(json.contains("\"applicable\""));
        assertFalse(json.contains("idCard"));
        assertFalse(json.contains("birthday"));
        assertFalse(json.contains("mbti"));
        assertFalse(json.contains("ratePercent"));
    }
}
