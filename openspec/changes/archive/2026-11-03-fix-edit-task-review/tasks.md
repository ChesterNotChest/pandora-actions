# Tasks

## 1. 审计与计划

- [x] 1.1 逐条审计 d7a9d4fc 报告：前端多标签旧状态合同、`backend--task-user` 边界旧句、`backend--task` 业务异常表、待关闭限制、并发删除与既有测试映射。
- [x] 1.2 按审计结果修订 proposal/design/delta/test-plan，并重新取得独立 review；`review.md` 当前 verdict 为 `VERDICT: APPROVE`。
- [x] 1.3 保留原有 45 个 delta scenario 的完整映射；新增待关闭标签、业务异常、并发删除/审核等场景均有 test-plan 条目，缺口明确标 `[ ]`。

## 2. 测试与验证

- [x] 2.1 扩展 `TaskEditReviewMysqlTest`：标签关系持久化/原样重放、待关闭任务标签拒绝、免审创建者标签编辑、关联人/标签不改写任务内容；`mvnw test-compile` 通过。
- [x] 2.2 扩展 `task_detail_page_test.dart` 与测试替身：仅改关联人保存返回待审核/进行中时按服务端状态提示；`dart analyze` 通过。Flutter 测试因 Windows Developer Mode/插件符号链接阻塞，已记录为执行缺口。
- [x] 2.3 运行后端非 MySQL 定向测试：`TaskServiceTest`、`TaskReviewTest`、`TaskCloseReviewTest`、`TaskClosedLifecycleTest`、`TaskInitialTagTest`、`TaskUserServiceTest`、`TaskApiTest`、`TaskUserApiTest`，退出码 0。
- [x] 2.4 尝试 `TaskEditReviewMysqlTest`：本地 Windows JDBC 无法连接 WSL/Docker MySQL，记录为未执行；新增 MySQL 用例仅完成编译，未冒充通过。
- [x] 2.5 运行 `openspec validate fix-edit-task-review --strict`、`openspec validate --specs --strict`、`openspec validate --all --strict`，最终 70/70 通过。

## 3. 主规格与 Sidecar

- [x] 3.1 按官方 sync 流程合并 4 个 capability 的主规格；修正 `backend--task-user` 的“边界与依赖”旧句，并清除“关键内容变更/状态不变”等旧表述。
- [x] 3.2 按 `anvil-test-plan` 更新 `backend--task`、`backend--task-user`、`backend--tag-target`、`frontend--field-task-detail` 的主规格 test-plan sidecar。
- [x] 3.3 机械补齐 `add-task-close-review` 与 `fix-task-create-tags` 两个活跃 delta 中缺失的新场景，仅用于保持 `openspec validate --all` 通过，未改变其行为意图。
- [x] 3.4 写入 `verification.md`，记录通过项、未执行项、视觉验证缺口和剩余 `[ ]` 映射。

## Workflow follow-up

- 使用官方 `openspec archive` 归档本 change；归档后更新 `openspec/changes/README.md`。
- 归档后提交所有本轮修改（主规格、sidecar、测试、change 归档），**不 push**。
- `openspec/changes/add-task-close-review` 仍是独立活跃 change（7/8），未由本 change 归档；其维护者需决定后续截图审核与 `--skip-specs` 归档。
- `fix-task-create-tags` 的 delta 已补齐新场景并通过校验；未改动其行为意图。
- test-plan 中仍标 `[ ]` 的测试与 `verification.md` 的 MySQL/Flutter 执行缺口保留为后续工作，不在归档时伪造完成。
