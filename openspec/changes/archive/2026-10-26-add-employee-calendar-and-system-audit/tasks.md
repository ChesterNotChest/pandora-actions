# Tasks

> 复选框只表示实现任务完成，不表示测试已运行或通过；测试映射确认见 test-plan，不以运行结果回填。实现中如需修改已审 scenario、test locator、Assertion scope 或 Coverage note，必须先更新 test-plan 并重新取得独立 review，不能把测试改弱去迎合结果。实现完成后使用官方 `openspec-verify-change`，不创建 Anvil verify 产物。

## 1. 后端日志状态机与原子初始标签

- [x] 1.1 拆分日志窗口：把 `JournalAccess`/`JournalWriter`/`TargetAccess` 的“可编辑”拆为今天更新与 D-1/D-2 缺失补写，禁止历史已有日志正文、引用和普通标签写入。验收：`backend--journal` / 日志补写窗口与仅当天编辑 / 今天新建或更新、补写昨天或前天、补写成功后再次提交、已有历史日志只读、窗口外与未来日期，以及 `backend--tag-target` / 标记写入遵循目标的完整编辑资格 / 查看不等于标记资格；跑 `pandora_server/mvnw.cmd -Dtest=JournalWritePolicyMysqlTest,AnnotationMysqlTest test`。
- [x] 1.2 用现有用户生命周期行锁串行化同一人的日志写入，补唯一约束兜底、创建/更新分别跨日复核；历史并发后到必须 409 且不覆盖首份正文/引用/标签。验收：`backend--journal` / 补写创建的并发唯一与跨日复核 / 两个并发首次补写、新建期间跨日但仍在补写窗口、新建期间跨出补写窗口、更新期间跨日；跑 `JournalWriteConcurrencyMysqlTest,JournalCrossDayPolicyTest`。
- [x] 1.3 为 `PUT /api/journals/daily` 增加可选 `initialTagIds`：仅创建时应用，校验既有有效标签、首次去重、同一事务写日志与有序标签关系，标签/日志失败整体回滚，报告只在提交成功后投递；已存在时非空入参 409，省略/空数组不清空既有标签，且不绕过日志创建权限。验收：`backend--journal` / 日志创建可原子设置初始标签 / 创建时带初始标签、无效初始标签整体回滚、更新传入初始标签、旧客户端不误清标签、并发补写不写标签覆盖、初始标签不绕过日志创建权限；跑 `JournalInitialTagMysqlTest,JournalWriteConcurrencyMysqlTest`。
- [x] 1.4 更新日志写入 DTO/OpenAPI 并生成共享客户端，确认 `initialTagIds` 只出现在创建入口，更新请求不提供该字段；验收：契约导出无手写漂移，生成客户端可编译并通过契约检查（使用仓库既有 `scripts/export-openapi.sh`、`FLUTTER_BIN=... ./scripts/generate-clients.sh` 流程）。
- [x] 1.5 固定日志错误族和评论/标签边界：D-1/D-2 已有编辑、并发、跨日窗口用稳定错误码；历史日志评论仍按查看权限开放，普通标签不可写。验收：`backend--journal` / 日志业务异常按统一错误族映射，以及 / 日志附属写入与评论边界；跑 `JournalErrorMappingApiTest,JournalReportBoundaryTest,AnnotationMysqlTest`。

## 2. 权限资源与目标任务过滤

