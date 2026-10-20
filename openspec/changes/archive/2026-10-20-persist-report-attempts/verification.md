# Verification

## Static

- `ai_report_attempt` 对 `(holder_id, report_date)` 唯一。
- 开始写入新令牌；完成更新带令牌条件。
- `ai_report` 的 `source_digest` 与原文核验写入 SQL 保持不变。
- 不新增任意手动生成或用户写报告入口；与 dev 合并后保留仅本人、当日最近失败可重试的入口，并使用数据库条件更新竞争重试令牌。

## Tests

2026-10-20，在合并最新 dev（`2f60707`）的 feat-task 工作树上完成验证：

- 后端 `clean verify`：81 个测试类、719 项测试全部通过，零失败、零错误、零跳过；MySQL 测试使用独立临时 MySQL 8.4 实例，未排除测试类。
- `ReportWriteMysqlTest` 包含真实并发重试：两个事务仅一个取得重试令牌，旧令牌不能覆盖新尝试。
- `ReportAttemptLogTest` 覆盖持久化尝试读取、失败重试资格与旧尝试晚到；相关日志与报告回归通过。
- `FeatTaskMigrationMysqlTest` 从 dev 的 V22 基线升级到 V24，验证已有业务数据保留及新表可写。分支原 V20/V21 顺延为 V23/V24，SQL 内容保持不变，避免与 dev 既有版本冲突。

后端测试结果留于本机 `.cache/feat-task-dev-sync/full-backend-20261020-175649/result.json`。本次验证没有调用外部模型，也未重新部署合并后的 feat-task。
