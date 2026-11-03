# frontend--field-task-detail 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与测试 nodeid；本次仅修正导航来源映射，未重跑测试，历史运行结果不代表当前工作树。

## 当前映射（2026-11-03 审核资格服务端投影）

本段 `[X]` 只表示 locator 存在且断言已核对，不代表测试已运行或通过；下方历史表格与日期段保留为历史记录，不作为当前映射。

### Requirement: 审核资格预判失败只收窄不阻断详情

#### Scenario: 服务端投影为有权

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核资格只消费服务端投影且不扫描组织目录
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::关闭申请通过生成 DTO 解码并审核：true
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级接受后进行中，并给出成功文字
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::严格上级驳回后转为已驳回，不显示完成时间
  - [X] pandora_actions/test/field/task_detail/task_close_review_test.dart::待关闭仅上级可审核，通过关闭、驳回恢复进行中
- Assertion scope: 待审核 API 用例断言 `reviewEligible=true` 时角色为严格上级、接受与驳回都在动作集合，且没有部门/团队/成员/用户关系或 `/api/users` 集合扫描；待关闭 API 用例断言接受/驳回动作；页面用例断言接受/驳回按钮及状态结果。
- Coverage note: 页面用例使用假仓储的 `viewerRole.strictSuperior`，不经过真实 API 投影；API 用例覆盖投影解码与禁止扫描。两类合起来覆盖场景，但没有单条“真实 API + 页面渲染”的端到端用例。

#### Scenario: 投影为无权或字段缺失

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
- Assertion scope: API 用例在 false 与缺失两种响应下保留任务名称、状态“待审核”和详情正文，动作集合为空；页面用例断言详情仍展示、不显示接受/驳回、“无权限”提示或自动免审。
- Coverage note: false/缺失路径直接覆盖；旧服务端字段缺失与 false 在同一 API 用例中覆盖。

#### Scenario: 本人和不可审核状态不显示审核

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::本人和不可审核状态不显示审核动作
- Assertion scope: 创建者本人收到 true 时角色仍为 creator，动作集合恰为 `{edit}`；进行中、已驳回、已关闭收到 true 时都不出现接受/驳回。
- Coverage note: 模型动作矩阵已有 `task_detail_models_test`；本用例补充 API 投影与身份/状态组合。

#### Scenario: 服务端拒绝审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::动作失败提示可被消费，不残留
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::并发冲突：接受失败后状态仍是待审核并提示刷新
- Assertion scope: 控制器断言接受失败后失败对象存在且可清除；页面断言接受冲突后状态仍为待审核并显示刷新提示。
- Coverage note: 既有用例使用假仓储严格上级视图，不经过真实 API 投影；投影解码由 API 用例覆盖，服务端授权由 `backend--task` 的 `TaskServiceTest` 覆盖。

#### Scenario: 组织范围读取失败仍展示详情

- Test/check:
  - [X] pandora_actions/test/api_field/task_detail_api_test.dart::审核投影为 false 或缺失时详情可读且无审核动作
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::投影不可审核时仍展示详情且不显示无权限提示
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::associationWithoutReviewScopeKeepsDetailButHidesReview
  - [X] pandora_server/src/com/pandora/server/tests/OrganizationAccessEndToEndMysqlTest.java::taskReadsAndReviewsUseProductionOrganizationScope
- Assertion scope: 前端 API 层在 false/缺失投影时仍解码名称、状态“待审核”和详情正文，动作集合为空；页面层仍展示任务，不显示接受/驳回、“无权限”提示，状态保持待审核。真实 MySQL E2E 断言：组织外团队/部门关联或撤销团队成员关系后详情仍可读但 `reviewEligible=false`；可见待审核非本人任务为 true；本人、进行中/免审任务为 false；审核前 true、审核后 false。
- Coverage note: 客户端已不读取组织接口；`backend--task` 的投影用例覆盖真实 `canReview`。MySQL E2E 覆盖组织事实缺失（撤销团队关系）、范围拒绝（同部门其他团队/其他部门）与 true/false。**数据库/查询异常没有注入模拟，也不在“详情仍可用”的保证内，按既有服务端错误处理**；旧归档的“不可用”措辞保留为历史记录，不修改其 review 结论。

