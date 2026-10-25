# Tasks

> 当前全部为未执行任务；复选框只表示实现任务完成，不表示测试已运行或通过。实现中如需修改已审 scenario、test locator、Assertion scope 或 Coverage note，必须先更新 test-plan 并重新取得独立 review，不能把测试改弱去迎合结果。实现完成后使用官方 `openspec-verify-change`，不创建 Anvil verify 产物。

## 1. 后端日志状态机与原子初始标签

- [ ] 1.1 拆分日志窗口：把 `JournalAccess`/`JournalWriter`/`TargetAccess` 的“可编辑”拆为今天更新与 D-1/D-2 缺失补写，禁止历史已有日志正文、引用和普通标签写入。验收：`backend--journal` / 日志补写窗口与仅当天编辑 / 今天新建或更新、补写昨天或前天、补写成功后再次提交、已有历史日志只读、窗口外与未来日期，以及 `backend--tag-target` / 标记写入遵循目标的完整编辑资格 / 查看不等于标记资格；跑 `pandora_server/mvnw.cmd -Dtest=JournalWritePolicyMysqlTest,AnnotationMysqlTest test`。
- [ ] 1.2 用现有用户生命周期行锁串行化同一人的日志写入，补唯一约束兜底、创建/更新分别跨日复核；历史并发后到必须 409 且不覆盖首份正文/引用/标签。验收：`backend--journal` / 补写创建的并发唯一与跨日复核 / 两个并发首次补写、新建期间跨日但仍在补写窗口、新建期间跨出补写窗口、更新期间跨日；跑 `JournalWriteConcurrencyMysqlTest,JournalCrossDayPolicyTest`。
- [ ] 1.3 为 `PUT /api/journals/daily` 增加可选 `initialTagIds`：仅创建时应用，校验既有有效标签、首次去重、同一事务写日志与有序标签关系，标签/日志失败整体回滚，报告只在提交成功后投递；已存在时非空入参 409，省略/空数组不清空既有标签，且不绕过日志创建权限。验收：`backend--journal` / 日志创建可原子设置初始标签 / 创建时带初始标签、无效初始标签整体回滚、更新传入初始标签、旧客户端不误清标签、并发补写不写标签覆盖、初始标签不绕过日志创建权限；跑 `JournalInitialTagMysqlTest,JournalWriteConcurrencyMysqlTest`。
- [ ] 1.4 更新日志写入 DTO/OpenAPI 并生成共享客户端，确认 `initialTagIds` 只出现在创建入口，更新请求不提供该字段；验收：契约导出无手写漂移，生成客户端可编译并通过契约检查（使用仓库既有 `scripts/export-openapi.sh`、`FLUTTER_BIN=... ./scripts/generate-clients.sh` 流程）。
- [ ] 1.5 固定日志错误族和评论/标签边界：D-1/D-2 已有编辑、并发、跨日窗口用稳定错误码；历史日志评论仍按查看权限开放，普通标签不可写。验收：`backend--journal` / 日志业务异常按统一错误族映射，以及 / 日志附属写入与评论边界；跑 `JournalErrorMappingApiTest,JournalReportBoundaryTest,AnnotationMysqlTest`。

## 2. 权限资源与目标任务过滤

