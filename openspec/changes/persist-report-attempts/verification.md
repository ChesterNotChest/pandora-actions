# Verification

## Static

- `ai_report_attempt` 对 `(holder_id, report_date)` 唯一。
- 开始写入新令牌；完成更新带令牌条件。
- `ai_report` 的 `source_digest` 与原文核验写入 SQL 保持不变。
- 没有新增手动生成、重试或用户写报告入口。

## Tests

待统一测试窗口运行后补充结果。
