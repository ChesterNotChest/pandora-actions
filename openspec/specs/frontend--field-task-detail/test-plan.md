# frontend--field-task-detail Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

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

#### Scenario: 新旧任务评论均不可删除

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户读取本人、他人评论或发表新评论 - THEN 仅可阅读与继续发表，无删除或逻辑删除回退入口
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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

### Requirement: 任务的可见属性

#### Scenario: 查看一个任务

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户查看任一任务 - THEN 可见其名称、进度、详情、关联人、截止时间，不出现优先级或紧急程度
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 时间精确到时分

- Test/check:
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::名称、进度、详情、关联人、截止时间在场
  - [ ] 不出现优先级/紧急程度/职称/百分比
  - [ ] pandora_actions/test/core/theme/app_theme_test.dart::完整业务墙钟 YYYY.MM.DD 周X HH:mm，两位 24 小时制
- Assertion scope: 开始 09:30、截止 18:00 按完整业务墙钟显示且日粒度文本不再出现；完成时间共用同一格式；格式函数另有时分补零与 23:59 边界断言。
- Coverage note: 由旧表迁移，对应测试与断言待重新核对。

#### Scenario: 全天任务不显示时分

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 一条 `allDay=true` 的任务 - WHEN 用户查看其详情「时间」区 - THEN 开始与截止只显示日期与星期，不出现 `HH:mm`；完成时间若已记录仍显示完整时分
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 详情如实呈现状态与状态型进度

#### Scenario: 不按上级账号数量推断审核状态

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 部门老总、团队长或员工的任务处于待审核，系统中暂未录入更高职位的账号 - THEN 如实显示待审核，不扫描人员目录或提示缺少审核人，不将任务改为免审核
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 待审核不冒充进行中

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 打开待审核任务详情 - THEN 状态保持待审核，不能用一般编辑直接改成进行中
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已关闭任务没有后续动作

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 打开已关闭任务详情 - THEN 只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人改动入口；有权限时仅保留既有逻辑删除
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 进度不换算百分比

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 查看任一状态的任务详情 - THEN 进度区域显示真实状态，不用零值、日志数或时间比例生成百分比
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 员工端任务文本编辑栏显示计数上限

#### Scenario: 名称计数与上限

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户在任一任务表单输入名称 - THEN 编辑栏显示按 UTF-16 单元计的已用数与 `/200`，超过 200 时阻止提交并定位名称
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 详情计数与上限

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户在任一任务表单输入详情 - THEN 编辑栏显示按 UTF-16 单元计的已用数与 `/20,000`，超过 20,000 时阻止提交并定位详情
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 代理对不被少算

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 名称或详情包含代理对字符 - THEN 计数按 Dart `String.length` 的 UTF-16 单元计，不按可见字素或 Unicode 码点少算
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 服务端仍是最终校验

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 客户端计数未超限但服务端按同一上限拒绝 - THEN 页面如实显示服务端字段错误，不把服务端拒绝改写成成功或静默截断
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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

### Requirement: 分阶段提交如实呈现结果

#### Scenario: 内容已保存而关联人失败

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者同时修改内容与关联人，内容写入成功、关联人写入失败 - THEN 页面提示内容已保存、关联人更新未完成，保留关联人草稿并保持编辑态；重试时只调用关联人端点，不再次提交内容或重新提交
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 内容阶段已写入但刷新失败

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 内容编辑或重新提交请求已返回 2xx，但随后响应解析或详情刷新失败 - THEN 页面提示该写入已经发生，不显示「数据没有变更」，也不把尚未核实的关联人状态说成已更新
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已关闭任务没有编辑入口

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户打开已关闭任务 - THEN 只呈现真实状态与只读内容，不提供一般编辑、重提、审核、终止或关联人修改入口；服务端拒绝写请求时如实提示
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 详情返回进入它的来源页面

#### Scenario: 不同来源返回各自原位

- Test/check:
  - [ ] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [ ] pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表
  - [ ] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从首页进入：返回首页栏根
  - [ ] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从日历进入：返回日历栏根，所选日期不被重置为今天
  - [ ] pandora_actions/test/field/task_detail/task_detail_return_test.dart::从个人十大任务面进入：返回该面而不是日志面或首页
  - [ ] pandora_actions/test/field/task_detail/task_detail_return_test.dart::push 进入详情：返回弹出到来源页并保留其未保存输入
  - [ ] pandora_actions/test/field/task_detail/task_detail_page_test.dart::有未保存修改时返回需要确认
  - [ ] 取消则留在编辑态
- Assertion scope: 生产 `FieldApp` + 真实会话：首页、日历、个人十大任务三个来源进入同一详情后，pop 回到各自来源；个人名单落点为 `/calendar/personal-top-tasks` 且活动栏为视图，日历来源保留所选日期；展开列表两级返回与未保存修改确认另有覆盖。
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

#### Scenario: 全天任务按日期校验

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户勾选全天，开始日为 `2026-10-24`、截止日为 `2026-10-24` - WHEN 用户提交 - THEN 不因两者时分先后报错，请求携带 `allDay=true` 与草稿保留的时间戳
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天任务结束日早于开始日

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户勾选全天并把截止日改到开始日之前 - WHEN 用户提交 - THEN 截止字段显示「截止日期不能早于开始日期」，不发送创建请求
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 全天任务只选日期且保留既有时间戳

