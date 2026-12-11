package com.pandora.server.tests.NotificationTest;

import com.pandora.server.controller.NotificationConditionalGetFilter;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import static org.junit.jupiter.api.Assertions.*;

class ConditionalGetFilterTest {
    private final NotificationConditionalGetFilter filter = new NotificationConditionalGetFilter();

    private MockHttpServletResponse call(String path, String condition, int status) throws Exception {
        var request = new MockHttpServletRequest("GET", path);
        if (condition != null) request.addHeader("If-None-Match", condition);
        var response = new MockHttpServletResponse();
        filter.doFilter(request, response, (req, res) -> {
            var http = (jakarta.servlet.http.HttpServletResponse) res;
            http.setStatus(status);
            http.getWriter().write("{\"value\":1}");
        });
        return response;
    }

    @Test void taskAndNotificationRevalidateOnlySuccessfulBodies() throws Exception {
        for (String path : new String[]{"/api/tasks", "/api/notifications"}) {
            var first = call(path, null, 200);
            String etag = first.getHeader("ETag");
            assertNotNull(etag);
            assertEquals("private, no-cache", first.getHeader("Cache-Control"));
            var unchanged = call(path, "W/" + etag, 200);
            assertEquals(304, unchanged.getStatus());
            assertEquals("", unchanged.getContentAsString());
            assertNull(unchanged.getHeader("Content-Length"));
            var denied = call(path, "*", 403);
            assertEquals(403, denied.getStatus());
            assertNull(denied.getHeader("ETag"));
        }
    }

    @Test void largeConditionAndOtherEndpointsRemainOrdinaryReads() throws Exception {
        var oversized = call("/api/tasks", "x".repeat(8193), 200);
        assertEquals(200, oversized.getStatus());
        assertFalse(oversized.getContentAsString().isEmpty());
        var unrelated = call("/api/notifications/unread-count", "*", 200);
        assertEquals(200, unrelated.getStatus());
        assertNull(unrelated.getHeader("ETag"));
    }

    @Test void 认证失败不生成ETag不返回304() throws Exception {
        for (String path : new String[]{"/api/tasks", "/api/notifications"}) {
            for (int status : new int[]{401, 403}) {
                var plain = call(path, null, status);
                var conditional = call(path, "\"prior\"", status);
                assertEquals(status, conditional.getStatus());
                assertNull(conditional.getHeader("ETag"));
                assertEquals(plain.getContentAsString(), conditional.getContentAsString());
                assertFalse(conditional.getContentAsString().isEmpty());
            }
        }
    }

    @Test void differentQueriesOnlyRevalidateIdenticalRepresentations() throws Exception {
        var initialRequest = new MockHttpServletRequest("GET", "/api/tasks");
        initialRequest.addParameter("page", "0");
        var initial = new MockHttpServletResponse();
        filter.doFilter(initialRequest, initial, (req, res) -> res.getWriter().write("{\"items\":[1]}"));
        String etag = initial.getHeader("ETag");
        assertNotNull(etag);

        var sameRequest = new MockHttpServletRequest("GET", "/api/tasks");
        sameRequest.addParameter("page", "1");
        sameRequest.addHeader("If-None-Match", etag);
        var same = new MockHttpServletResponse();
        filter.doFilter(sameRequest, same, (req, res) -> res.getWriter().write("{\"items\":[1]}"));
        assertEquals(304, same.getStatus());
        assertEquals(etag, same.getHeader("ETag"));
        assertEquals("", same.getContentAsString());
        assertNull(same.getHeader("Content-Length"));

        var changedRequest = new MockHttpServletRequest("GET", "/api/tasks");
        changedRequest.addParameter("page", "1");
        changedRequest.addHeader("If-None-Match", etag);
        var changed = new MockHttpServletResponse();
        filter.doFilter(changedRequest, changed, (req, res) -> res.getWriter().write("{\"items\":[2]}"));
        assertEquals(200, changed.getStatus());
        assertNotEquals(etag, changed.getHeader("ETag"));
        assertEquals("{\"items\":[2]}", changed.getContentAsString());
    }
}
