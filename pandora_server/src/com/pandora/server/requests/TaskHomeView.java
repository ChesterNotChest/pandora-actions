package com.pandora.server.requests;

import java.util.List;

public record TaskHomeView(long revision, List<Entry> entries) {
    public TaskHomeView { entries = List.copyOf(entries); }
    public record Entry(int position, boolean displayed, TaskSummaryResponse task) {}
}
