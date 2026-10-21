package com.pandora.server.requests;

import java.time.LocalDate;

public record JournalDayCount(LocalDate date, long count) { }
