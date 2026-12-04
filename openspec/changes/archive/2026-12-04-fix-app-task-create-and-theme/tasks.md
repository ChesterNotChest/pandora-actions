# Tasks

## 1. 新建任务入口资格与直接路由

- [x] 1.1 按 design D1 不新增枚举/解析器，入口直接复用 `TaskCreationContextRepository.loadCreationContext()` 与既有 `TaskCreationContext.ordinaryWithoutDepartment`；`FieldShell` 改为必需注入 `openTaskCreate` 回调（删除未注入回退并在测试补依赖），入口无部门显示原文且不导航，读取失败显示失败且不导航，读取中不判无部门、重复点击不重复读取，允许时携带已读上下文跳转。对应 test-plan：`frontend--field-task-detail` →「新建任务选择固定所属部门」→「无部门普通人员不能提交」「读取中与读取失败不当作无部门」。
- [x] 1.2 按 design D1 在 `field_app.dart` 内新增必要的路由门并接到 `/task/new`；直接路由复用同一 repo 与 `ordinaryWithoutDepartment`：无部门只显示原文和返回、不构建表单，失败可重试，允许时把上下文交给创建页；`FieldTaskCreatePage` 增加 `initialCreationContext` 以避免二次读取，并移除“进入创建页后点提交才提示无部门”的主路径。对应 test-plan：同一 Requirement →「无部门直接路由不显示表单」「读取中与读取失败不当作无部门」「普通创建人使用本人部门」。
- [x] 1.3 新增并运行 `pandora_actions/test/field/navigation/task_create_entry_gate_test.dart` 的入口/直接路由用例，断言原文、无导航、无 create、读取中/失败区分、上下文只读一次；删除或替换 `task_create_page_test.dart` 旧的“进入页面后点击创建提示无部门”用例。对应 test-plan：同一 Requirement 的入口与直接路由场景。
- [x] 1.4 保留创始人/管理员显式部门选择器、普通有部门人员只读部门与既有提交校验；运行 `task_create_page_test.dart`、`task_detail_page_test.dart`、`field_shell_integration_test.dart`、`field_return_to_source_test.dart`、`task_detail_api_test.dart` 相关用例，确认不发送负责人和旧归属字段；本 change 未改后端，不跑服务端全量。对应 test-plan：同一 Requirement →「普通创建人使用本人部门」「顶层创建人显式选择」「旧负责人或部门载荷拒绝」「不调用旧归属接口」。

## 2. 创建前客户候选与事务

- [x] 2.1 按 design D2 在 `CustomerTaskController/CustomerTaskOperations` 新增创建前候选入口，复用本人授权查询、关键词与分页逻辑；实现并运行 `test-plan.md` 所列 `CustomerTaskMysqlTest`/`CustomerTaskHttpTest` 候选测试。对应 test-plan：`backend--customer-task` →「创建任务前候选只取本人客户授权」→「创始人只得到本人关联客户」「普通创建人只得到本人关联客户」「无创建资格不返回候选」「分页、排序与关键词边界」「候选查询无写入」。测试定位以 test-plan 实际条目为准，不另造检查器。
- [x] 2.2 扩展 `TaskCreateRequest.customerIds` 及全部调用点，保持空/缺省、仅重复、混合重复的明确语义；在创建事务使用 `bindForNewTask`，与详情绑定共用锁后 `upsertRelation`，保持 design 指定锁序。实现并运行 `TaskCreateCustomerTransactionMysqlTest`。对应 test-plan：`backend--task` →「创建任务可原子写入客户关联」→「合法客户随创建一次写入」「空或缺省客户不建立关系」「仅重复标识去重后建立一条」「混合重复标识保序去重」。
- [x] 2.3 实现客户失权/缺失的 `customerIds` 字段错误，保持任务 edit 错误类别；补预检后撤销并发、整单回滚、创始人不扩大客户范围及不追加重审/通知的事务断言并运行。对应同一 Requirement →「任一客户无权时整单回滚」「任务 edit 失败不伪装成客户错误」「创始人也不扩大客户范围」「客户写入不触发重审或通知」。
- [x] 2.4 导出后端 OpenAPI 快照并按既有命令重生成客户端，同步创建和候选 API 适配；运行 test-plan 映射的生成契约/API 测试，核对可选 `customerIds` 与候选分页响应，不手改生成物。对应「创建任务可原子写入客户关联」→「合法客户随创建一次写入」及「创建任务前候选只取本人客户授权」→「分页、排序与关键词边界」。

