package com.pandora.server.ports;

import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.ReportView;

/** 仅在原文事务提交后调用；报告模块负责自身实现。 */
public interface JournalReportPort {
    ReportView generate(JournalView committedJournal);
}
