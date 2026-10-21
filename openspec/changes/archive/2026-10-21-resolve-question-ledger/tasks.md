**2026-10-21 归档复核**：1.4、1.5、1.7、2.2 已按当前代码与既有证据收口；1.6 的 V26 已由主代理检查迁移 SQL、测试代码、交接记录和 Surefire 真实 3+5 全过报告后确认接受。逐项证据见 [archive-review.md](archive-review.md)。本变更已归档。

## 1. 实现与规格

- [x] 1.1 对照现行需求审查台账，确定用户授权的既定需求范围。
- [x] 1.2 记录 Q-108、Q-111、Q-112 的兼容性工程约定。
- [x] 1.3 完成任务、组织、报告三个并行变更并核查共享边界。
- [x] 1.4 导出完整契约、重新生成共享客户端并接通受影响页面适配器。—— 2026-10-20 20:14 的生成记录（`generation-20261020-201321/logs/summary.json`）显示真实链路两次 `build_runner` 退出 0、零漂移，提交 `a341eda` 同步生成物；当前两份契约快照 SHA256 同为 `3C41595033DEA82322CC0127653832C90096A21AA408BE01DB4827353948D413`，任务/首页/日历/个人十大适配器均调用生成客户端。页面与适配器回归由 21f1877 全量 2,355 项测试承载。
- [x] 1.5 更新台账及引用，不清退尚未验证或待决事项。—— 根 `QUESTIONS.md` 当前七类与合计均为 0，计数与条目数一致；Q-117 已由 `frontend--admin-personnel` 主规格「留空年龄保持 Q-117 语义」承接。Q-feat-task-6 未被当作已解决清退，保留在 1.6。
- [x] 1.6 落实既有 `backend--task-user` 物理外键要求（原 Q-feat-task-6）：先核查孤立关系，再以新增迁移补齐任务、用户两端约束；不改写已执行迁移，不自动删除存量数据。
  - **2026-10-21 主代理确认收口**：V16/V17 原本按「跨模块引用只存标识」不建外键；另一代理已新增 `V26__task_user_foreign_keys.sql`，先以临时表 CHECK 核查两端孤立关系，再补 `fk_task_user_task`、`fk_task_user_user`（RESTRICT），不改写历史迁移、不自动清理存量。完成交接 `.cache/task-user-foreign-key-completion.md` 记录：`TaskUserForeignKeyMigrationMysqlTest` 实现前 3/3 失败、实现后 3/3 通过；`TaskMergeCompositionMysqlTest` 5/5 通过；`compile` 成功。主代理已亲自检查迁移 SQL、测试代码、交接记录并读取 Surefire 真实 3+5 全过报告，明确接受该增量；1.6 勾选并归档。局部 MySQL 证据与 21f1877/3158b61 的历史全量结果分开保留。
- [x] 1.7 待 PR #22 的已确认规则与实现审查合入 `dev` 后，再同步到 `feat-task`；核对任务审核、内容与关联人分阶段保存、组织负责人及离职清理等实现，不因已答复问题清退而标为已完成。—— PR #22 已由 `2f60707` 合入 dev，`04c2e27` 同步到 feat-task；任务审核见 `TaskReviewTest`/`TaskPermissionTest`，分阶段保存见 `task_detail_page_test.dart::部分成功如实说明内容已保存、关联人更新未完成`，组织负责人见 `DepartmentServiceTest`/`TeamServiceTest`/`OrganizationBusinessIntegrationTest`，离职清理见 `UserDepartureCascadeSqliteTest`；均在 771 项后端与 2,355 项前端全量中通过。

## 2. 验证

- [x] 2.1 全量后端及真实 MySQL 并发/重启验证。
- [x] 2.2 共享客户端生成、分析与受影响前端测试。—— 生成证据同 1.4；21f1877 基线 `flutter analyze` 为 `No issues found!`，全量 `flutter test` 2,355 项通过，`dart format` 479 files（0 changed）。证据：`.cache/ai-report-item-expansion/.cache/flutter-analyze.log`、`full-flutter-test.log`、`dart-format-check.log`。
- [x] 2.3 规格验证、契约漂移及 Git 差异检查（客户端生成结果仍单列于 2.2）。