- [ ] 2.1 在 `PermissionResource` 与迁移种子中加入只读 `audt`：管理员 `mng:view:audt`，创始/部门老总/团队长/员工 `stp:view:audt`，不配置写入口。验收：`backend--role-permission` / 操作审计资源只读且仅管理员可查看、资源后缀覆盖八类资源 / 后缀取值、既有后缀含义不变、审计后缀可解析；跑 `PermissionMatrixSeedTest` 及权限 API 测试。
- [ ] 2.2 为 `GET /api/tasks` 增加 `associatedUserId` 查询与目标人员有效 `task_user` 关联过滤，`count`/取页/排序/状态/日期同源；与 `associatedOnly=true` 互斥返回 400，无参数旧行为不变。验收：`backend--task` / 任务集合按目标人员有效关联过滤 / 上级查看目标人员的月任务、未关联的任务不混入、目标人员无任务、参数冲突、旧调用不变；跑 `TaskTargetPersonMysqlTest,TaskTargetPersonApiTest,TaskApiTest`。
- [ ] 2.3 新增人员级任务查看判断：本人目标允许；管理员 `mng` 任意他人目标放行；除本人外仅严格更低职位（由现有查看准则决定）放行，同级/更高他人 403。不得用单任务 `canView(taskId,creatorId)` 代替。验收：`backend--task` / 目标人员任务的人员级授权 / 本人目标允许、管理员读取他人目标、除本人外的同级或更高职位人员、目标不存在或停用；跑 `TaskTargetPersonApiTest,TaskTargetPersonMysqlTest`。
- [ ] 2.4 更新任务查询 OpenAPI 与共享客户端，补 `associatedUserId` 参数契约；验收：契约导出、生成客户端和现有任务列表契约测试无漂移。命令使用仓库既有 `scripts/export-openapi.sh`、`FLUTTER_BIN=... ./scripts/generate-clients.sh` 流程。
- [ ] 2.5 在实现测试日志中记录本人/下级/同级他人/更高他人/管理员五条授权分支及 `count/total` 一致性；不把测试结果写回 test-plan。验收：现有测试计划中目标人员任务场景全部映射到实际测试方法。

> 增强建议（非当前 tracked task，不阻塞当前计划）：可把管理员目标测试从“下属用户”扩展为下属/同级/更高表驱动。若更改 test-plan 的 locator 或 Assertion scope，必须先把计划更新并重新取得 Anvil review。

## 3. 系统操作审计与管理系统日志页

- [ ] 3.1 新增只追加 `business_audit_log` Flyway 迁移，含 `occurred_at`、actor id/姓名/职位快照、action_code、target/related type+id 与稳定索引；无编辑/删除入口。验收：迁移可重放，实体/仓储一表一文件，schema/target id 约束测试通过。
- [ ] 3.2 实现强类型 `AdminAuditRecorder`：从认证身份写入姓名/职位快照和已知 UTC 毫秒时间，审计与业务同事务，追加失败使业务回滚。验收：`backend--admin-audit-log` / 系统日志与业务变更同一事务且只追加 / 审计写入失败、审计不可编辑；跑 `AuditAtomicityMysqlTest,AuditTrailMysqlTest::actorSnapshotAndOccurredAtRemainHistorical`。
- [ ] 3.3 接入个人资料/本人密码、人员创建/修改/停用/密码重置、部门/团队创建/修改/停用及部门成员/团队成员增删、目标与目标首页配置动作；一次成功请求恰好一条并带正确目标/关联。验收：`backend--admin-audit-log` / 动作覆盖现有业务写接口 / 个人与组织写入；跑 `AuditTrailMysqlTest::profileOrganizationGoalActionsUseFixedCodes`。
- [ ] 3.4 接入任务创建/编辑/逻辑删除/审核/重提/终止/关联人替换/个人十大顺序、日志创建/更新/补写、标签及标签关系、评论动作；不把 journal 初始标签拆成额外事件，不保存正文/名单/标签名/评论内容。验收：同 Requirement 的 / 任务与个人偏好写入、日志写入、标签与评论写入；跑 `AuditTrailMysqlTest::taskAndPersonalPreferenceActions,journalActionsUseCreateUpdateBackfill,tagAndCommentActionsUseRelatedTargets`。
- [ ] 3.5 实现 `GET /api/audit-logs` 的 `audt` 权限、日期成对/最多 31 日、actorKeyword/action/targetType 过滤、稳定分页和关联字段响应；非管理员 403 且不泄露总数。验收：`backend--admin-audit-log` / 系统日志查询仅管理员可读并稳定分页、系统日志内容保持最小化 / 管理员按条件查询、非管理员查询、非法日期范围、默认范围、查询响应字段；跑 `AuditLogApiTest`。
- [ ] 3.6 新增管理端“系统日志”导航与 `/audit` 只读页面，显示时刻、操作者、动作、目标及 `related_type/related_id`，实现日期/人员/动作/目标筛选、分页、空/失败/拒绝态；不展示密码/token/身份证/电话/正文/请求体/差异，不提供编辑/删除/导出。验收：`frontend--admin-operation-audit` 全部 Requirement/Scenario，重点 / 展示关联目标、展示一条密码重置日志、列表无敏感载荷；跑 `admin_audit_page_test,admin_audit_controller_test,admin_audit_redaction_test,admin_nav_test`。
- [ ] 3.7 更新审计读取 OpenAPI 和共享客户端；验收：契约与生成客户端同步，后端 `AuditLogApiTest` 的响应字段与前端 DTO 一致。
- [ ] 3.8 补审计失败与脱敏回归：400 校验失败、业务 500、403/409、登录和 AI 重试不产生审计；审计追加失败与业务失败分开；历史姓名/职位快照和已知 UTC 时间可查询；管理页不显示敏感载荷。验收：`AuditTrailMysqlTest::validationAndBusiness500FailuresDoNotAppend,loginFailureAndAiRetryDoNotAppend`、`AuditRedactionTest` 和页面脱敏测试。

