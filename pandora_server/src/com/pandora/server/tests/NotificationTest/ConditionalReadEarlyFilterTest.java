package com.pandora.server.controller;

import com.pandora.server.schema.Role;
import com.pandora.server.services.PermissionService;
import com.pandora.server.services.RolePermissionModule.PermissionEvaluator.UserFact;
import com.pandora.server.services.TaskModule.TaskOrganizationFacts;
import com.pandora.server.services.TaskModule.TaskPermission;
import com.pandora.server.services.shared.ConditionalReadRevisions;
import java.util.Map;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.Optional;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.test.util.ReflectionTestUtils;
import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class ConditionalReadEarlyFilterTest {
    @Test void queryKeysDoNotReuseDifferentRepresentations() throws Exception {
        var revisions = mock(ConditionalReadRevisions.class);
        var permissions = mock(PermissionService.class);
        var taskPermission = mock(TaskPermission.class);
        var organization = mock(TaskOrganizationFacts.class);
        when(revisions.snapshot()).thenReturn(Map.of("tasks", 1L, "notifications", 1L, "authorization", 1L));
        when(permissions.currentActor("Bearer valid")).thenReturn(new UserFact(1, Role.EMPLOYEE));
        var filter = new NotificationConditionalGetFilter();
        ReflectionTestUtils.setField(filter, "gate", new ConditionalReadGate(revisions, permissions, taskPermission, organization));
        var calls = new AtomicInteger();
        jakarta.servlet.FilterChain chain = (request, response) -> {
            calls.incrementAndGet();
            String page = request.getParameter("page");
            response.getWriter().write("1".equals(page) ? "{\"items\":[2]}" : "{\"items\":[1]}");
        };
        var first = new MockHttpServletRequest("GET", "/api/tasks");
        first.addHeader("Authorization", "Bearer valid");
        first.addParameter("page", "0");
        var firstResponse = new MockHttpServletResponse();
        filter.doFilter(first, firstResponse, chain);
        String etag = firstResponse.getHeader("ETag");
        for (String page : new String[]{"1", "2", "1"}) {
            var request = new MockHttpServletRequest("GET", "/api/tasks");
            request.addHeader("Authorization", "Bearer valid");
            request.addHeader("If-None-Match", etag);
            request.addParameter("page", page);
            var response = new MockHttpServletResponse();
            filter.doFilter(request, response, chain);
            assertEquals("2".equals(page) ? 304 : 200, response.getStatus());
            if ("2".equals(page)) assertEquals(etag, response.getHeader("ETag"));
        }
        assertEquals(4, calls.get(), "跨查询必须重新计算，不能错误命中旧索引");
    }

    @Test void concurrentRevisionChangeDoesNotRegisterAnOldRepresentation() throws Exception {
        var revisions = mock(ConditionalReadRevisions.class);
        var permissions = mock(PermissionService.class);
        var taskPermission = mock(TaskPermission.class);
        var organization = mock(TaskOrganizationFacts.class);
        var revision = new AtomicInteger(1);
        when(revisions.snapshot()).thenAnswer(ignored -> Map.of("tasks", (long) revision.get(), "notifications", 1L, "authorization", 1L));
        when(permissions.currentActor("Bearer valid")).thenReturn(new UserFact(1, Role.EMPLOYEE));
        var filter = new NotificationConditionalGetFilter();
        ReflectionTestUtils.setField(filter, "gate", new ConditionalReadGate(revisions, permissions, taskPermission, organization));
        var calls = new AtomicInteger();
        jakarta.servlet.FilterChain chain = (request, response) -> {
            if (calls.incrementAndGet() == 1) revision.incrementAndGet();
            response.getWriter().write("{\"data\":[]}");
        };
        var first = new MockHttpServletRequest("GET", "/api/tasks");
        first.addHeader("Authorization", "Bearer valid");
        var firstResponse = new MockHttpServletResponse();
        filter.doFilter(first, firstResponse, chain);
        String etag = firstResponse.getHeader("ETag");
        var second = new MockHttpServletRequest("GET", "/api/tasks");
        second.addHeader("Authorization", "Bearer valid");
        second.addHeader("If-None-Match", etag);
        var recomputed = new MockHttpServletResponse();
        filter.doFilter(second, recomputed, chain);
        assertEquals(304, recomputed.getStatus(), "相同正文可在完整重算后返回304");
        assertEquals(2, calls.get(), "跨修订的旧结果不得登记");
        var third = new MockHttpServletRequest("GET", "/api/tasks");
        third.addHeader("Authorization", "Bearer valid");
        third.addHeader("If-None-Match", etag);
        filter.doFilter(third, new MockHttpServletResponse(), chain);
        assertEquals(2, calls.get(), "重算后的稳定表示才可提前命中");
    }

    @Test void changedTargetPermissionDoesNotUsePriorIndex() throws Exception {
        var revisions = mock(ConditionalReadRevisions.class);
        var permissions = mock(PermissionService.class);
        var taskPermission = mock(TaskPermission.class);
        var organization = mock(TaskOrganizationFacts.class);
        var allowed = new AtomicBoolean(true);
        when(revisions.snapshot()).thenReturn(Map.of("tasks", 1L, "notifications", 1L, "authorization", 1L));
        when(permissions.currentActor("Bearer valid")).thenReturn(new UserFact(1, Role.EMPLOYEE));
        when(organization.findPerson(2)).thenReturn(Optional.of(new TaskOrganizationFacts.Person(2, Role.EMPLOYEE, true, 1, null)));
        when(taskPermission.canViewPersonCalendar(1, 2)).thenAnswer(ignored -> allowed.get());
        var filter = new NotificationConditionalGetFilter();
        ReflectionTestUtils.setField(filter, "gate", new ConditionalReadGate(revisions, permissions, taskPermission, organization));
        var calls = new AtomicInteger();
        jakarta.servlet.FilterChain chain = (request, response) -> {
            calls.incrementAndGet();
            var http = (jakarta.servlet.http.HttpServletResponse) response;
            if (!allowed.get()) http.setStatus(403); else http.getWriter().write("{}");
        };
        var first = new MockHttpServletRequest("GET", "/api/tasks");
        first.addHeader("Authorization", "Bearer valid");
        first.addParameter("associatedUserId", "2");
        var firstResponse = new MockHttpServletResponse();
        filter.doFilter(first, firstResponse, chain);
        allowed.set(false);
        var second = new MockHttpServletRequest("GET", "/api/tasks");
        second.addHeader("Authorization", "Bearer valid");
        second.addHeader("If-None-Match", firstResponse.getHeader("ETag"));
        second.addParameter("associatedUserId", "2");
        var denied = new MockHttpServletResponse();
        filter.doFilter(second, denied, chain);
        assertEquals(403, denied.getStatus());
        assertNull(denied.getHeader("ETag"));
        assertEquals(2, calls.get());
    }

    @Test void stableHitSkipsEntireControllerChainAndAuthenticationStillRuns() throws Exception {
        var revisions = mock(ConditionalReadRevisions.class);
        var permissions = mock(PermissionService.class);
        var taskPermission = mock(TaskPermission.class);
        var organization = mock(TaskOrganizationFacts.class);
        when(revisions.snapshot()).thenReturn(Map.of("tasks", 1L, "notifications", 1L, "authorization", 1L));
        when(permissions.currentActor("Bearer valid")).thenReturn(new UserFact(1, Role.EMPLOYEE));
        when(permissions.currentActor("Bearer invalid")).thenThrow(new IllegalArgumentException("invalid"));
        var filter = new NotificationConditionalGetFilter();
        ReflectionTestUtils.setField(filter, "gate", new ConditionalReadGate(revisions, permissions, taskPermission, organization));
        var calls = new AtomicInteger();
        jakarta.servlet.FilterChain chain = (request, response) -> {
            calls.incrementAndGet();
            var http = (jakarta.servlet.http.HttpServletResponse) response;
            if ("Bearer invalid".equals(((jakarta.servlet.http.HttpServletRequest) request).getHeader("Authorization"))) {
                http.setStatus(401);
            } else {
                http.getWriter().write("{\"data\":[]}");
            }
        };
        var first = new MockHttpServletRequest("GET", "/api/tasks");
        first.addHeader("Authorization", "Bearer valid");
        var initialResponse = new MockHttpServletResponse();
        filter.doFilter(first, initialResponse, chain);
        String etag = initialResponse.getHeader("ETag");
        assertNotNull(etag);
        var second = new MockHttpServletRequest("GET", "/api/tasks");
        second.addHeader("Authorization", "Bearer valid");
        second.addHeader("If-None-Match", etag);
        var unchanged = new MockHttpServletResponse();
        filter.doFilter(second, unchanged, chain);
        assertEquals(304, unchanged.getStatus());
        assertEquals(1, calls.get());
        verify(permissions, times(2)).currentActor("Bearer valid");
        var invalid = new MockHttpServletRequest("GET", "/api/tasks");
        invalid.addHeader("Authorization", "Bearer invalid");
        invalid.addHeader("If-None-Match", etag);
        var denied = new MockHttpServletResponse();
        filter.doFilter(invalid, denied, chain);
        assertEquals(401, denied.getStatus());
        assertEquals(2, calls.get());
    }
}
