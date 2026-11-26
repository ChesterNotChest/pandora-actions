package com.pandora.server.services;

import com.pandora.server.requests.AIReportDtos.ReportReadResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.ReportView;
import com.pandora.server.services.AIReportModule.InsightOperations;
import com.pandora.server.services.PermissionEvaluator.UserFact;
import com.pandora.server.services.ReportAttemptService.Ticket;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;

/** 报告生成事务入口；读取维持原有窄事务与连接使用方式。 */
@Service
public class InsightService {
    private final InsightOperations operations;

    public InsightService(InsightOperations operations) {
        this.operations = operations;
    }

    @Transactional
    public ReportView generate(JournalView committedJournal) {
        return operations.generate(committedJournal);
    }

    @Transactional
    public ReportView generate(JournalView committedJournal, Ticket ticket) {
        return operations.generate(committedJournal, ticket);
    }

    public ReportReadResult read(UserFact actor, Long holderId, LocalDate date) {
        return operations.read(actor, holderId, date);
    }
}
