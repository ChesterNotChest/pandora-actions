# frontend--field-task-detail 测试覆盖

规格：[spec.md](spec.md)


## Current Mapping

### Requirement: 任务的可见属性

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场
  - [ ] 不出现优先级/紧急程度/职称/百分比
  - [ ] pandora_actions/test/core/theme/app_theme_test.dart::完整业务墙钟 YYYY.MM.DD 周X HH:mm，两位 24 小时制
- Assertion scope: 开始 09:30、截止 18:00 按完整业务墙钟显示且日粒度文本不再出现；完成时间共用同一格式；格式函数另有时分补零与 23:59 边界断言。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 新建任务表单以整合日期时间弹窗选择起止

#### Scenario: 新建任务在同一弹窗选择日期与时分

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_confirmCommitsDateAndMinuteTogether_andPreservesUtc
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes
- Assertion scope: 同一弹窗同时存在摘要、日历、24 小时双轮；两列实际高度 50，分钟 00–59，邻项可见；选满 14:30 后一次写回并随创建请求提交，秒以下清零。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 取消整次日期时间选择

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_cancelDateOrTime_keepsDraft
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_cancelAfterEditing_keepsOriginalValue
- Assertion scope: 改动日期与双轮后取消，字段和草稿都没有半次写回；再次打开仍从草稿值开始。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 开始与截止分别使用同一个整合弹窗

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_integratedDialog_selectionIsScopedPerField
- Assertion scope: 两个入口分别打开同结构弹窗，带各自初值；确认一个只改对应字段。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 无自由文本且提交中不可改

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_disabledDoesNotOpenDialogOrWriteBack
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_disabledWhileDialogOpen_doesNotWriteBack
- Assertion scope: 弹窗内无 TextField、不弹键盘、无旋转表盘；字段只读；请求未完成时入口禁用且点按不打开弹窗；弹窗等待期间失活也不写回。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 整合日期时间弹窗的紧凑布局

#### Scenario: 紧凑双轮保留当前行与邻项

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_wheelDragsVertically_withOneMinuteGranularity
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_hourAndMinuteEndpoints_stayIn24HourRange
- Assertion scope: 两列滚轮实际高度 50；当前值高亮；上一项 13/29 与下一项 15/31 都露出；上下各 10 高渐变遮罩渐隐且不拦截触摸；拖动可逐分钟改变；23:59 边界不越界。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 六周月份与大字号不遮挡确定按钮

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_sixWeekMonthAtTextScale13_keepsConfirmVisibleAndWheels50
  - [ ] pandora_actions/test/field/task_detail/date_editor_visual_test.dart::APP 六周月份 1.3 倍字号仍保留确定按钮与 50px 双轮截图
- Assertion scope: 2026 年 8 月六周、1.3 倍文字与 390×844 下取消/确定仍在视口内；双轮高度仍为 50；另有 330×560 滚动回归确保按钮可见。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 整合日期时间弹窗的年份浏览

#### Scenario: 远年跳转与取消不提交

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 月份标题可点开 YearPicker；2026→2036 仅切换浏览月份，取消后字段仍为 2026-09-10 14:30。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 年份浏览受首末日期约束

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 自定义 firstDate/lastDate 下选 2036 夹取到 2036年3月，下个月入口禁用，摘要等待点日期后才变化。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 年份浏览后的日期与时分一次提交

- Test/check:
  - [ ] pandora_actions/test/core/ui/paper_date_time_field_test.dart::paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue
- Assertion scope: 重新跳至 2036、点 2036-03-20 后确定，才一次写回 2036-03-20 14:30。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 新建任务按业务时区提交完整时分

#### Scenario: 默认时刻跨业务日界

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay
- Assertion scope: 已复核断言并运行；默认取整 30 分钟、跨日与 UTC 规则未变。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 分钟级逆序被拦下

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_create_page_test.dart::newTask_rejectsReversedMinuteDeadline
- Assertion scope: 已复核断言并运行；分钟 1 分钟粒度可到 10:29，逆序不发请求。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 一般编辑与重提支持完整时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges
- Assertion scope: 已复核断言并运行；一般编辑/重提复用两个 PaperDateTimeField；只改日期保留原 09:15/18:45，小时和分钟可明确修改。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 任务详情提供独立评论区

#### Scenario: 已关闭任务评论

- Test/check:
  - [ ] pandora_actions/test/field/annotations/annotation_sections_test.dart::task/journal本人及他人评论均无删除入口，新发表后仍不可删除
  - [ ] pandora_actions/test/field/annotations/annotation_sections_test.dart::超过旧2000上限的评论仍可正常发表
- Assertion scope: 组件级覆盖分页/所有评论无删除入口/长评论；**未**在 `task_detail_page_test` 中注入 annotation repository 做“已关闭任务仍可评论”的页面集成断言。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。


#### Scenario: 独立失败

- Test/check:
  - [ ] pandora_actions/test/field/annotations/annotation_sections_test.dart::发布成功但刷新失败仍展示已发表，输入已清除且不自动重发
  - [ ] pandora_actions/test/field/annotations/annotation_sections_test.dart::结果未知保留输入并提示核对，不自动重发
- Assertion scope: 评论组件独立失败/保留输入已断言；未在任务详情页同时保留任务草稿并验证评论失败横幅。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

### Requirement: 详情返回进入它的来源页面

#### Scenario: 不同来源返回各自原位

- Test/check:
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从首页进入：返回首页栏根
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从日历进入：返回日历栏根，所选日期不被重置为今天
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从个人十大任务面进入：返回该面而不是日志面或首页
  - [X] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::有未保存修改时返回需要确认；取消则留在编辑态
  - [X] pandora_actions/test/field/task_detail/task_detail_page_test.dart::系统返回有未保存修改时同样需要确认，不能直接丢草稿
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情页眉返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情系统返回保留进入前的页面
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情有未提交修改时页眉返回先确认再回首页
  - [X] pandora_actions/test/field/navigation/field_return_to_source_test.dart::任务详情有未提交修改时系统返回先确认再回首页
- Assertion scope: 从首页、日历和个人十大任务进入可读任务详情后，页眉返回原来源，日历所选日期与来源未保存输入保留；从首页任务展开列表进入后返回同一列表并保留滚动偏移。`field_return_to_source_test` 使用生产 `FieldApp` 和测试认证运行时，断言无草稿的详情页眉/系统返回都回到首页且外壳 State 不变；有草稿时先确认，取消保留草稿，放弃后回首页。
- Coverage note: 来源页面和数据端口使用测试替身；未在真机重复三来源矩阵。原根页用例仅证明无确认框，不能单独作为已离开详情的证据。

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
