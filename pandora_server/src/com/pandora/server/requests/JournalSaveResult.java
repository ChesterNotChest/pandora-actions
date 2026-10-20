package com.pandora.server.requests;

public record JournalSaveResult(boolean saved, JournalView journal, GenerationResult generation) {
    /**
     * 原文保存后的报告生成状态。
     *
     * @param accepted 是否已成功投递后台任务；不代表生成完成
     * @param state    {@link #IN_PROGRESS} 或 {@link #FAILED}
     * @param code     队列拒绝等提交失败时的稳定错误码；已接收时为 null
     * @param report   异步入口不返回报告内容，读取接口负责最终报告
     */
    public record GenerationResult(boolean accepted, String state, String code, ReportView report) {
        public static final String IN_PROGRESS = "IN_PROGRESS";
        public static final String FAILED = "FAILED";
    }
}