## 3. APP 可选客户多选

- [x] 3.1 按 design D2 提取共享客户选择器，创建页增加可选多选区并保持详情既有单选；同步草稿、客户类型展示、移除、API 字段映射，运行 `task_create_page_test.dart` 及客户选择器映射测试。对应 test-plan：`frontend--field-task-detail` →「新建任务可选关联本人授权客户」→「空选择和零候选可创建」「只出现本人有效授权客户」「多选随创建一次提交」。
- [x] 3.2 补并运行客户失权保留全部草稿、候选失败可无客户创建、关键词边界与迟到分页测试；确认只发一次创建请求且不创建后补绑。对应同一 Requirement →「授权撤销整单失败并保留草稿」「候选读取失败仍可无客户创建」「候选搜索与分页边界」。

## 4. 共享明暗与个人页按钮

- [x] 4.1 按 design D3 交付 `core/theme` 的共享 store、`VisualBrightness`、controller 与 scope，保留原风格存储键、独立保存明暗并处理读取/保存失败；实现并运行 `visual_brightness_test.dart` 的映射用例。对应 test-plan：`standard--frontend-visual-style` →「两端明暗偏好可显式覆盖系统并独立保存」→「无显式偏好跟随系统」「显式白天与夜间持久保存」「风格与明暗互不覆盖」「明暗存储失败可重试」。
- [x] 4.2 将共享亮度接入 `main_field`、`FieldApp` 和开屏主题，保持路由、会话及业务控制器；实现并运行风格配置启动、无效配置和恢复用例。对应 test-plan：`standard--frontend-visual-style` →「员工端风格由程序统一配置」→「配置选择新旧风格」「无效配置明确失败」「本机偏好恢复」，以及「两端明暗偏好可显式覆盖系统并独立保存」→「明暗切换保留业务状态」。Web 页面部分由 C 的既有映射承接。
- [x] 4.3 将 `ProfileThemeSwitch` 改为两个 `Expanded` 内的共享按钮，按风格显式传 `cartoon`，提供状态文案、切换语义、独立忙态和重试；实现并运行 test-plan：`frontend--field-profile` →「我的页并排提供风格与明暗控制」→「并排按钮显示当前状态」「风格与明暗分别切换」「保存失败按偏好提示」「窄屏大字保留布局和业务状态」「保存期间不接受重复切换」所列测试，检查 320 宽与放大文字、不扩大常规按钮尺寸。
- [x] 4.4 运行映射的日志草稿/路由保留、重复点击和存储失败测试；确认风格与明暗切换均无业务请求。对应 test-plan：`standard--frontend-visual-style` →「员工端风格由程序统一配置」→「运行时切换保留业务状态」「我的页原地切换主题」「主题保存异常与重复操作」。

## 5. 任务详情移除所属部门显示

- [x] 5.1 按 design D1 第 6 条删除 `task_detail_body.dart` 名称卡中的“所属部门：<departmentId>”文本，保留视图模型和服务端可见性判断；更新 `task_detail_page_test.dart` 既有部门断言为 `findsNothing`，补“不出现裸部门 ID”断言并运行该文件相关用例。对应 test-plan：`frontend--field-task-detail` →「任务的可见属性」→「查看一个任务」。

## 6. 正式主规格与映射同步

- [x] 6.1 实施通过后，只对 `openspec/specs/frontend--field-task-detail/spec.md` 的「任务的可见属性」「新建任务选择固定所属部门」两条 Requirement 做与 delta 一致的定向更新，并同步该 capability 的 `test-plan.md` 映射；不运行会写入 customer 规格的全量 sync，不归档本 change。以 `openspec validate frontend--field-task-detail --type spec --strict` 验证。

## Workflow follow-up

- 实现后使用官方 verify；计划内容变化先重新审查。归档时同步主规格与 Anvil 映射，不把测试运行结果写入 test-plan。
