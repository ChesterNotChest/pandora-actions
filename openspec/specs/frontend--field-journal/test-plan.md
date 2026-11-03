# frontend--field-journal Test Plan

Spec: [spec.md](spec.md)

本台账为本轮增量映射。未受本轮影响的历史行保留为旧映射；受影响 Requirement 已改为标准 mapping-only，移除旧手工入口/历史入口行及运行结果台账。`[X]` 仅表示当前测试源码中的定位和断言已核对，不表示执行通过。

## 2026-10-24 评论不可删除增量

- 所有任务/日志评论（本人、他人及新发表）均无删除按钮、确认或客户端方法；canDelete已从模型和契约移除。
- annotation_sections_test.dart 的task/journal参数化场景验证加载及发表后无删除入口；原“本人删除”覆盖已退役，不再作为当前合同。
- 相关94项前端测试通过，包括评论、标签、任务详情页及日志全文页；并不把组件测试外推为窗口外日志/已关闭任务同屏评论的全部端到端覆盖。
- 后端不可删除合同和真实MySQL22项通过；详见[本轮验证](../../changes/archive/2026-10-24-make-comments-append-only/verification.md)。


## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 已保存日志提供独立评论区 | 窗口外历史正文只读但可以评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::task/journal本人及他人评论均无删除入口，新发表后仍不可删除<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖评论列表、发表与所有评论无删除入口；**未**建立窗口外 `JournalReadPage` 注入评论仓库的页面集成断言，也未验证评论不重触发报告。 |
| 日志支持共享多标签且不写入原文 | 日志标记与引用不同 | 部分覆盖 | [annotation_api_test.dart](../../../pandora_actions/test/api_field/annotation_api_test.dart)::标签资格与顺序来自服务端，标记不调用日志或任务保存<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | API 测试覆盖 TASK 标记路径与“不调用日志/任务保存”；组件测试覆盖 JOURNAL 只读顺序。**未**在真实 `FieldJournalPage` 中验证日志标签写入不增加引用、不改正文、不触发报告。 |

## 本轮同步映射（mapping-only）

### Requirement: 月历下方展示近三天日志摘要

#### Scenario: 近三天含未提交日期

- 今天缺失可新建；D-1/D-2 缺失经确认后可补写一次，补写成功后只读；历史列表保持只读，不新增补写入口。
- `journal_backfill_test.dart`：三日窗口、跨日仍在窗口内成功、越界/未来拒绝、按日期隔离草稿、失败保留输入、历史记录保留身份与引用，以及日期选择器和编辑页入口。
- `journal_api_test.dart`：按指定业务日期读取和保存，不把补写日期替换为今天。
- 不提供日志删除操作，移除该操作的恢复场景；评论仅可读取和发表、不可删除；标签自身的既有操作不变。

#### Scenario: 月初查看之前月份

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 跨月只补读一次并去重；近三天摘要不随浏览月份改变；旧月份响应不覆盖当前月。

### Requirement: 日志页眉日期与动作

#### Scenario: 创建今天日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::creation opens editor and saves existing date with same id
- Assertion scope: 页眉创建进入今天编辑器，已有记录更新同一 id。

#### Scenario: 跨日与返回

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::business day rollover refreshes today marker without moving browsed month
- Assertion scope: 计划断言跨业务日界刷新今天标志而不切走浏览月份。
- Coverage note: 当前没有该具名测试；保持 pending。

#### Scenario: 窄屏或字号放大

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::六周月份与返回本月按钮在窄屏放大字号下仍可达
- Assertion scope: 360×800/1.3 六周月份可切换，回到本月可达，日期与月份控制不溢出。

#### Scenario: 从日志页眉查找人员后返回

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 页眉唯一 person 动作为“人员查找”，不在页眉提供“查看下级日志”；打开共享 `PeopleLookupPage` 并使用注入的只读 repository/当前 SessionController；返回月历后保留原月份，`RecordingJournalNavigator` 未收到旧下级跳转；logout 关闭查找页、清空旧行并 invalidate repository。
- Coverage note: 未直接断言查找列表滚动位置；只实际覆盖 logout，未单独覆盖 A→B 换账号。该用例还包含人员行进入目标视图与返回查找层级的路径，映射见下一 scenario。