- [x] 2.1 在 `PermissionResource` 与迁移种子中加入只读 `audt`：管理员 `mng:view:audt`，创始/部门老总/团队长/员工 `stp:view:audt`，不配置写入口。验收：`backend--role-permission` / 操作审计资源只读且仅管理员可查看、资源后缀覆盖八类资源 / 后缀取值、既有后缀含义不变、审计后缀可解析；跑 `PermissionMatrixSeedTest` 及权限 API 测试。
- [x] 2.2 为 `GET /api/tasks` 增加 `associatedUserId` 查询与目标人员有效 `task_user` 关联过滤，`count`/取页/排序/状态/日期同源；与 `associatedOnly=true` 互斥返回 400，无参数旧行为不变。验收：`backend--task` / 任务集合按目标人员有效关联过滤 / 上级查看目标人员的月任务、未关联的任务不混入、目标人员无任务、参数冲突、旧调用不变；跑 `TaskTargetPersonMysqlTest,TaskTargetPersonApiTest,TaskApiTest`。
- [x] 2.3 新增人员级任务查看判断：本人目标允许；管理员 `mng` 任意他人目标放行；除本人外仅严格更低职位（由现有查看准则决定）放行，同级/更高他人 403。不得用单任务 `canView(taskId,creatorId)` 代替。验收：`backend--task` / 目标人员任务的人员级授权 / 本人目标允许、管理员读取他人目标、除本人外的同级或更高职位人员、目标不存在或停用；跑 `TaskTargetPersonApiTest,TaskTargetPersonMysqlTest`。
- [x] 2.4 更新任务查询 OpenAPI 与共享客户端，补 `associatedUserId` 参数契约；验收：契约导出、生成客户端和现有任务列表契约测试无漂移。命令使用仓库既有 `scripts/export-openapi.sh`、`FLUTTER_BIN=... ./scripts/generate-clients.sh` 流程。
- [x] 2.5 在实现测试日志中记录本人/下级/同级他人/更高他人/管理员五条授权分支及 `count/total` 一致性；不把测试结果写回 test-plan。验收：现有测试计划中目标人员任务场景全部映射到实际测试方法。

> 增强建议（非当前 tracked task，不阻塞当前计划）：可把管理员目标测试从“下属用户”扩展为下属/同级/更高表驱动。若更改 test-plan 的 locator 或 Assertion scope，必须先把计划更新并重新取得 Anvil review。

## 3. 系统操作审计与管理系统日志页

- [x] 3.1 新增/扩充只追加 `business_audit_log` Flyway 迁移：`occurred_at`、actor 快照、action_code、target/related、`success/error_code/error_reason/details/details_truncated`；创建失败 target_id 可空，稳定索引；无编辑/删除入口。验收：迁移可重放，schema/target id 约束测试通过。
- [x] 3.2 实现强类型 `AdminAuditRecorder` 成功/失败双入口：成功同事务、追加失败使业务回滚；失败在原业务回滚后 `REQUIRES_NEW` 写入，失败审计自身失败不覆盖原 400/403/409/500；一次请求一个终态；actor 快照/UTC 毫秒保持。验收：`backend--admin-audit-log` / 系统日志记录成功与失败、成功同事务/失败独立事务 / 审计写入失败、失败记录独立事务、失败审计不可用不覆盖原错误、一次请求一个终态；跑 `AuditAtomicityMysqlTest,AuditFailureMysqlTest`。
- [x] 3.3 接入个人资料/本人密码、人员创建/修改/停用/密码重置、部门/团队及成员增删、目标与目标首页配置动作；成功/失败共用固定动作码，详情走统一 builder/白名单。验收：`backend--admin-audit-log` / 动作覆盖现有业务写接口 / 个人与组织写入、权限拒绝校验冲突与服务错误均产生失败动作；跑 `AuditTrailMysqlTest,AuditFailureMysqlTest,AuditDetailsMysqlTest`。
- [x] 3.4 接入任务创建/编辑/逻辑删除/审核/重提/终止/关联人替换/个人十大顺序、日志创建/更新/补写、标签及标签关系、评论动作；详情只保存有界标题/状态/计数/摘要，不保存完整名单/正文；初始标签不拆事件。验收：同 Requirement 的 / 任务与个人偏好写入、日志写入、标签与评论写入；跑 `AuditTrailMysqlTest,AuditDetailsMysqlTest,AuditRedactionTest`。
- [x] 3.5 实现 `GET /api/audit-logs`：`audt` 权限、日期成对/最多 31 日、actorKeyword/action/targetType/`success` 过滤、稳定分页；响应含稳定 id/result/error/details，无 ratePercent；非管理员 403 不泄露总数。验收：`backend--admin-audit-log` / 系统日志查询仅管理员可读并稳定分页、内容包含结构化详情且保持安全 / 管理员按条件查询、按结果筛选、响应包含稳定记录 id 与结果、非管理员查询、非法日期范围、默认范围、查询响应字段；跑 `AuditLogApiTest,AuditStatsApiTest`。
- [x] 3.6 管理端“系统日志”页面：结果列/结果筛选、失败原因、动作图标/语义色、行展开/抽屉结构化详情、脱敏复制、20/50/100 与紧凑筛选；不展示前后差异/原始载荷/完整长正文，不提供编辑/删除/导出。验收：`frontend--admin-operation-audit` / 筛选分页、列表结果与安全详情各 Scenario；跑 `admin_audit_page_test,admin_audit_controller_test,admin_audit_detail_test,admin_audit_redaction_test`。
- [x] 3.7 更新审计读取 OpenAPI 和共享客户端（id/result/error/details/success 过滤）；验收：契约与生成客户端同步，后端响应字段与前端 DTO 一致。
- [x] 3.8 补审计失败/脱敏回归：已认证 403/400/409/500 失败落库、独立事务、原错误保留；未认证/登录/AI 不落库；成功/失败共用动作；详情有效且无敏感字段；旧“失败不落库/禁展开”测试必须改写。验收：`backend--admin-audit-log` 失败与内容安全 Scenario；跑 `AuditFailureMysqlTest,AuditDetailsMysqlTest,AuditRedactionTest`。
- [x] 3.9 实现 `GET /api/audit-logs/stats`：管理员 `audt`；最近 52 周 364 个业务日（周一起、含本周）；SQL 按 `BusinessTime` 业务日聚合成功/失败；total/succeeded/failed 由 daily 求和同源；days 升序、空日归零、future 标记、窗口半开；列表筛选/分页不影响；空返回全零、失败不伪装空。验收：`backend--admin-audit-log` / 最近52周聚合统计各 Scenario；跑 `AuditStatsMysqlTest,AuditStatsApiTest,AuditLogApiTest::statsRequiresAdminAndHidesTotals`。
- [x] 3.10 Web 管理端热力图：筛选/列表上方 52 列×7 行，周一含本周、月份/周一三五标签、未来不渲染；空灰/成功绿四级/失败红四级/混合斜线，图例/tooltip/读屏；墙汇总与列表筛选总数分开；宽屏并排、窄 Web 横向滚动；加载/全零/失败重试/403 无权限，不静默绿墙；无 APP 入口。验收：`frontend--admin-operation-audit` / 最近52周热力图、加载失败权限状态各 Scenario；跑 `admin_audit_stats_test`。