## 2026-10-24 评论不可删除增量

- 所有任务/日志评论（本人、他人及新发表）均无删除按钮、确认或客户端方法；canDelete已从模型和契约移除。
- annotation_sections_test.dart 的task/journal参数化场景验证加载及发表后无删除入口；原“本人删除”覆盖已退役，不再作为当前合同。
- 相关94项前端测试通过，包括评论、标签、任务详情页及日志全文页；并不把组件测试外推为窗口外日志/已关闭任务同屏评论的全部端到端覆盖。
- 后端不可删除合同和真实MySQL22项通过；详见[本轮验证](../../changes/archive/2026-10-24-make-comments-append-only/verification.md)。


## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务的可见属性 | 时间精确到时分 | 已覆盖 | [task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比<br>[app_theme_test.dart](../../../pandora_actions/test/core/theme/app_theme_test.dart)::完整业务墙钟 YYYY.MM.DD 周X HH:mm，两位 24 小时制 | 开始 09:30、截止 18:00 按完整业务墙钟显示且日粒度文本不再出现；完成时间共用同一格式；格式函数另有时分补零与 23:59 边界断言。 |
| 新建任务表单以整合日期时间弹窗选择起止 | 新建任务在同一弹窗选择日期与时分 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_confirmCommitsDateAndMinuteTogether_andPreservesUtc<br>[task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 同一弹窗同时存在摘要、日历、24 小时双轮；两列实际高度 50，分钟 00–59，邻项可见；选满 14:30 后一次写回并随创建请求提交，秒以下清零。 |
| 新建任务表单以整合日期时间弹窗选择起止 | 取消整次日期时间选择 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_cancelDateOrTime_keepsDraft<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_cancelAfterEditing_keepsOriginalValue | 改动日期与双轮后取消，字段和草稿都没有半次写回；再次打开仍从草稿值开始。 |
| 新建任务表单以整合日期时间弹窗选择起止 | 开始与截止分别使用同一个整合弹窗 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_integratedDialog_selectionIsScopedPerField | 两个入口分别打开同结构弹窗，带各自初值；确认一个只改对应字段。 |
| 新建任务表单以整合日期时间弹窗选择起止 | 无自由文本且提交中不可改 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_disabledDoesNotOpenDialogOrWriteBack<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_disabledWhileDialogOpen_doesNotWriteBack | 弹窗内无 TextField、不弹键盘、无旋转表盘；字段只读；请求未完成时入口禁用且点按不打开弹窗；弹窗等待期间失活也不写回。 |
| 整合日期时间弹窗的紧凑布局 | 紧凑双轮保留当前行与邻项 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_wheelDragsVertically_withOneMinuteGranularity<br>[paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_hourAndMinuteEndpoints_stayIn24HourRange | 两列滚轮实际高度 50；当前值高亮；上一项 13/29 与下一项 15/31 都露出；上下各 10 高渐变遮罩渐隐且不拦截触摸；拖动可逐分钟改变；23:59 边界不越界。 |
| 整合日期时间弹窗的紧凑布局 | 六周月份与大字号不遮挡确定按钮 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_sixWeekMonthAtTextScale13_keepsConfirmVisibleAndWheels50<br>[date_editor_visual_test.dart](../../../pandora_actions/test/field/task_detail/date_editor_visual_test.dart)::APP 六周月份 1.3 倍字号仍保留确定按钮与 50px 双轮截图 | 2026 年 8 月六周、1.3 倍文字与 390×844 下取消/确定仍在视口内；双轮高度仍为 50；另有 330×560 滚动回归确保按钮可见。 |
| 整合日期时间弹窗的年份浏览 | 远年跳转与取消不提交 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 月份标题可点开 YearPicker；2026→2036 仅切换浏览月份，取消后字段仍为 2026-09-10 14:30。 |
| 整合日期时间弹窗的年份浏览 | 年份浏览受首末日期约束 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 自定义 firstDate/lastDate 下选 2036 夹取到 2036年3月，下个月入口禁用，摘要等待点日期后才变化。 |
| 整合日期时间弹窗的年份浏览 | 年份浏览后的日期与时分一次提交 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 重新跳至 2036、点 2036-03-20 后确定，才一次写回 2036-03-20 14:30。 |
| 新建任务按业务时区提交完整时分 | 默认时刻跨业务日界 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay | 已复核断言并运行；默认取整 30 分钟、跨日与 UTC 规则未变。 |
| 新建任务按业务时区提交完整时分 | 分钟级逆序被拦下 | 已覆盖 | [task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_rejectsReversedMinuteDeadline | 已复核断言并运行；分钟 1 分钟粒度可到 10:29，逆序不发请求。 |
| 新建任务按业务时区提交完整时分 | 一般编辑与重提支持完整时分 | 已覆盖 | [task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges | 已复核断言并运行；一般编辑/重提复用两个 PaperDateTimeField；只改日期保留原 09:15/18:45，小时和分钟可明确修改。 |
| 任务详情提供独立评论区 | 已关闭任务评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::task/journal本人及他人评论均无删除入口，新发表后仍不可删除<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖分页/所有评论无删除入口/长评论；**未**在 `task_detail_page_test` 中注入 annotation repository 做“已关闭任务仍可评论”的页面集成断言。 |
| 任务详情提供独立评论区 | 独立失败 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::发布成功但刷新失败仍展示已发表，输入已清除且不自动重发<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::结果未知保留输入并提示核对，不自动重发 | 评论组件独立失败/保留输入已断言；未在任务详情页同时保留任务草稿并验证评论失败横幅。 |
| 任务详情支持多标签且独立保存标记 | 多标签保存 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::连续选择多标签，移除首个再添加时排在末尾<br>[tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比 | 组件级顺序/首标签着色已覆盖；**未**在 task detail 页面断言标记保存不调用任务内容/重提接口（API 测试 `annotation_api_test.dart::标签资格与顺序来自服务端，标记不调用日志或任务保存` 只覆盖日志保存请求计数）。 |
| 详情返回进入它的来源页面 | 不同来源返回各自原位 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[task_detail_return_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_return_test.dart)::从首页进入：返回首页栏根<br>::从日历进入：返回日历栏根，所选日期不被重置为今天<br>::从个人十大任务面进入：返回该面而不是日志面或首页<br>::push 进入详情：返回弹出到来源页并保留其未保存输入<br>[task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::有未保存修改时返回需要确认；取消则留在编辑态<br>[task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::系统返回有未保存修改时同样需要确认，不能直接丢草稿<br>[task_detail_page_test.dart](../../../pandora_actions/test/field/task_detail/task_detail_page_test.dart)::系统返回没有未保存修改时不弹确认 | 生产 `FieldApp` + 真实会话：首页、日历、个人十大任务三个来源进入同一详情后，pop 回到各自来源；个人名单落点为 `/calendar/personal-top-tasks` 且活动栏为视图，日历来源保留所选日期；展开列表两级返回与未保存修改确认另有覆盖。系统返回与页眉返回走同一条路径：`PopScope` 的 `canPop` 跟随草稿状态，有草稿时拦截并确认，无草稿时直接回落到来源。 |

## 本轮实现证据（2026-10-23）

- 主 spec SHA256：`0040e51b58e5b8eb8153d2744c2b4c5b19aec0c752fe364c1e91e9b26fd9d786`
- 证据：`home_expanded_navigation_test.dart` **4 通过 / 0 失败**，覆盖 company/personal 展开列表详情 current/真实内容/返回滚动、removed task、session invalidated；报告 `.cache/fix-home-route-auth-boundary-report.md`。
- 旧历史行“不同来源返回各自原位”仍为部分覆盖：日历/个人名单来源未在本轮重跑；首页展开两级已由 nav 4 项覆盖。
- 限制：未运行全项目 Flutter/全 analyze；未做真机。

## 最近验证

- 时间：2026-10-22 +08:00；本轮为独立 review 4 点收尾（年份直选、邻项渐隐、重复测试清理、台账 18:45），未提交、未推送。
- 主 spec SHA256：`b5b411c22a91b282f925072730cf6a641f9e721e35047e5d853f2b7eb7b367e4`。（历史版本，仅适用于当时验证）
- 组件：`flutter test --no-pub -r expanded test/core/ui/paper_date_time_field_test.dart` → 11 通过、0 失败；含 2026→2036 年份直选、firstDate/lastDate 夹取、取消不提交与确定原子写回。
- 创建页：同参数 `test/field/task_detail/task_create_page_test.dart` → 9 通过、0 失败；已删除重复的“提交中日期时间字段禁用，点按不打开选择器”，保留更完整的 `newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting`。
- 任务详情/一般编辑与重提：`task_detail_page_test.dart` → 43 通过、0 失败；台账已修正为实际 09:15/18:45。
- 视觉：`test/field/task_detail/date_editor_visual_test.dart` → 3 通过、0 失败；真实捕获 390×844 浅/深色日历、年份直选、六周 1.3 与重提回归截图到 `.cache/compact-picker-screenshots/`。
- 本轮四个定向文件合计 66 通过、0 失败。API 15 通过属于上一轮结果，本轮未改 API 且按要求未重跑；未运行全量 Flutter。
- Analyze：`dart analyze lib/core/ui test/core/ui test/field/task_detail` 全部 No issues；未跑全仓 analyze，父将统一 full Flutter。
- OpenSpec：`openspec validate refine-calendar-time-admin-scope --strict` 通过；`openspec validate --specs --strict --json` 48/48 通过。
- 环境：进程内清空 `HTTP_PROXY`/`HTTPS_PROXY`，设 `NO_PROXY=localhost,127.0.0.1,::1`。
- 范围：本轮只更新上述变化场景；未受影响条目与历史记录保留。父整合 change 的完整验证仍以 `.cache/compact-picker-evidence.md` 汇总为准。

## 父代理最终回归（2026-10-22）

本轮最终工作树统一执行 `flutter test --no-pub -r expanded`：2350 通过、0 失败、0 跳过；`flutter analyze --no-pub`：No issues found。此结果包含上述场景及既有保护；前文的局部运行范围保留作为实施记录。

## 本修复增量（2026-10-23）

- 主 spec SHA256：`0040e51b58e5b8eb8153d2744c2b4c5b19aec0c752fe364c1e91e9b26fd9d786`。（历史版本，仅适用于当时验证）
- 根因：详情是 `FieldApp` 的根 GoRoute；展开页是原生根 Navigator 路由。两者混用 `GoRouter.context.push` 与 `Navigator.root.push` 时，详情会被插入展开页下方。
- 修复：展开页统一使用已有的根 Navigator 详情 push 回退链，不改变详情页内部逻辑；返回顺序仍为详情→展开列表→四格。
- 证据：`home_expanded_navigation_test.dart` 在未修复树两任务格失败，修复后 2 通过；`test/field/home` 现有四文件 63 通过、0 失败。覆盖公司/个人任务、`ModalRoute.isCurrent`、滚动位置保留与四格恢复。
- 限制：日历/个人名单来源仍未在本轮重跑；未做真机触摸/系统返回。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。

## 2026-10-23 编辑与重提复用日期时间选择

- 一般编辑、驳回重提的开始与截止字段复用创建时的 `PaperDateTimeField`，同一弹窗选择日期、小时和分钟。
- `task_detail_page_test.dart` 新增两类状态的真实滚轮交互测试：修改开始和截止时分后提交、取消不改原值、修改开始不联动截止、分钟级逆序拦截。保留只改日期不丢时分和提交中禁用的回归。
- 任务详情、创建、控制器、模型、共享选择器和 API 定向测试共 151 项通过；改动文件静态分析无问题。重提起止错误场景渲染截图已重新生成并检查。

## 2026-10-24 删除入口按任务状态给出

- `task_detail_models_test.dart` 动作矩阵：待审核创建者 = `{edit}`、已驳回创建者 = `{editAndResubmit}`，两态都不含 `delete`；进行中与已关闭仍含 `delete`。
- `task_detail_controller_test.dart::待审核状态不依赖审核人账号列表` 同步断言 `{edit}`。
- `task_detail_page_test.dart::待审核与已驳回不提供删除入口，进行中与已关闭保留` 断言页面上没有「删除任务」按钮；`::服务端状态冲突不把详情当作已删除` 断言 409 后详情仍在、不离开页面。
- 运行：`flutter test test/field/task_detail` → 127 通过、0 失败。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。

## 组织范围下级定义回归（2026-11-02）

下级定义以 `backend--role-permission` 为准；不再使用职位较低本身作为跨组织授权证据。生产组织查询与任务、日志及附属目标授权由 `OrganizationSubordinateSqliteTest` 覆盖本人负责团队/部门、同部门其他团队与跨部门拒绝、直属员工、多组织并集、组织/关系/账号失效及负责人变更；本人有效任务关联仍保留，不能据此获得审核权。具体测试方法、命令、执行结果和未完成的 MySQL 集成验证见 `docs/validation/department-tree-permissions-20261102.md`。历史通过记录不替代本次结果，SQLite 不证明 MySQL 方言或并发锁行为。

## 2026-11-03 编辑重审与多标签状态补充映射

### Requirement: 任务详情按变更范围选择写入端点

#### Scenario: 仅修改关联人

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：按一般编辑保存，不重提且状态保持已驳回
- Assertion scope: 仅改关联人只调用 `assignees`，不调用内容/重提；页面按服务端返回的已驳回状态显示提示。
- Coverage note: 现有用例只覆盖已驳回返回；待审核与进行中返回由下列场景补齐。

#### Scenario: 仅修改关联人后回到待审核

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：进行中保存返回待审核时按返回状态提示
- Assertion scope: 保存后页面主状态区显示待审核、不再显示进行中，提示文案为“已保存关联人，当前状态：待审核。”，且只调用关联人端点。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

#### Scenario: 仅修改关联人后保持进行中

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::仅改关联人：原样保存返回进行中时按返回状态提示
- Assertion scope: 服务端返回进行中时页面主状态区仍显示进行中、不显示待审核，提示状态取自响应。
- Coverage note: 页面状态与提示由同一条用例断言，fake 已支持注入 `assigneeStatus`。

### Requirement: 任务详情支持多标签且独立保存标记

#### Scenario: 多标签保存

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::连续选择多标签，移除首个再添加时排在末尾
  - [X] pandora_actions/test/field/annotations/tag_color_test.dart::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::多标签保存首标签驱动主体颜色
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签保存不调用任务内容或重提接口且内容不变
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签实际变化后按服务端返回状态提示
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::标签保存失败保留任务编辑草稿
- Assertion scope: `annotation_sections...` 断言多标签选择、移除后重新添加的集合与顺序；`tag_color...` 断言配色函数、任务状态不决定主体底色及文字对比，但两者都没有断言任务主体颜色实际取自所选首标签，也不比较保存前后的任务内容。页面级端点选择、任务内容不变、状态更新、失败保留草稿均未断言。
- Coverage note: 标签集合/顺序与颜色函数已覆盖；首标签驱动主体颜色、页面级端点选择与任务内容不变、状态更新、失败保留草稿标为 `[ ]`。

#### Scenario: 新建任务随创建一次提交标签

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createSendsSelectedInitialTagsOnce
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagsCreateNavigatesToDetail
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagsCreateDoesNotCallOrdinaryTagEndpoint
- Assertion scope: 现有用例断言 `create` 只调用一次、`initialTags` 按选择顺序携带两个标签、创建回调得到非空 id、没有错误提示；未断言成功后导航到详情页，也未统计普通标记接口调用次数。
- Coverage note: 一次创建携带有序初始标签已覆盖；“成功后进入详情”和“不再补发普通标记请求”标为 `[ ]`；同一事务写入由后端创建合同/`backend--tag-target` 覆盖，不在页面测试中重复断言。

#### Scenario: 初始标签失败不产生重复任务

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_createFailureKeepsSelectedTagsAndFieldError
  - [ ] pandora_actions/test/field/task_detail/task_create_tags_test.dart::newTask_initialTagFailureDoesNotCreateTwice
- Assertion scope: 现有用例断言创建失败后保留已选标签、任务名称与字段错误；未显式断言 `create` 调用次数仍为一次。
- Coverage note: 表单保留与错误显示已覆盖；“不触发第二次创建”标为 `[ ]`。
