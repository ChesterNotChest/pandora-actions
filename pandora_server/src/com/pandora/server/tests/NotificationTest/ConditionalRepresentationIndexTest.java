package com.pandora.server.controller;

import java.time.Instant;
import java.util.Map;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ConditionalRepresentationIndexTest {
    @Test void isolatesQueriesAndSessionsAndExpiresAtBoundary() {
        var index = new ConditionalRepresentationIndex(2);
        var now = Instant.parse("2026-12-10T00:00:00Z");
        var first = new ConditionalRepresentationIndex.Key("session-a", "/api/tasks", "page=0");
        var page = new ConditionalRepresentationIndex.Key("session-a", "/api/tasks", "page=1");
        var other = new ConditionalRepresentationIndex.Key("session-b", "/api/tasks", "page=0");
        var revision = Map.of("tasks", 1L, "authorization", 2L);
        index.record(first, revision, revision, "\"x\"", now.plusSeconds(10), now);
        assertNotNull(index.find(first, revision, now));
        assertNull(index.find(page, revision, now));
        assertNull(index.find(other, revision, now));
        assertNull(index.find(first, revision, now.plusSeconds(10)));
    }

    @Test void rejectsConcurrentWritesAndEvictsLeastRecentlyUsed() {
        var index = new ConditionalRepresentationIndex(2);
        var now = Instant.EPOCH;
        var a = new ConditionalRepresentationIndex.Key("a", "/api/tasks", "");
        var b = new ConditionalRepresentationIndex.Key("b", "/api/tasks", "");
        var c = new ConditionalRepresentationIndex.Key("c", "/api/tasks", "");
        var v1 = Map.of("tasks", 1L);
        var v2 = Map.of("tasks", 2L);
        index.record(a, v1, v2, "\"stale\"", null, now);
        assertNull(index.find(a, v2, now));
        index.record(a, v1, v1, "\"a\"", null, now);
        index.record(b, v1, v1, "\"b\"", null, now);
        assertNotNull(index.find(a, v1, now));
        index.record(c, v1, v1, "\"c\"", null, now);
        assertNull(index.find(b, v1, now));
        assertNotNull(index.find(a, v1, now));
        assertNull(index.find(a, v2, now));
    }
}
