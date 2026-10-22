# 验证记录

日期：2026-10-22。分支：feat-now-i-can-see-tasks。

## 已通过

- `openspec validate edit-recent-journals --strict`。
- `git diff --check`。
- 归档同步后 `openspec validate --specs --strict`：49 份主规格全部通过。
- `dart analyze lib/field/features/journal test/field/journal test/api_field/journal_api_test.dart`：无问题。
- 日志前端完整回归：`flutter --no-version-check --suppress-analytics test --no-pub --concurrency=1 test/field/journal test/api_field/journal_api_test.dart`，144 项通过；其后新增四个场景，单独执行 journal_recent_edit_test.dart 共 6 项全部通过。
- 后端 `JournalRecentEditTest` 3 项、`PermissionEvaluatorTest` 6 项通过：三个可编辑自然日、身份日期不变、窗口外及未来拒绝、缺失与删除历史拒绝、取得锁后跨零点越界拒绝。
- 前端覆盖：本人昨日修改、引用保留、失败输入保留、报告部分成功、窗口外/未来/他人不显示入口、跨零点窗口过期不请求写入；API 验证 PUT 原 id、不提交日期归属、已保存报告失败的独立反馈。

## 环境限制与未验证项

- 全量 `mvn test -q` 已尝试：462 项，0 assertion failures、21 个错误、41 项跳过；错误源于 MySQL 数据库连接失败。Docker 引擎也未运行。
- 本次已同步 JournalMysqlTest 的近三天、越权和窗口边界事务回滚断言；定向运行时 JournalMysqlTest 8 项均因环境条件跳过，依赖 MySQL 的实际数据库事务、并发与 HTTP 集成验证尚未执行通过。
- Flutter 初次执行遇到本地编译器崩溃；结束残留进程后以单并发重跑成功。

## 决策

QUESTIONS.md 的 feat-now-i-can-see-tasks-1、feat-now-i-can-see-tasks-2 保留待答复；当前按包含今天的三个东八区自然日、只改已有有效日志实现。

## 归档说明

主规格同步后归档本变更；不对 CodeArts 发起外部写入，既有工作项标题仍是历史命名，实际合同以本地已同步规格为准。


## 后续 dev 集成（2026-10-22）

合入 dev 后保留可配置业务时区（默认 +08:00）、单正文及结构化任务引用，历史修改入口适配新正文，报告反馈遵循异步投递合同。原双段正文及同步报告的说明是首次实现时的历史记录。