#### Scenario: 从日志人员查找进入人员视图

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志人员视图拒绝访问不显示目标数据且返回仍保留查找层级
- Assertion scope: 从日志查找进入部门并搜索后可点击人员，目标 `FieldPersonCalendarPage` 的 personId、会话与依赖正确；目标页返回后保留部门层级与搜索词，继续退出查找后月历仍保留原月份且无旧下级调用。拒绝日志读取时显示“没有访问权限”，资料卡、身份头与日志标记均不出现，查找页仍在目标页下并可返回。
- Coverage note: 未直接断言查找列表滚动位置，也未单独覆盖 A→B 换账号；拒绝路径在当前 main spec 中无独立 scenario，归入本 requirement 的服务端权限约束。

#### 正文动作约束补充映射（spec 未单列 Scenario）

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::日志页眉不含个人十大任务入口
  - [X] pandora_actions/test/field/navigation/field_page_router_test.dart::「个人十大任务」入口只在视图页眉，日志页眉不再提供
- Assertion scope: 日志月历页眉不提供个人十大任务入口，也不显示「切换到个人十大任务」；该入口只在视图页眉。
- Coverage note: 该约束来自「日志页眉日期与动作」Requirement 正文而非独立 Scenario；本次只核对映射，未重跑这组导航测试。

### Requirement: 上级查看下级日志列表

#### Scenario: 进入并查看下级日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::进入后才读取，按日期倒序显示姓名、职位与摘要
  - [X] pandora_actions/test/api_field/journal_api_test.dart::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要
  - [ ] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 页面进入后才读取、按日期倒序显示姓名/职位/摘要；API 路径与字段映射正确。页面测试直接挂载，不证明真实路由入口。
- Coverage note: 保留路由/深链进入的导航级用例仍 pending；旧页眉按钮不再是入口。

#### Scenario: 打开下级日志全文

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::点条目进入只读全文
  - [X] pandora_actions/test/field/journal/journal_read_page_test.dart::窗口外展示单一正文与引用任务，不提供修改入口
- Assertion scope: 点击条目发出对应 read 导航；全文页窗口外只读且无保存/重写入口。
- Coverage note: 返回列表滚动位置未在该测试中断言。

#### Scenario: 没有下级或下级无日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::没有可查看的下级日志时是空态，不是错误
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::空列表仍可按人员筛选并重置，条件从第一页生效
- Assertion scope: 空集合显示真实空态而非错误；空列表仍可筛选/重置并从第一页重查。

#### Scenario: 返回保留草稿

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 计划断言从下级日志真实路由返回后，月历草稿、引用和滚动位置保持。
- Coverage note: 该路由级用例尚未创建。

#### Scenario: 读取失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::读取失败可重试，重试后显示列表
- Assertion scope: 首次失败显示错误和重试；重试成功显示列表；空集合不被当作失败。

### Requirement: 已写日志阅读返回刷新月历

#### Scenario: 已写日志修改返回刷新

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::阅读返回后迟到响应在切换月份或页面卸载时不更新
- Assertion scope: 阅读 Future 未完成时月历不刷新；完成后仅当前页面/月份刷新摘要并保留选中。迟到响应/卸载保护尚未有具名断言。
- Coverage note: 第二个 `[ ]` 用例仍 pending；实现有 mounted/月份检查，但未作为执行证据。

## Current Mapping

### Requirement: 已保存日志提供独立评论区

#### Scenario: 窗口外历史正文只读但可以评论

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalReadOnlyStillAllowsComments
- Assertion scope: 历史日志可读、可发表评论，但无删除入口；正文、引用、标签无编辑入口；不重触发报告。

#### Scenario: 所有日志评论不可删除

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::task/journal本人及他人评论均无删除入口，新发表后仍不可删除
- Assertion scope: 本人、他人及新发表评论均无删除菜单/确认/客户端删除方法；旧接口、逻辑删除和兼容回退不可用。

#### Scenario: 当天日志尚未保存

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_read_policy_test.dart::unsavedTodayDoesNotSubmitComment
- Assertion scope: 无已保存 id 不发评论请求，不以日期/临时 id 冒充目标。

