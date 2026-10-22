package com.pandora.server.requests;

import java.time.LocalDate;

public record JournalView(long id, String content, long creatorId, LocalDate date,
                          java.util.List<TagView> tags) {
    public JournalView(long id, String content, long creatorId, LocalDate date) {
        this(id, content, creatorId, date, java.util.List.of());
    }
}
