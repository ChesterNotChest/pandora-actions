# 后端安全测试运行说明

本目录承载 `openspec/changes/archive/2026-12-20-add-security-tests/` 规划的安全测试运行入口、静态 SQL 审查清单、只读 SQL 扫描与脱敏报告。测试用例定义见 `openspec/changes/archive/2026-12-20-add-security-tests/Pandora后端安全测试方案.md`（AUTH/ACL/SQL/FILE 共 56 条）。

## 环境与隔离

- 使用本机隔离 MySQL 测试库（库名必须以 `pandora_test` 开头）、真实 Spring Boot `test` profile、合成账号/客户/任务/通知/文件和测试 OSS 替身；不连接生产或共享环境。
- `suite` 需显式设置 `PANDORA_MYSQL_TEST=true`，以及 `DB_HOST`、`DB_PORT`、`DB_NAME`/`TEST_DB_NAME`、`DB_USER`、`DB_PASSWORD`；测试结束清理自身拥有的合成记录。
- 报告与证据不保存真实口令、访问/刷新令牌、客户正文或未脱敏请求头。证据和日志放在 `security/evidence/`（运行器写入、按需清理），不提交敏感原始输出。

## 命令

```bash
bash security/run-security.sh --help
PANDORA_MYSQL_TEST=true bash security/run-security.sh suite
bash security/run-security.sh static
SECURITY_SQLMAP_USER=... SECURITY_SQLMAP_PASSWORD=... bash security/run-security.sh sqlmap
bash security/run-security.sh report
```

退出码约定：`0` 成功/无注入/无漂移；`1` 测试失败、可疑注入或静态清单缺项/漂移；`2` 用法错误、环境/工具缺失、目标非本机或阻塞。`sqlmap` 依赖外部只读扫描器，不可用时必须输出 blocked 摘要并按阻塞记录，不得记为通过。

## 产物

- `security/check_sql_review.py` 与 `security/sql-review.json`：SQL-01/02/03 静态审查清单及确定性校验（按方法完整参数签名、字段类型、必需/禁止 token 和权威条目集合）。
- `security/run_sqlmap_readonly.py`：SQL-09 只读扫描封装，先登录换内存令牌并发现可见目标，再按固定清单调用 sqlmap，输出 `summary.json`/`summary.md` 与脱敏日志（`security/evidence/sqlmap/sqlmap-*.txt`，不落盘原始 sqlmap 输出目录/令牌）。
- `security/security-report.md`：`report` 生成的 56 条用例逐项执行状态、证据位置、失败/复测与阻塞说明。