#### Scenario: 评论区布局与刷新

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留
- Assertion scope: 标题、刷新图标、细分隔线、输入框与列表同卡、字数与发表同行；提交互斥，失败保留输入。

#### Scenario: 新发表评论待分页

- Test/check:
  - [X] pandora_actions/test/field/annotations/annotation_sections_test.dart::日志新评论独立标记，刷新失败保留，翻页纳入服务端顺序且去重
- Assertion scope: 新评论以独立已发表标记暂存；加载到同 id 后移除且不重复，保持服务端顺序。

### Requirement: 日志支持共享多标签且不写入原文

#### Scenario: 日志标记与引用不同

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_read_policy_test.dart::todayTagEditDoesNotChangeBodyReferenceOrReport
- Assertion scope: 今天标签增删只调用标记接口，正文/引用/报告不变。

#### Scenario: 历史日志只读标签

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalJournalShowsTagsWithoutOrdinaryEditing
- Assertion scope: D-1/D-2 只展示原有标签，无普通增删入口，初始标签仍可见。

### Requirement: 日志按月查看历史

#### Scenario: 新增

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::newTodayJournalAppearsOnlyTodayEditable
- Assertion scope: 保存新正文后同一记录生效、保存勾禁用；计划断言新日志出现在对应月份月历/历史且仅当天可再编辑。
- Coverage note: 现有测试未断言新记录出现在对应月份月历。

#### Scenario: 按月查看历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 切换月份读取当前月并去重，旧响应不覆盖；摘要可进入阅读。
- Coverage note: 未单独点击“已写日期格”验证返回保留月份；该路径由阅读返回用例部分覆盖。

#### Scenario: 月历首页无查看全部

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 月历首页无 `journal-history-button`/“历史日志 · 查看全部”；切换月份和回到本月仍可用；历史列表读取次数为 0。

#### Scenario: 历史列表直接访问

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::历史列表进只读全文再返回：来源仍是历史列表，分页与滚动位置保留
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::空结果呈现真实空态，不填占位条目
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::首取失败：如实失败并可重试成功
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::historyPagesToEndWithoutDuplicates
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::historyEmptyFailureAndEndAreDistinct
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::historyOpensReadOnlyFullText
- Assertion scope: 通过 `/journal/history` 直接路由进入列表；分页、滚动、空态、失败和全文返回路径保持；历史条目只读，今天全文路由保留原编辑资格。
- Coverage note: 今天全文路由保留编辑资格未在历史列表用例中断言；未单独验证“深链 + 失败/结束”的所有组合。

#### Scenario: 未进入不预取历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::homeDoesNotPrefetchHistory
- Assertion scope: 月历首页 `historyCallCount==0`，切换月份后仍为 0，不呈现历史列表加载态。

### Requirement: 正文右上角文字保存仅在变动时启用

#### Scenario: 保存圆形入口与变动状态

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_editor_controller_test.dart::saveButtonOnlyForLegalDirtyTodayOrConfirmedBackfill
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::保存勾的启用与保存结果
  - [X] pandora_actions/test/field/journal/journal_visual_golden_test.dart::390×844 浅色：无取消入口，文字保存位于正文右上方
- Assertion scope: 合法且 dirty 才启用；改回原样/今天保存成功后灰显，D-1/D-2 补写成功后关闭；历史已有无保存；提交中不重复；布局不遮挡。正文卡右上角文字保存，语义节点按 canSubmit 提供点击；旧圆形及取消入口断言已按审阅移除，控制器基线恢复测试保留。

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyAndRefresh
- Assertion scope: 今天已有/缺失、D-1/D-2 已有/缺失分别进入正确入口，返回刷新月历且保留月份/选中日。

#### Scenario: 窗口外空日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::emptyOutsideWindowHasNoCreate
- Assertion scope: 窗口外/未来空日期无创建，无写请求。

#### Scenario: 六周小屏日期行可读且可滚动

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 360×800/1.3 六周月份日期行高度 >=48dp 且高于 1.0 普通屏，七列宽度均分（不要求 48dp 宽）；正文可滚动，PageHeader/底部导航固定，3 条摘要保留。
- Coverage note: 未单独断言日期文本为单行；该 THEN 片段仍缺直接断言。

