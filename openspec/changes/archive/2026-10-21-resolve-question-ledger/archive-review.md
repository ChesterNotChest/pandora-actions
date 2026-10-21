# resolve-question-ledger 归档复核（2026-10-21）

## 结论

**已归档** 到 `openspec/changes/archive/2026-10-21-resolve-question-ledger/`。schema 为 `spec-driven`，`.openspec.yaml` 声明 `skip_specs: true`，没有 delta spec。1.4、1.5、1.7、2.2 已按当前代码与既有证据收口；1.6 的 `V26__task_user_foreign_keys.sql` 已落地，主代理于 2026-10-21 亲自检查迁移 SQL、测试代码、交接记录和 Surefire 真实 3+5 全过报告后明确接受，1.6 已勾选，任务 10/10。

`design.md` 已回溯现行已落实合同与 V26 补齐，明确 Q-95 等旧开放边界已被后来决策覆盖；`openspec status` 为 planning complete，`design` 为 done。

## 已收口项

| 任务 | 当前证据 | 结论 |
|---|---|---|
| 1.4 导出契约、重生成客户端、接通页面适配器 | 2026-10-20 20:14 生成记录 `.cache/feat-task-dev-sync/contracts/generation-20261020-201321/logs/summary.json`：`pub get` 与两次 `build_runner` 退出 0、零漂移；提交 `a341eda` 同步生成物；当前两份契约快照 SHA256 同为 `3C41595033DEA82322CC0127653832C90096A21AA408BE01DB4827353948D413`；任务/首页/日历/个人十大适配器均调用生成客户端 | 完成 |
| 1.5 更新台账及引用，不清退未验证/待决事项 | 根 `QUESTIONS.md` 七类与合计均为 0，计数一致；Q-117 已由 `frontend--admin-personnel` 主规格承接；Q-feat-task-6 保留在 1.6，未被清退 | 完成 |
| 1.7 PR #22 合入后同步并核对实现 | PR #22 合并提交 `2f60707`；`04c2e27` 同步到 `feat-task`；任务审核见 `TaskReviewTest`/`TaskPermissionTest`，分阶段保存见 `task_detail_page_test.dart::部分成功如实说明内容已保存、关联人更新未完成`，组织负责人见 `DepartmentServiceTest`/`TeamServiceTest`/`OrganizationBusinessIntegrationTest`，离职清理见 `UserDepartureCascadeSqliteTest` | 完成 |
| 2.2 共享客户端生成、分析与受影响前端测试 | 生成证据同 1.4；21f1877 基线 `.cache/ai-report-item-expansion/.cache/flutter-analyze.log` 为 `No issues found!`，`full-flutter-test.log` 2,355 项通过，`dart-format-check.log` 479 files（0 changed） | 完成 |

## 1.6 已确认收口

- `V16__task.sql` 与 `V17__task_user.sql` 原本按“跨模块引用只存标识”不建外键；当前主规格 `backend--task-user` 仍要求“物理主外键和索引……由后续实现按逻辑约束落实”。
- 另一代理已新增 `V26__task_user_foreign_keys.sql`：先以临时表 CHECK 核查 `task_id`/`user_id` 两端孤立关系，失败即停止；再补 `fk_task_user_task`、`fk_task_user_user`，均为 `ON DELETE RESTRICT ON UPDATE RESTRICT`。未改写 V17/V25，未自动删除或改写存量行。
- 完成交接 `.cache/task-user-foreign-key-completion.md` 记录：`TaskUserForeignKeyMigrationMysqlTest` 实现前 3/3 失败、实现后 3/3 通过（合法旧行保留、两端孤立阻止迁移、非法引用/硬删被拒）；`TaskMergeCompositionMysqlTest` 5/5 通过；`compile` 成功。这是局部真实 MySQL 证据，不是全量后端、前端、远端 MySQL 或 CI。
- 新建的主测试台账 `openspec/specs/backend--task-user/test-plan.md` 只把“关联端不存在”标为部分覆盖，其余 46 个场景待复核；本复核不改该台账，也不把 1 行部分覆盖写成逐场景通过。
- 主代理已亲自检查 V26 迁移 SQL、测试代码、`.cache/task-user-foreign-key-completion.md`，并读取 Surefire 真实 3+5 全过报告，明确接受该增量；1.6 已勾选，本变更已归档。
- **证据分层**：V26 只有局部真实 MySQL `3+5` 与 `compile` 证据；21f1877 的 2,355 项 Flutter、3158b61 的 771 项后端是历史全量回归，不属于 V26 的验证，也不能由它们推断 46 个待复核场景。归档不把局部结果写成全量通过。

### 历史 verification 的时效

`verification.md` 中 2026-10-18/19 的“客户端生成失败、分析未通过”是当时快照，保留原样作为历史证据；当前 21f1877 的完整 Flutter 证据已经覆盖客户端生成与前端分析。其中“Q-feat-task-6 的物理外键差距保留为待修复”同样是当时快照，已由 V26 覆盖；历史文件不改写。V26 的局部证据另见完成交接，不能用旧全量或旧失败反推其状态。

## 旧 delta 与当前合同

本变更没有 delta 文件；其“当前合同”就是 `openspec/specs/backend--task-user/spec.md`（物理外键要求由 V26 落实）、`backend--task/spec.md`（服务层不生成悬空关联）及相关前端合同。没有用旧 proposal 覆盖新合同，也没有同步主规格。`backend--task-user/test-plan.md` 已由 V26 交接建立（1 行部分覆盖、其余待复核），本轮未改；不把任务勾选冒充逐场景覆盖。

## 归档结论

- 命令：`openspec archive resolve-question-ledger --skip-specs --yes`。
- 位置：`openspec/changes/archive/2026-10-21-resolve-question-ledger/`。
- 1.6 已勾选，任务 10/10；本复核随 change 一并归档。
- 归档只整理记录，不重跑测试；V26 局部 `3+5` 与历史 2,355/771 的边界按上文保留。
- `openspec validate resolve-question-ledger --strict` 已在归档前通过；归档后相对链接按新目录复核。

## 本轮改动

- `design.md`：新增最小设计，回溯当前已落实合同、Q-95 等旧边界与 V26 补齐。
- `tasks.md`：1.4、1.5、1.7、2.2 已勾选；1.6 经主代理确认后勾选；作者原文未删除。
- `archive-review.md`：本文件，记录确认收口与归档结论。
- 未改产品代码、测试、迁移、主规格、`backend--task-user/test-plan.md`、`backend--ai-report`/`frontend--field-ai` 台账、README 或 QUESTIONS。
