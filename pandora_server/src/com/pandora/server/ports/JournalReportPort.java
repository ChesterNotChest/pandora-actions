package com.pandora.server.ports;

import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.ReportView;

/**
 * 日志原文保存成功后的软件触发接缝；由日志模块在原文事务提交后调用。
 *
 * <p>它不是人工发布、审核或发布按钮的入口：报告由 AI 生成，系统自动调用，
 * 不存在发布者或持久化 publisher 字段。
 */
public interface JournalReportPort {
    ReportView generate(JournalView committedJournal);
}