#### Scenario: 普通屏保持一屏

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 430×932/1.0 五周 `maxScrollExtent<=0.1`，3 条摘要 hit-testable，底部导航贴底且页面无异常。
- Coverage note: 未单独断言 PageHeader 的固定位置；由该用例的普通屏一屏断言间接覆盖。

#### Scenario: 月历标记

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::savedDateFillTodayBorderSelectedState
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::selectedDateKeepsSemanticsWithoutRoundedFrameAndKeepsMarkers
- Assertion scope: 选中已写日期后保留唯一的 selected 语义；该日期格内只剩圆形 marker，所有 `DecoratedBox` 无圆角（`borderRadius == null`），不再有选中圆角矩形；已写 marker 实际填充为主题 `mint`，今天无日志 marker 实际带边框。旧用例同时断言已写/今天标志以及选中后今天标志仍保留。
- Coverage note: 未构造“另一日只有草稿”的专门夹具，因此草稿不产生已写填充只由月摘要来源约束，未作为该用例的直接断言；今天有日志时的实际边框 decoration 也未再读取，只由旧用例的 `hasJournal/isToday` 标志覆盖。

#### Scenario: 月份读取失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::monthFailureKeepsSkeletonAndRetry
- Assertion scope: 月历骨架保留，可重试错误，不把失败日期当未写。

### Requirement: 补写确认与成功后只读

#### Scenario: 确认补写

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndBecomesReadOnly
- Assertion scope: 确认框出现；确认后一次提交正文/引用/initialTagIds；成功后保存、取消、普通标签入口消失。

#### Scenario: 取消确认

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::cancelBackfillConfirmationKeepsDraftAndSendsNothing
- Assertion scope: 取消无写入，草稿和入口保持，不显示已保存。

#### Scenario: 补写成功后重开

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::reopenBackfilledDateShowsReadOnlyFullTextWithTags
- Assertion scope: 再次打开只有只读全文和已有标签，无修改/保存/取消/标签编辑。

#### Scenario: 已有历史日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance
- Assertion scope: 正文、引用、标签均只读，无伪可编辑控件。

#### Scenario: 历史并发冲突

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags
- Assertion scope: 409 后提示已有日志、读取先成功原文/标签、丢弃本页成功态，不覆盖服务端。

### Requirement: 补写与当天编辑的跨日规则

#### Scenario: 历史补写跨日仍在窗口

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::backfillAcrossMidnightInsideWindowCanSubmitOnce
- Assertion scope: 跨日后目标仍是新 D-2 时允许一次提交，成功后只读。

#### Scenario: 历史补写跨出窗口

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::backfillAcrossMidnightOutsideWindowKeepsDraft
- Assertion scope: 目标早于新 D-2 时不发写入，草稿保留并提示超窗。

#### Scenario: 今天编辑跨日

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::todayEditorAcrossMidnightDoesNotSilentlyBackfill
- Assertion scope: 跨日后不提交上一日，不自动转补写；提示载入今天并保留草稿。

### Requirement: 日志创建选择初始标签

#### Scenario: 创建时选择标签

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::createFormSendsSelectedExistingTagsWithJournal
- Assertion scope: 今天新建/历史确认补写均可选既有标签；请求带 initialTagIds；成功后历史只读，今天正常。

#### Scenario: 标签无效时整体保存失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::invalidInitialTagsShowFieldErrorAndNoFalseSuccess
- Assertion scope: 无效标签显示字段错误、保留草稿，不显示日志/标签保存成功。

#### Scenario: 更新不设置或清空初始标签

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::editingExistingTodayWithoutInitialTagsPreservesTags
- Assertion scope: 已有今天日志更新省略 initialTagIds，正文/引用保存，既有标签和顺序不变。

#### Scenario: 非创建携带初始标签被拒

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::existingJournalWithInitialTagsShowsConflict
- Assertion scope: 409 后显示冲突无成功，正文和既有标签不变。

### Requirement: 月历首页与按日编辑分区

#### Scenario: 首页月历替换编辑器

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState
- Assertion scope: 七列月历、已写浅绿填充、今天边框、选中状态；草稿不标已写。

#### Scenario: 按日期阅读与补写

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyBranches
- Assertion scope: 今天已有/缺失、D-1/D-2 已有/缺失、更早/未来分别进入正确入口。

