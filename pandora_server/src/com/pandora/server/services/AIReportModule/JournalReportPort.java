package com.pandora.server.services.AIReportModule;


import com.pandora.server.requests.JournalSaveResult.GenerationResult;
import com.pandora.server.requests.JournalView;
import com.pandora.server.requests.JournalSaveResult;

/**
 * 日志原文独立事务提交后的软件投递接缝。
 *
 * <p>日志模块只把已提交原文交给报告模块投递后台任务，HTTP 不等待模型。
 * 它不是人工发布、审核或发布按钮的入口：报告由 AI 生成，系统自动调用，
 * 不存在发布者或持久化 publisher 字段。
 */
public interface JournalReportPort {
    GenerationResult submit(JournalView committedJournal);
}