#### Scenario: 勾选后只显示日期

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 新建任务草稿的开始为业务 `2026-10-24 14:30` - WHEN 用户勾选「全天任务」 - THEN 开始与截止入口只显示 `2026.10.24 周六` 形式的日期，不显示 `14:30`；打开入口只出现日期选择器
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 切换开关不改写时间戳

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 草稿开始为业务 `2026-10-24 14:30`、截止为 `15:30` - WHEN 用户勾选全天后再取消勾选 - THEN 草稿的日期与时分仍为 `2026-10-24 14:30` 与 `15:30`，提交的时刻与勾选前一致
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 只改日期保留隐藏时分

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户已勾选全天，草稿开始时分为 `14:30` - WHEN 用户把开始日期改为 `2026-10-26` 并确认 - THEN 草稿变为 `2026-10-26 14:30`，请求仍携带 `allDay=true`
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 全天日期选择保留秒和毫秒

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 全天任务草稿的业务时间为 `2026-10-24 14:30:25.123` - WHEN 用户将日期改为 `2026-10-26` - THEN 草稿保留 `14:30:25.123`，不自动改为 `00:00`，提交时按业务时区转换为毫秒精度的 UTC 时刻
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 未勾选时行为不变

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户不勾选全天并提交 - THEN 请求携带 `allDay=false`，其余字段与既有创建流程一致
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 删除入口按任务状态给出

#### Scenario: 待审核详情没有删除入口

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者打开自己待审核任务的详情 - THEN 操作区只有一般编辑，没有「删除任务」，也没有等价删除入口
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 已驳回详情没有删除入口

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者打开自己被驳回任务的详情 - THEN 操作区只有修改并重新提交，没有「删除任务」
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 进行中与已关闭仍可删除

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者打开自己进行中或已关闭任务的详情 - THEN 操作区出现「删除任务」，确认后按既有删除合同执行
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 服务端状态冲突不当作删除成功

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 详情已过期，删除请求被服务端以状态冲突拒绝 - THEN 页面保留详情并提示无法删除，任务不被移出列表
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 展示关闭申请与审核动作

#### Scenario: 创建者申请关闭

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 创建者确认申请关闭 - THEN 展示待关闭且不显示完成时间
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 上级审核关闭申请

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 上级接受或驳回待关闭申请 - THEN 如实显示已关闭或进行中，反馈与实际结果一致
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

### Requirement: 新建任务表单提供初始标签选择

#### Scenario: 入口与选中效果

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 标签目录包含 A、B 两个有效标签 - WHEN 用户打开新建任务页并选择一个标签 - THEN 页面显示「标签」选择入口，已选区显示该标签的名称与颜色，确认选择后入口保持可再次打开
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 只选已有标签且无管理入口

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户打开标签选择弹窗 - THEN 只能勾选标签目录中的已有标签，不出现新建、改名、改色或删除标签的入口
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 目录读取失败仍可无标签创建

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 标签目录读取失败 - WHEN 用户不选择标签并提交创建 - THEN 创建请求照常发送且不携带初始标签，标签区显示失败与重试入口，不把空目录伪装成没有可选标签
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 创建失败保留选择并定位字段

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 用户已选择标签并提交 - WHEN 服务端以 `VALIDATION_FAILED(initialTagIds)` 拒绝创建 - THEN 页面保留名称、详情、关联人与已选标签，在标签区显示字段错误，不显示创建成功
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 提交中不可修改标签

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- GIVEN 创建请求正在提交 - WHEN 用户尝试打开标签选择或移除已选标签 - THEN 选择入口与移除动作均不可用，已选标签不被改写
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 编辑与重提不带初始标签

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户保存一般编辑或驳回重提 - THEN 请求不携带初始标签，既有标签关系与普通标记接口行为保持不变
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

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

### Requirement: 通知来源详情绑定原请求轮次与处理记录

#### Scenario: 从当前请求通知执行同意

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户从当前有效审核/关闭请求进入任务详情且具备合法处理资格 - THEN 使用既有审核操作区和确认交互，提交绑定原请求轮次；成功后展示服务端确认的处理人、时间及结果，不通过阅读通知模拟审核成功
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 旧请求页面遇到新轮次

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 用户从旧通知停留在任务详情，其他人已经处理并由创建者发起新轮次 - THEN 旧页面提交不会处理新轮次；冲突后重取通知与任务，显示旧请求结果并移除对应审核动作，不擅自换用新轮次重试
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 并发处理结果刷新

- Test/check:
  - [ ] python scripts/ci/run_checks.py frontend
- Assertion scope: 待核对该场景的具体定位与断言；对应合同为：- WHEN 另一人先完成同一请求，当前用户的提交被拒绝为状态冲突 - THEN 页面不显示本人的假成功，也不清除其他收件人的未读；刷新显示真实处理人和结果，可按通知来源返回
- Coverage note: 仅列现有套件入口，尚未确认具名场景映射；该条不表示已有完整覆盖或运行通过。

#### Scenario: 普通详情入口仍可处理

- Test/check:
  - [X] pandora_actions/test/field/task_detail/task_detail_controller_test.dart::严格上级接受：状态由服务端结果更新为进行中
  - [X] pandora_server/src/com/pandora/server/tests/NotificationMysqlTest.java::readingOneRecipientDoesNotReadOthersAndOrdinaryReviewClosesSharedRequest
- Assertion scope: 普通详情接受由服务端状态更新，普通审核也结案共享通知。

### Requirement: 查看型来源不升级为审核入口

#### Scenario: 查看变更通知时目标正在重审

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::通知实际返回链：列表、详情、任务、详情、列表、首页并更新已读
- Assertion scope: 查看型来源进入待审核任务时不显示同意动作，保留实际返回链。