## 4. 正常合流后的日志前端、首页与展开页

> 前置：`origin/feat-find-my-man` 先合入 `dev`，保留本分支从当前最新 dev 开出的起点，只做正常 `dev -> 本分支 merge` 并解决冲突；不 rebase、不重建、不改历史。共享人员回调/marker/员工视图不在本组，见第 5 组。

- [x] 4.1 完成正常 merge 后核对远端 `frontend--field-journal` 的月历首页、选中日期、返回刷新、键盘/小屏/字号、不新增底部入口等现有交互仍在，记录冲突解决和基线测试结果；不得借编辑窗口改动删掉这些交互。
- [x] 4.2 把前端窗口拆成 `isToday`/`canBackfill`，改造全文修改、补写确认与跨日、月历/历史/近三天摘要、保存按钮和初始标签表单；历史补写成功立即只读，首页摘要按今天/D-1/D-2 状态分支。验收：`frontend--field-journal` / 补写确认与成功后只读、补写与当天编辑的跨日规则、日志创建选择初始标签、月历首页与按日编辑分区、首页近三天摘要按日期状态打开；跑 `journal_backfill_policy_test,journal_cross_day_policy_test,journal_initial_tags_test,journal_calendar_policy_test`。
- [x] 4.3 更新首页右下“今天的日志”和全屏展开页：只允许今天本人正文/普通标签编辑，历史或他人只读；保留四宫格、跨天刷新、展开返回、评论独立。验收：`frontend--field-home` 三个受影响 Requirement 及 `frontend--field-home-expanded` 两个受影响 Requirement；跑 `home_page_test,home_controller_test,home_density_test,home_expansion_test,home_expanded_navigation_test` 的对应场景。
- [x] 4.4 核对日志首页月历选中状态、今天边框、日志填充、近三天摘要和“不新增底部入口”；验收：`frontend--field-journal` / 日志首页使用本人月历、不新增底部顶层入口、月历标记、窗口外空日期；跑 `journal_calendar_policy_test,field_shell_integration_test`。
- [x] 4.5 跑第 4 组前端测试并记录结果到既有测试日志，不修改 test-plan 的 locator/Assertion scope，不把运行结果抄进 tasks 或 test-plan。