## 4. 正常合流后的日志前端、首页与展开页

> 前置：`origin/feat-find-my-man` 先合入 `dev`，保留本分支从当前最新 dev 开出的起点，只做正常 `dev -> 本分支 merge` 并解决冲突；不 rebase、不重建、不改历史。共享人员回调/marker/员工视图不在本组，见第 5 组。

- [x] 4.1 完成正常 merge 后核对远端 `frontend--field-journal` 的月历首页、选中日期、返回刷新、键盘/小屏/字号、不新增底部入口等现有交互仍在，记录冲突解决和基线测试结果；不得借编辑窗口改动删掉这些交互。
- [ ] 4.2 把前端窗口拆成 `isToday`/`canBackfill`，改造全文修改、补写确认与跨日、月历/历史/近三天摘要、保存按钮和初始标签表单；历史补写成功立即只读，首页摘要按今天/D-1/D-2 状态分支。验收：`frontend--field-journal` / 补写确认与成功后只读、补写与当天编辑的跨日规则、日志创建选择初始标签、月历首页与按日编辑分区、首页近三天摘要按日期状态打开；跑 `journal_backfill_policy_test,journal_cross_day_policy_test,journal_initial_tags_test,journal_calendar_policy_test`。
- [ ] 4.3 更新首页右下“今天的日志”和全屏展开页：只允许今天本人正文/普通标签编辑，历史或他人只读；保留四宫格、跨天刷新、展开返回、评论独立。验收：`frontend--field-home` 三个受影响 Requirement 及 `frontend--field-home-expanded` 两个受影响 Requirement；跑 `home_page_test,home_controller_test,home_density_test,home_expansion_test,home_expanded_navigation_test` 的对应场景。
- [ ] 4.4 核对日志首页月历选中状态、今天边框、日志填充、近三天摘要和“不新增底部入口”；验收：`frontend--field-journal` / 日志首页使用本人月历、不新增底部顶层入口、月历标记、窗口外空日期；跑 `journal_calendar_policy_test,field_shell_integration_test`。
- [ ] 4.5 跑第 4 组前端测试并记录结果到既有测试日志，不修改 test-plan 的 locator/Assertion scope，不把运行结果抄进 tasks 或 test-plan。

## 5. 合流与 owner 收口后的共享人员回调、marker 与员工视图

> 前置：第 4 组正常 merge 已完成；`shared-hierarchical-people-lookup`、`journal-month-calendar-and-fixed-tag-palette` 由目标 owner 完成 sync/archive，确认 `frontend--people-lookup` 与远端“日志首页使用本人月历”等 MODIFIED 头存在并重跑 strict。

