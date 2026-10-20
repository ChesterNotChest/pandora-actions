# Verification

2026-10-20，将 dev `2f60707f3bcbe5af9a1dca5a36842bded198a3cd` 合入 feat-task `0e2efdbc88702bea8ec70f2e18c411f088ff9038`，保留双方提交历史。冲突按 dev 当前业务规则解决，保留分支的列表摘要投影、数据库过滤分页及报告尝试持久化实现。

## 合并边界

- 任务内容与关联人分别提交，沿用 dev 的创建者限制、审核规则与部分保存结果；不恢复旧的内容和关联人原子编辑接口。
- 保留部门锁等待后的团队授权刷新及任务重提行锁修复。
- 原分支 V20/V21 迁移顺延为 V23/V24，SQL 内容不变；dev 已发布迁移保持不变。迁移回归从 V22 升至 V24，已有用户、任务和报告保留。
- QUESTIONS.md 保留 feat-task 原有未决内容，不根据实现推定新决定。

## 验证结果

| 检查 | 结果 |
| --- | --- |
| 后端 `clean verify`，含真实 MySQL | 81 个测试类，719 项通过，失败/错误/跳过均为 0 |
| 团队权限并发、任务并发重提、迁移升级 | 对应 MySQL 回归全部通过 |
| 报告并发重试 | 单个重试赢家，旧令牌不可覆盖新状态 |
| Flutter `analyze --no-pub` | 无问题 |
| Flutter 全套 `test --no-pub --reporter expanded` | 2309 项通过，失败/跳过均为 0 |
| OpenAPI | 实际服务端导出，45 条路径；两份快照相同，打包后的生产 Jar 导出再次比对一致 |
| Dart 客户端 | 实际 build_runner 连续生成两次，7 个生成文件零漂移，pubspec.lock 不变 |

本机证据位于 `.cache/feat-task-dev-sync/`：后端 `full-backend-20261020-175649/result.json`、前端 `r2/frontend/test-counts.json`、生产契约 `r2/production-contract/result.json`。旧失败运行不作为通过依据。

本次为分支同步验证，未重新构建 APK 或部署 feat-task，未进行浏览器或真机端到端验收。
