package com.pandora.server.requests;

import com.pandora.server.schema.Role;
import java.time.LocalDate;
import java.util.List;

public record ReportInput(long holderId, LocalDate date, Integer age, Role role, String mbti,
                          List<JournalView> journals) {
    public ReportInput { journals=List.copyOf(journals); }
    @Override public String toString() { return "ReportInput[redacted]"; }
}
