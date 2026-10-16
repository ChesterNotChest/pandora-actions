package com.pandora.server.requests;

import java.time.LocalDate;

public record JournalView(long id, String content, long creatorId, LocalDate date) { }
