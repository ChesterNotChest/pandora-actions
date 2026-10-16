package com.pandora.server.requests;

public record JournalSaveResult(boolean saved, JournalView journal, GenerationResult generation) {
    public record GenerationResult(boolean success, int status, String code, ReportView report) { }
}