## 5. 合流与 owner 收口后的共享人员回调、marker 与员工视图

> 前置：第 4 组正常 merge 已完成；`shared-hierarchical-people-lookup`、`journal-month-calendar-and-fixed-tag-palette` 由目标 owner 完成 sync/archive，确认 `frontend--people-lookup` 与远端“日志首页使用本人月历”等 MODIFIED 头存在并重跑 strict。

- [x] 5.1 验证前置条件并记录：当前 dev fork 起点未改写，正常 merge 已完成，owner 两个 active change 已 sync/archive，未来头部存在，strict 仍 valid（两条依赖 INFO 消失或按实际说明）；未满足前不进入共享回调/员工视图接线。
- [x] 5.2 在共享人员查找增加可选 `onPersonTap`（`openPeopleLookup` 透传）：无回调保持只读、无假按钮/无障碍文案；有回调只把 `LookupPerson` 交给宿主，不作为授权。验收：`frontend--people-lookup` / 共享人员层级查找 / 未提供人员点击回调、提供人员点击回调、回调不是授权范围；跑 `people_lookup_page_test`。
- [x] 5.3 完成共享 `JournalDayMarker`：日志首页与目标日/周/月视图同一控件，已保存日志浅绿填充、今天描边；删除 marker 内选中内环/`innerInset`/focus 第二圈，选中仅由日期格/日期轴/读屏语义表达，避免截字/双圈；本人视图保持 butter/无 marker，无真实日志回调不渲染伪点击。验收：`frontend--field-person-calendar` / 共享日志 marker 与日周月任务布局 / 有日志的日期、今天无日志、今天有日志、选中不叠加内环、无日志回调、草稿不冒充日志、本人视图保持原样；跑 `person_calendar_marker_test,journal_day_marker_test,field_calendar_page_test`。
- [x] 5.4 增加目标资料/月计数概览与目标数据：新增 `GET /api/people/{personId}/calendar-overview?month=YYYY-MM`，以 `canViewPersonCalendar` 授权，只返回姓名/电话/邮箱、month、completed/executable/applicable，不返回 ratePercent；身份职位只取 LookupPerson.position，不请求完整 person、不显示账号/身份证/生日/MBTI。服务端按目标有效关联+查看者范围+截止月聚合计数（closed、ongoing+closed、pending/rejected 排除），不在服务端算/舍入百分比，不用公司全局 rate；日志按 selectedDay 所在窗口月份 keyed 缓存（月/日 selectedDay 所属月、周覆盖 1–2 个月），不逐日请求；日/周/月任务带目标 `associatedUserId` 与各自窗口。目标页与 AI 页共用 completionPercent 整数函数显示（1/3=33%、2/3=67%、0 分母暂无可统计任务），不前端遍历分页任务；资料卡统计月份=selectedDay 月/包含 selectedDay 的周周一月/selectedDay 月；下方日志列表只读 selectedDay 所属月已授权 JournalSummary 缓存并显示月份标签，周跨月从已装两月选正确月，不新增 API。首次/切换目标/切换窗口三源任一失败整页拒绝/失败并清空全部；同窗口分页非授权失败保留已授权部分并重试，刷新失败不冒充空/成功；401/403 始终全页清空。验收：`backend--task` 目标员工月概览与任务计数、`frontend--field-person-calendar` 目标资料卡、目标月完成率与 AI 分析同源、日志跨月装载；跑 `person_calendar_permission_test,person_calendar_overview_test,person_calendar_completion_test,person_calendar_log_month_cache_test,person_calendar_query_window_test,person_calendar_pagination_error_test,person_calendar_refresh_error_test,journal_api_test,calendar_api_test,TaskTargetOverviewApiTest,TaskTargetOverviewMysqlTest,ai_objective_stats_test,completion_percent_test`。
- [x] 5.5 接目标视图路由与图稿布局：身份头 + 单张横向电话/邮箱/完成率卡（390×844/1.0 基线 358×112，360×800/1.3 最小高 112 可自然增高不裁字；无姓名重复/四格）+ 358×396 日历卡 + 下方 selectedDay 所属月日志列表；姓名缺失身份头 `—`，电话/邮箱缺失卡对应项 `—`；日志标题 `YYYY年M月 · 日志`、`N 天` 为已保存日志业务日期去重数；卡内日/周/月切换（不新增路由/底部入口），单一 selectedDay（默认今天；切换模式不改，翻月同日夹月底、翻周±7、翻日±1；周资料卡按周一月并显示标签）；月复用任务月历/跨天/标签色/`+n`，默认内滚至 selectedDay 附近，390×844/1.0 至少 3 个完整周/3 lane/任务字约 11px/周行约 88px；周 7 日轴+全天+09:00–13:00 真实时轴+3 lane/共享 marker/日志日号优先全文/空日号进日；日摘要约 96 高+至少 3 个紧凑任务行；任务数据/权限/导航复用，`+n` 仅月/周简单列表；日志列表只读 selectedDay 所属月 authorized JournalSummary 并显示月份标签，周跨月从已装两月选正确缓存；资料卡完成率随锚点月、空日/周/月、三源初始失败整页清空/同窗口分页刷新例外、会话切换、快速切换与迟到响应；360×800/1.3 与 390×844/1.0 日期/小时行沿共享 metrics、不缩字/不减 3 lane/不 FittedBox/不强制 textScale1，卡内滚动、外层可达资料卡/日志列表；正常本人任务页 metrics 不变，self 人员详情仍显示资料卡/日历/日志。验收：`frontend--field-person-calendar` 的入口、目标资料卡、目标月完成率、共享日志 marker 与日周月任务布局、本人视图和状态 Requirements；跑 `person_calendar_flow_test,person_calendar_page_test,person_calendar_view_switch_test,person_calendar_selected_day_test,person_calendar_layout_test,person_calendar_week_test,person_calendar_day_log_test,person_calendar_pagination_error_test,person_calendar_refresh_error_test,person_calendar_navigation_test,person_calendar_completion_test,big_brother_person_detail_screenshot_test`。
- [x] 5.6 跑第 5 组前端/后端契约测试和静态检查，确认 selectedDay 单一锚点/切换导航规则、图稿单张资料卡/无姓名重复/无四框、358×396 日历卡、月 390×844/1.0 至少 3 完整周/3 lane/11px/88px、周 7 日轴+全天+时轴/既有重叠 `+N`、日至少 3 任务行、日志标题 `YYYY年M月 · 日志`/`N 天` 去重数/只用 authorized JournalSummary、正常本人任务页 metrics 不变、身份仅姓名/可选职位/电话/邮箱且不请求完整 person/账号、初始三源 all-or-nothing 与同窗口分页/刷新例外、没有前端分页自算/公司全局完成率、没有全局职位禁令、没有未审的 test-plan 变更；**将截图测试 fixture 从张三/zhangsan@example.com 改为批准图稿同数据林知远/13800002026/zhiyuan.lin@pandora.example/21-24=88%/彩色 tag/任务 time**，390×844 与 360×800/1.3 截图是计划将做/待实现验证，不是现有通过结果；结果记录到现有日志。

## 6. 实现后验收

- [x] 6.1 跑与改动相关的后端测试与 Flutter 测试（按第 1–5 组列出的类/文件），并跑静态分析/格式检查；所有失败先修复，不把执行结果写入 test-plan。
- [x] 6.2 运行 `openspec validate --all --strict --no-interactive` 并执行官方 `openspec-verify-change`；不创建 Anvil `verify.md`，不伪造通过记录。
- [x] 6.3 检查已审 proposal/specs/design/test-plan/review 未被实现顺手改写；若实现要求改变任何已审 scenario/test locator/Assertion scope/Coverage note，停止并先更新计划、重新 review。

## Workflow follow-up

- 实现与官方 verify 通过后，再按官方 sync/archive 流程处理；不把 sync/archive 当成当前任务。
- 官方 main-spec sync 成功后，按 `anvil-test-plan` 维护受影响 capability 的 `openspec/specs/<capability>/test-plan.md` sidecar；当前不写未来主规格 sidecar。
- 对方两个 active change 的 sync/archive 由目标 owner 负责，本分支不代为处理。
- 管理员目标测试的 peer/更高/表驱动增强属后续可选建议；若改变已审测试映射，必须先更新 test-plan 并重新 review。