#### Scenario: 按日编辑与唯一记录

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::todayEditUpdatesSameJournal
- Assertion scope: 保存今天已有日志更新同 id，不新建第二条；引用/报告/草稿规则不变。

#### Scenario: 返回保留月份与选中日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::returnKeepsMonthSelectedDateAndDraft
- Assertion scope: 从阅读/补写/编辑返回保留月份、选中日、未保存草稿，并重读该月摘要。

#### Scenario: 首页近三天摘要按日期状态打开

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::recentThreeDaySummaryUsesTodayBackfillReadOnlyBranches
- Assertion scope: 点击今天摘要进今天可编辑全文；D-1/D-2 缺失进确认补写；D-1/D-2 已有进只读全文；返回刷新摘要且保留浏览月份，未把所有摘要写成只读。

#### Scenario: 键盘或小屏或字号放大时的适配

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::smallScreenKeyboardAndTextScaleRemainReachable
- Assertion scope: 月历与编辑页可滚动，日期、正文和当前可用操作不被遮挡。

#### Scenario: 不新增底部顶层入口

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_shell_integration_test.dart::journalSubroutesDoNotAddSixthTab
- Assertion scope: 历史/编辑/阅读子页面下底部仍五入口，无第六栏。

## 2026-10-26 日志布局审阅映射

以下为测试源码映射，执行结果见 `openspec/changes/archive/2026-10-26-add-employee-calendar-and-system-audit/evidence/journal-layout-20261026.md`。

| Requirement | Scenario / 行为 | Test/check | 范围 |
|---|---|---|---|
| 正文右上角文字保存仅在变动时启用 | 保存圆形入口与变动状态（保留原场景标识，实际为文字保存） | `field_journal_page_test.dart`::保存勾的启用与保存结果；`journal_visual_golden_test.dart`::390×844 浅色：无取消入口，文字保存位于正文右上方 | 变动、改回原样、保存互斥、失败保留、报告状态；保存位置与底部留白。旧圆形及取消入口断言已按审阅移除，控制器基线恢复测试仍保留。 |
| 月历首页与按日编辑分区 | 返回保留月份与草稿 | `journal_calendar_page_test.dart`::cross-month recent summaries are deduplicated and independent of browsing month；`journal_calendar_policy_test.dart`::returnKeepsMonthSelectedDateAndDraft | 今天已有/缺失可编辑，D-1/D-2 已有只读、缺失确认补写；返回月历恢复可见并刷新，跨月数据去重；窗口外继续走阅读 Future。 |
| 日志页眉日期与动作 | 二级页面单行日期页眉 | `field_journal_page_test.dart`::独立编辑页保留正文引用与保存，不显示月历历史入口；本轮实际 Flutter 页面截图 | 返回键与日期同一行，不显示日志月历文字。截图使用本地样例，不代表后端联调。 |
| 日志支持共享多标签且不写入原文 | 两列胶囊与添加资格 | `annotation_sections_test.dart`::日志标签等宽两列，添加入口仍遵循权限且选择可用；::无编辑资格时仅展示标签，保持服务端顺序 | 两列等宽填满一行、右侧加号与选择入口；无权限时隐藏增删，服务端选择顺序保留。 |
| 已保存日志提供独立评论区 | 标题、刷新图标、细分隔线和内嵌发表框 | `annotation_sections_test.dart`::日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留 | 空新发表状态不崩溃，列表与输入同卡；字数与发表同行；失败保留草稿，无自动重发；任务目标仍保留原布局。 |
| 日志首页使用本人月历 | 普通屏保持一屏、窗口外空日期 | `journal_calendar_page_test.dart`::日格最低高度随字号增大，六周小屏滚动且普通屏一屏；::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写 | 56dp 网格摘要间距下保留三卡，按实际内边距核算高度；空日期提示不允许创建。居中位置另有实际截图。 |

## PR #45 review regression
- `field_journal_page_test.dart`: semantic save tap performs one write; unchanged, busy and saved states omit tap action.
- `annotation_sections_test.dart`: pending published marker survives refresh failure, paged results deduplicate and restore server order; task tags retain zero run spacing.
