package com.pandora.server.controller;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;

/** Bounded metadata-only index. Callers must authenticate before consulting it. */
final class ConditionalRepresentationIndex {
    record Key(String sessionHash, String path, String normalizedQuery) {
        Key {
            Objects.requireNonNull(sessionHash);
            Objects.requireNonNull(path);
            Objects.requireNonNull(normalizedQuery);
        }
    }
    record Entry(Map<String, Long> revisions, String etag, Instant validUntil) {
        Entry {
            revisions = Map.copyOf(revisions);
            Objects.requireNonNull(etag);
        }
        boolean valid(Map<String, Long> current, Instant now) {
            return revisions.equals(current) && (validUntil == null || now.isBefore(validUntil));
        }
    }

    private final int capacity;
    private final LinkedHashMap<Key, Entry> entries = new LinkedHashMap<>(16, .75f, true);
    ConditionalRepresentationIndex(int capacity) {
        if (capacity <= 0) throw new IllegalArgumentException("capacity must be positive");
        this.capacity = capacity;
    }

    synchronized Entry find(Key key, Map<String, Long> revisions, Instant now) {
        Entry entry = entries.get(key);
        if (entry == null) return null;
        if (!entry.valid(revisions, now)) {
            entries.remove(key);
            return null;
        }
        return entry;
    }

    /** Do not register a body computed across a concurrent revision or time boundary. */
    synchronized void record(Key key, Map<String, Long> before, Map<String, Long> after,
                             String etag, Instant validUntil, Instant now) {
        if (!before.equals(after) || (validUntil != null && !now.isBefore(validUntil))) {
            entries.remove(key);
            return;
        }
        entries.put(key, new Entry(after, etag, validUntil));
        while (entries.size() > capacity) entries.remove(entries.keySet().iterator().next());
    }
}
