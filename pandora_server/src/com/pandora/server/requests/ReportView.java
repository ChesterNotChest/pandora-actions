package com.pandora.server.requests;

import java.time.LocalDate;

public record ReportView(boolean present, Long id, long holderId, LocalDate date,
                         ReportContent content, String latestGenerationCode) { }
