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
}