- [x] 5.1 验证前置条件并记录：当前 dev fork 起点未改写，正常 merge 已完成，owner 两个 active change 已 sync/archive，未来头部存在，strict 仍 valid（两条依赖 INFO 消失或按实际说明）；未满足前不进入共享回调/员工视图接线。
- [ ] 5.2 在共享人员查找增加可选 `onPersonTap`（`openPeopleLookup` 透传）：无回调保持只读、无假按钮/无障碍文案；有回调只把 `LookupPerson` 交给宿主，不作为授权。验收：`frontend--people-lookup` / 共享人员层级查找 / 未提供人员点击回调、提供人员点击回调、回调不是授权范围；跑 `people_lookup_page_test`。
- [ ] 5.3 从远端日志首页抽取共享 `JournalDayMarker`，给共享月视图增加可选日期 decorator/log 动作：目标页有日志填充、今天边框、选中可辨，本人视图保持 butter/无 marker；无真实回调不渲染伪点击。验收：`frontend--field-person-calendar` / 日号日志标记可打开既有全文并按原资格、本人视图不变 / 有日志的日期、今天无日志、今天有日志、无日志回调、草稿不冒充日志、本人视图保持原样；跑 `person_calendar_marker_test,field_calendar_page_test`。
- [ ] 5.4 增加目标数据端口：日志月读取带目标 `creatorId`，任务读取带 `associatedUserId`；目标页面复用现有月/周/日控制器与视图，不复制任务布局；日志 200/任务 403 和反向单侧拒绝均整页丢弃。验收：`frontend--field-person-calendar` / 目标身份摘要与月份由服务端授权、目标视图复用现有月周日与任务布局 / 只有人员目录可见、日志成功而任务被拒、任务成功而日志被拒、目标员工的任务集合；跑 `person_calendar_permission_test,person_calendar_task_parity_test,journal_api_test,calendar_api_test`。
- [ ] 5.5 接目标视图路由与交互：月日期/任务条/`+n` 进周，周进日，周/日任务进既有详情；日志数字打开既有全文（本人今天保留原编辑资格，历史已有/非本人只读），overview 无直接编辑；补选中视觉、“回到本月”仅非本月、快速切换与空/失败/会话切换。验收：`frontend--field-person-calendar` 的入口、日志标记、完整查看路径、本人视图和状态 Requirements；跑 `person_calendar_flow_test,person_calendar_page_test,person_calendar_navigation_test,field_routes_test`。
- [ ] 5.6 跑第 5 组前端测试和契约检查，确认没有复制第二套任务布局、没有全局职位禁令、没有未审的 test-plan 变更；结果记录到现有日志。

## 6. 实现后验收

- [ ] 6.1 跑与改动相关的后端测试与 Flutter 测试（按第 1–5 组列出的类/文件），并跑静态分析/格式检查；所有失败先修复，不把执行结果写入 test-plan。
- [ ] 6.2 运行 `openspec validate --all --strict --no-interactive` 并执行官方 `openspec-verify-change`；不创建 Anvil `verify.md`，不伪造通过记录。
- [ ] 6.3 检查已审 proposal/specs/design/test-plan/review 未被实现顺手改写；若实现要求改变任何已审 scenario/test locator/Assertion scope/Coverage note，停止并先更新计划、重新 review。

## Workflow follow-up

- 实现与官方 verify 通过后，再按官方 sync/archive 流程处理；不把 sync/archive 当成当前任务。
- 官方 main-spec sync 成功后，按 `anvil-test-plan` 维护受影响 capability 的 `openspec/specs/<capability>/test-plan.md` sidecar；当前不写未来主规格 sidecar。
- 对方两个 active change 的 sync/archive 由目标 owner 负责，本分支不代为处理。
- 管理员目标测试的 peer/更高/表驱动增强属后续可选建议；若改变已审测试映射，必须先更新 test-plan 并重新 review。
