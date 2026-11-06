# Tasks

## 1. 确认缺陷与后端原子创建

- [x] 1.1 记录缺陷证据：新建页无标签入口、`TaskCreateRequest` 无初始标签字段、`TaskService.create` 不写 `tag_target`；红测 `newTask_exposesExistingTagEntry` 先失败（`Found 0 widgets with key [<'task-create-tags'>]`）后转绿
- [x] 1.2 为 `TagRepository` 增加按 id 升序锁定的有效标签读取；`TaskInitialTagTest` 覆盖未知/停用标签整体拒绝，回归 `TaskServiceTest`、`TaskClosedLifecycleSqliteTest`
- [x] 1.3 扩展 `TaskCreateRequest`（保留旧构造器）与 `TaskService.create`：去重保序、校验 `initialTagIds`、同一事务写任务与有序 `TagTarget`、未选不写关系；`TaskInitialTagTest` 覆盖保序、去重、空列表、失败不伪成功
- [x] 1.4 补 `TASK_CREATE` 审计 `initialTagCount` 白名单并运行 `AuditDetailPolicyTest`、`TaskApiTest`；`TaskApiTest` 共 26 项通过
- [x] 1.5 编写 `TaskInitialTagMysqlTest` 与 `TaskInitialTagSqliteTest` 并运行；SQLite 事务回滚 1 项通过，MySQL 3 项按环境条件跳过，跳过原因记录于 `verification.md`，未宣称 MySQL 行锁通过

## 2. 契约与共享客户端

- [x] 2.1 通过 `TaskCloseContractTest` 从实际 Springdoc 导出契约；规范化结果与 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 完全一致且包含 `initialTagIds`
- [x] 2.2 用 `flutter pub get` + `dart run build_runner build` 重新生成客户端；内容差异只出现在 `TaskCreateRequest` 的两份生成文件，未手改生成物

## 3. 前端创建页与共享标签选择

- [x] 3.1 抽取出共享 `InitialTagSelector`（多选、颜色、移除、重试、提交中禁用）；`journal_initial_tags_test.dart` 4 项通过，日志页 key/文案保持不变
- [x] 3.2 `TaskDetailDraft` 增加默认空初始标签，`TaskDetailApiRepository.createTask` 只对创建请求发送 `initialTagIds`；API 测试确认编辑/重提不含该字段
- [x] 3.3 `FieldTaskCreatePage` 接入共享选择器，处理目录失败、提交中禁用、`initialTagIds` 字段错误与失败后保留已选标签；生产路由沿用现有依赖包中的标签目录
- [x] 3.4 新增 6 项 Widget 测试并通过：入口/选中效果、只选已有标签且无管理入口、目录失败可重试且无标签创建、创建失败保留选择、提交中禁用、单次创建携带标签；既有创建页 13 项通过
- [x] 3.5 任务 API 测试 17 项通过：创建只发送一次有序 `initialTagIds`、编辑/重提不含该字段、服务端字段错误映射到标签区

## 4. 集成验证与交付证据

- [x] 4.1 隔离副本后端定向测试 9 个类 93 项全部通过；MySQL 集成测试 3 项因环境跳过，原因已记录
- [x] 4.2 隔离副本前端 `flutter analyze` 无问题，6 个测试文件 57 项全部通过
- [x] 4.3 生成并人工查看创建页入口、标签选择弹窗与已选效果截图，复制到 `openspec/changes/fix-task-create-tags/assets/`
- [x] 4.4 `test-plan.md` 只做场景到测试映射，`verification.md` 只记录真实命令、通过/跳过数量与阻塞原因，二者分离
- [x] 4.5 运行 `openspec validate fix-task-create-tags --strict` 通过；确认未修改周日历重叠、Q1 颜色选择器和其他无关工作

## Workflow follow-up

- 用户截图审核通过前不提交；按用户要求本分支不 commit/push。
- 审核通过后再按项目规则提交并归档 OpenSpec 变更。
