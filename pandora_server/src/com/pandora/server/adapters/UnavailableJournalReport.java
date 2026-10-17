package com.pandora.server.adapters;

import com.pandora.server.ports.JournalReportPort;
import com.pandora.server.requests.*;
import com.pandora.server.services.BusinessException;
import org.springframework.stereotype.Component;

@Component
public class UnavailableJournalReport implements JournalReportPort {
    public ReportView generate(JournalView committedJournal) {
        throw new BusinessException("AI_UPSTREAM_FAILED",502,"报告生成接口尚未接入");
    }
}
