# frontend--field-journal Test Plan

Spec: [spec.md](spec.md)

本台账为本轮增量映射。未受本轮影响的历史行保留为旧映射；受影响 Requirement 已改为标准 mapping-only，移除旧手工入口/历史入口行及运行结果台账。`[X]` 仅表示当前测试源码中的定位和断言已核对，不表示执行通过。

## 2026-10-24 评论不可删除增量

- 所有任务/日志评论（本人、他人及新发表）均无删除按钮、确认或客户端方法；canDelete已从模型和契约移除。
- annotation_sections_test.dart 的task/journal参数化场景验证加载及发表后无删除入口；原“本人删除”覆盖已退役，不再作为当前合同。
- 相关94项前端测试通过，包括评论、标签、任务详情页及日志全文页；并不把组件测试外推为窗口外日志/已关闭任务同屏评论的全部端到端覆盖。
- 后端不可删除合同和真实MySQL22项通过；详见[本轮验证](../../changes/archive/2026-10-24-make-comments-append-only/verification.md)。

## 本轮同步映射（mapping-only）

### Requirement: 月历下方展示近三天日志摘要

#### Scenario: 近三天含未提交日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
  - [X] pandora_actions/test/api_field/journal_api_test.dart::补写按指定日期读取和保存，不替换成今天
- Assertion scope: 月历显示近三天已提交摘要与未提交提示；长内容在最后可见行省略；窗口外空日期不能补写；按月历史仍可浏览；接口按指定业务日期读写，不替换成今天。
- Coverage note: 主规格本场景不要求「补写成功后只读」，旧台账该描述已删除；补写后的编辑窗口由 `backend--tag-target` 的 24 小时规则决定。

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
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::business day rollover refreshes today marker without moving browsed month
- Assertion scope: 恢复前台后跨月业务日界，保持原浏览月，重读新今天所在月；回到本月后今天标记为新日期。

#### Scenario: 窄屏或字号放大

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::六周月份与返回本月按钮在窄屏放大字号下仍可达
- Assertion scope: 360×800/1.3 六周月份可切换，回到本月可达，日期与月份控制不溢出。

#### Scenario: 页眉不提供员工视图入口

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 日志月历页眉动作集合恰好为「创建日志」，且没有「人员查找」与「查看下级日志」入口。
- Coverage note: 视图侧人员查找入口与人员视图路径由 `frontend--field-calendar` 的「视图页眉提供人员查找入口」映射覆盖。

### Requirement: 上级查看下级日志列表

#### Scenario: 进入并查看下级日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::进入后才读取，按日期倒序显示姓名、职位与摘要
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 下级路由进入前不读取，进入后读取姓名、职位和摘要，返回原浏览月且正文及引用草稿保持。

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
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 真实壳内路由返回原月历，仍显示进入前月份，草稿正文及引用不变。

#### Scenario: 读取失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::读取失败可重试，重试后显示列表
- Assertion scope: 首次失败显示错误和重试；重试成功显示列表；空集合不被当作失败。

### Requirement: 已写日志阅读返回刷新月历

#### Scenario: 已写日志修改返回刷新

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::阅读返回后迟到响应在切换月份时不更新
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::阅读返回后迟到响应在卸载页面时不更新
- Assertion scope: 阅读返回后刷新当前月份摘要；切换月份或卸载页面时不接受旧来源的迟到返回。

## Current Mapping

### Requirement: 日志页眉日期与动作

#### Scenario: 二级页面单行日期页眉

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::离开再返回可见范围会刷新，页眉日期仍是唯一且正确
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::无取消按钮；编辑正文与引用可保存同一记录
- Assertion scope: 编辑页页眉日期唯一，编辑正文和引用只保存原记录，取消入口缺失。
- Coverage note: 返回按钮与日期的逐像素对齐未单独断言。

### Requirement: 已保存日志提供独立评论区

#### Scenario: 窗口外历史正文只读但可以评论

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalReadOnlyStillAllowsComments`
- Assertion scope: 历史日志显示只读正文与已有标签、没有「修改日志」入口，同时保留评论输入与「发表」动作。
- Coverage note: 用例以已超过24小时的创建时刻展示只读；「不能删除评论」由 `annotation_sections_test.dart` 的删除入口用例覆盖，「重触发报告」未断言。

#### Scenario: 所有日志评论不可删除

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::journal本人及他人评论均无删除入口，新发表后仍不可删除`
- Assertion scope: 本人与他人的已加载评论都不出现「删除」文案，新发表成功后仍不出现删除入口。
- Coverage note: 「不提供旧接口、逻辑删除或兼容开关回退」无客户端断言，只由不存在客户端删除方法间接保证。

#### Scenario: 当天日志尚未保存

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::unsavedTodayDoesNotSubmitComment`
- Assertion scope: 当天只有本地草稿时，页面渲染正文输入但不出现评论输入与「发表」。
- Coverage note: 只断言界面没有评论入口，未在请求侧断言不会用日期或临时 id 冒充目标。

#### Scenario: 评论区布局与刷新

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留`
- Assertion scope: 显示「评论区」标题且不显示「发表评论」标题；刷新为图标按钮（辅助技术名称「刷新评论」）；列表含分隔线；框内显示 4/1000000 且与「发表」同行；提交失败保留输入。
- Coverage note: 「标题与刷新按钮同排」「输入框与列表同属一张卡片」「分隔线为灰色细线」三项未断言，映射依据是上列文本、图标与同行关系。

#### Scenario: 新发表评论待分页

- Test/check:
  - [X] `pandora_actions/test/field/annotations/annotation_sections_test.dart::日志新评论独立标记，刷新失败保留，翻页纳入服务端顺序且去重`
- Assertion scope: 新评论显示「已发表」独立标记，刷新失败后仍保留；加载到同 id 后标记消失、按服务端顺序排列且不重复。

### Requirement: 日志支持共享多标签且不写入原文

#### Scenario: 日志标记与引用不同

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::todayTagEditDoesNotChangeBodyReferenceOrReport`
- Assertion scope: 窗口内通过「添加标签」只走标记，保存计数仍为 0，正文不变，页面仍保留修改入口。
- Coverage note: 用例显式提供窗口内创建时刻；未在请求侧断言「不增加任务引用」与「不启动报告」，只断言没有保存写入且正文不变。

#### Scenario: 历史日志只读标签

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance`
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::historicalJournalShowsTagsWithoutOrdinaryEditing`
- Assertion scope: 窗口外历史日志不显示正文输入、保存按钮、「选择标签」与「保存日志」；已保存标签以文本呈现，且不出现「添加标签」与「修改日志」入口。
- Coverage note: 页面夹具显式保留已满24小时的创建时刻，领域边界由 `journal_domain_test.dart::旧创建时刻超过24小时时不可编辑` 补充。

### Requirement: 日志按月查看历史

#### Scenario: 新增

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::creation opens editor and saves existing date with same id
- Assertion scope: 月历创建后再次进入同日只更新同一个 id，不重复建记录。

#### Scenario: 按月查看历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
- Assertion scope: 点击已写日期打开全文，阅读返回刷新摘要并保留月份与选中日期。

#### Scenario: 月历首页无查看全部

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 月历无查看全部入口，月份浏览仍可用。

#### Scenario: 历史列表直接访问

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::历史列表进只读全文再返回：来源仍是历史列表，分页与滚动位置保留
- Assertion scope: 真实历史路由分页至第二页，打开窗口外只读全文，返回保持来源、页数与滚动位置。
- Coverage note: 窗口内全文编辑由补写的本人日志在创建后24小时内可从全文编辑覆盖。

#### Scenario: 未进入不预取历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState
- Assertion scope: 首页展示月历，historyCallCount 为 0。

### Requirement: 正文右上角文字保存仅在变动时启用

#### Scenario: 保存圆形入口与变动状态

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::初始无改动时保存禁用，输入后启用，改回原文再次禁用`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::保存中显示进度并禁止重复提交`
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用`
- Assertion scope: 只有存在未保存变动时保存启用；改回原样禁用；保存中显示进度且不重复提交；保存成功后保存勾禁用。

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyAndRefresh
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::emptyOutsideWindowHasNoCreate
- Assertion scope: 今天已有进入编辑，历史已有进入全文，近两日缺失进入补写；窗口外空日期只说明限制。

#### Scenario: 窗口外空日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写`
- Assertion scope: 窗口外空日期只提示不可补写，不提供创建入口。

#### Scenario: 六周小屏日期行可读且可滚动

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏`
- Assertion scope: 日期行高度随字号增大，六周月份在小屏可纵向滚动。

#### Scenario: 普通屏保持一屏

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏`
- Assertion scope: 五周月份在普通屏保持一屏，不需要正文滚动。

#### Scenario: 月历标记

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::savedDateFillTodayBorderSelectedState`
- Assertion scope: 已保存日期有填充、今天有边框、选中态不显示圆角框，草稿不计为已写。

#### Scenario: 月份读取失败

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::monthFailureKeepsSkeletonAndRetry`
- Assertion scope: 读取失败保留骨架并显示可重试错误，不把失败日期显示成未写。

### Requirement: 补写与当天编辑的跨日规则

#### Scenario: 历史补写跨日仍在窗口

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿`
- Assertion scope: 跨日后目标日仍在新业务日的 D-2 时提交一次成功并写入该日期。
- Coverage note: 补写响应保留创建时刻，成功后仍可编辑；第二次更新仍保持原 id。

#### Scenario: 历史补写跨出窗口

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写跨日仍在窗口可提交一次，跨出窗口不发写入且保留草稿`
- Assertion scope: 跨日后目标日期早于新业务日 D-2 时不发写入，草稿保留。

#### Scenario: 今天编辑跨日

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_cross_day_policy_test.dart::今天打开的已有日志跨午夜后仍在24小时窗口内按原id保存
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::跨日但创建未满24小时仍编辑原日志，不新建今天记录
- Assertion scope: 已有日志跨午夜但未满24小时按原 id 更新，原业务日和创建时刻不变，不创建今天副本。

### Requirement: 日志创建选择初始标签

#### Scenario: 创建时选择标签

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndKeepsEditWindow
- Assertion scope: 创建时只提交一次正文与两个初始标签，保存后保留创建后24小时编辑窗口。

#### Scenario: 标签无效时整体保存失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::invalidInitialTagsShowFieldErrorAndNoFalseSuccess
- Assertion scope: 初始标签失败返回字段错误，草稿保留且不呈现保存成功。

#### Scenario: 更新不设置或清空初始标签

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::editingExistingTodayWithoutInitialTagsPreservesTags
- Assertion scope: 更新已存日志不可再选初始标签，写入 initialTagIds 为 null，正文正确。
- Coverage note: 标签持久化顺序由 backend--journal 的初始标签事务用例覆盖。

#### Scenario: 非创建携带初始标签被拒

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags`
- Assertion scope: 已存在日志收到 409 后重新读取服务端数据，不显示保存成功。

### Requirement: 月历首页与按日编辑分区

#### Scenario: 首页月历替换编辑器

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::homeShowsMonthMarkersTodayBorderAndSelectedState`
  - [X] `pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写`
- Assertion scope: 首页直接渲染七列月历、已保存填充与今天边框、选中态；首页不展开大编辑区，窗口外空日期不提供创建。

#### Scenario: 按日期阅读与补写

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_policy_test.dart::dateTapFollowsTodayBackfillReadOnlyAndRefresh
  - [X] pandora_actions/test/field/journal/journal_read_policy_test.dart::补写的本人日志在创建后24小时内可从全文编辑
- Assertion scope: 已有日期进入全文并按创建时刻决定编辑资格；空日期按 D/D-1/D-2 选择新建或补写。

#### Scenario: 按日编辑与唯一记录

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::todayEditUpdatesSameJournal`
- Assertion scope: 保存窗口内已有日志更新同一 id，不新建第二条。

#### Scenario: 返回保留月份与选中日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::returnKeepsMonthSelectedDateAndDraft`
- Assertion scope: 返回月历保留浏览月份、选中日期与按日草稿，并重新读取该月。

#### Scenario: 首页近三天摘要按日期状态打开

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::recentThreeDaySummaryUsesTodayBackfillReadOnlyBranches`
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::tappingYesterdayWithoutJournalOpensBackfillForm`
- Assertion scope: 点击近三天摘要中的「昨天」「前天」分别调用 `openJournalRead`（`read:yesterday` / `read:daybefore`）；点击「今天」后出现 `JournalEditorPage`；昨天没有日志时点击进入编辑器页。
- Coverage note: 第一行只断言路由调用与编辑器页类型，未渲染只读全文、未区分补写表单与普通编辑器、未断言返回后刷新摘要与窗口内外分支。

#### Scenario: 键盘或小屏或字号放大时的适配

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_calendar_policy_test.dart::smallScreenKeyboardAndTextScaleRemainReachable`
- Assertion scope: 小屏、键盘弹出与大字号下月历与编辑页可滚动，日期与操作可达。

#### Scenario: 不新增底部顶层入口

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::引用任务进任务详情再返回：详情 push 在外壳之上，来源与草稿都保留
- Assertion scope: 五分支真实壳保持原日志来源，任务详情在根 Navigator 打开后返回，未新增分支。

### Requirement: 补写确认与建后编辑窗口

#### Scenario: 确认补写

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::confirmBackfillSubmitsOnceWithTagsAndKeepsEditWindow`
  - [X] `pandora_actions/test/field/journal/journal_backfill_test.dart::补写语义保存先确认再写入`
- Assertion scope: 保存前出现确认弹窗（标题「确认补写历史日志？」，正文含「保存后 24 小时内仍可编辑」）且 `saveCount` 为 0；确认后只写入一次，初始标签随首次保存提交，成功后显示「补写成功，已保存。」。
- Coverage note: 创建和更新夹具均保留真实创建时刻；窗口内再次更新由 `backfilledEntryStaysEditableWithinWindow` 覆盖。

#### Scenario: 取消确认

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::cancelBackfillConfirmationKeepsDraftAndSendsNothing`
- Assertion scope: 取消后 `saveCount` 为 0，正文草稿保留，不进入只读视图。

#### Scenario: 补写成功且在窗口内

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::backfilledEntryStaysEditableWithinWindow`
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::补写日期跨到三天前仍可按创建时刻在窗口内保存`
  - [X] `pandora_actions/test/field/journal/journal_read_policy_test.dart::补写的本人日志在创建后24小时内可从全文编辑`
- Assertion scope: 替身回传创建时刻且未满 24 小时时，补写成功后页面保留正文输入与保存勾；修改后再保存记录数仍为 1 且正文更新；业务日期跨到 D-3 后仍可保存；全文页显示修改和标签入口。
- Coverage note: 全文页用例断言标签入口，未断言标签增删结果。补写响应保留创建时刻，编辑资格只按创建后24小时判定。

#### Scenario: 创建时刻缺失不猜测编辑资格

- Test/check:
  - [X] pandora_actions/test/api_field/journal_api_test.dart::已有日志缺少创建时刻时报错而非按今天放行
  - [X] pandora_actions/test/field/journal/journal_domain_test.dart::缺少创建时刻或创建时刻晚于当前瞬时都不可编辑
- Assertion scope: 完整日志响应缺少创建时刻则读取失败，无日期推测或今天放行；领域判据同样拒绝缺失和未来时刻。

#### Scenario: 超过建后 24 小时

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_backfill_policy_test.dart::existingHistoricalEntryHasNoEditOrTagAffordance
  - [X] pandora_actions/test/field/journal/journal_domain_test.dart::旧创建时刻超过24小时时不可编辑
- Assertion scope: 页面构造满24小时日志并隐藏编辑和标签维护入口；领域判据在24小时边界拒绝，早一秒仍允许。

#### Scenario: 历史并发冲突

- Test/check:
  - [X] `pandora_actions/test/field/journal/journal_backfill_policy_test.dart::conflictReloadsWinnerAndDiscardsBodyReferencesAndTags`
- Assertion scope: 收到 409 后控制器转为只读、草稿换成先成功的正文与引用、初始标签清空，本页输入不覆盖服务端，不显示保存成功。
- Coverage note: 该行是控制器级用例，页面级「该日期已有日志」提示文案与重新读取后的标签展示都未断言。

### Requirement: 编辑器内可切换今天与近两日

#### Scenario: 切换到昨天

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::编辑器内三日切换只换目标日且保留今天草稿`
- Assertion scope: 编辑器内点按「昨天」后页眉日期变为昨天、正文清空，`saveCount` 仍为 0；点回「今天」后页眉恢复、今天的草稿正文恢复。
- Coverage note: `journal-initial-tags` 在今天创建表单同样渲染，不作为「补写表单」的排他证据，本行也不断言它；未逐一点按「前天」，未断言目标日已有日志时的载入分支。

#### Scenario: 切换到已有日志的日期

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::编辑器内切到昨天已有日志时载入对应正文`
- Assertion scope: 编辑器内切到已有日志的日期且窗口内时载入可编辑正文，超窗时载入只读正文与标签。
- Coverage note: 首页摘要的只读全文路由由单独用例覆盖。

### Requirement: 保存成功与报告生成状态分离

#### Scenario: 报告后台生成中

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::报告生成中但原文已保存：正文保留，保存勾灰显并提示生成中`
- Assertion scope: 提示已保存与生成中，正文保留，保存勾灰显，不出现「已生成」。

#### Scenario: 报告任务提交失败

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::报告失败但原文已保存：分别反馈且不保留 dirty`
- Assertion scope: 原文保留并提示已保存、报告未开始，保存结果不改判失败。

#### Scenario: 保存后不丢正文

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::保存中显示进度并禁止重复提交`
- Assertion scope: 保存期间互斥、正文与引用保留，基线按已保存内容更新。
- Coverage note: 该用例只覆盖提交中的互斥与保留，没有单独断言「保存成功后基线更新」，由「初始无改动时保存禁用」的保存后灰显间接覆盖。

#### Scenario: 不伪造已生成

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::报告生成中但原文已保存：正文保留，保存勾灰显并提示生成中
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::报告失败但原文已保存：分别反馈且不保留 dirty
- Assertion scope: 生成中和失败分别显示服务端状态，原文均保留且不会重复保存。

### Requirement: 日志只有单一正文

#### Scenario: 日志内容构成

- Test/check:
  - [X] `pandora_actions/test/field/journal/field_journal_page_test.dart::日期只出现一次且实际位于页眉，正文只有一个输入区`
  - [X] `pandora_actions/test/field/journal/journal_editor_controller_test.dart::当天已有日志：单一正文预填，未改动时保存禁用`
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::无引用时仍以无标题正文保存并可 roundtrip`
- Assertion scope: 编辑器只有一个正文输入区，不渲染「当天工作」「后续计划」两个字段区；已有日志以单一正文预填；保存编码不写入这两个固定标题。

#### Scenario: 已有分段内容兼容

- Test/check:
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::两段旧原文无损合并为单一正文，plan 与引用都不丢`
  - [X] `pandora_actions/test/api_field/journal_content_codec_test.dart::普通旧原文/仿标记整篇作为正文，不被固定标题拆分`
  - [X] `pandora_actions/test/field/journal/journal_read_controller_test.dart::读取成功：得到原文，且只发生读取（无任何写入）`
- Assertion scope: 旧 v1 两段原文按原顺序合并为同一篇正文且旧计划文字与引用均保留；无法识别的旧原文整篇作为正文不被标题拆分；读取旧内容只发生读取、不发生写入。
- Coverage note: 后端原文始终只有 `content` 单字段，两侧用例覆盖编码合并与只读读取；旧内容在 24 小时窗口内仍可编辑由「补写确认与建后编辑窗口」的场景覆盖。

### Requirement: 下级日志筛选控件

#### Scenario: 空结果后改筛选

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::空列表仍可按人员筛选并重置，条件从第一页生效
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::切换筛选后旧请求不能覆盖新结果
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::320宽放大文字时筛选控件可换行且不溢出
  - [X] pandora_actions/test/api_field/journal_api_test.dart::下级日志人员和日期筛选使用服务端参数而非当前页过滤
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::读取失败后筛选控件仍可用
- Assertion scope: 空态下仍可输入人员关键词并应用，请求从 offset 0 开始；重置后 creatorKeyword/start/end 均为 null；旧筛选响应不能覆盖新结果；320 宽 1.6 字号下开始/结束日期控件仍存在且无溢出异常；API 用例断言 creatorKeyword/start/end/page 走服务端查询参数。
- Coverage note: 日期范围的实际选择/应用、逆序日期提示和分页刷新保留条件没有单独断言；读取失败后的人员筛选、日期入口与第一页重读由新增用例断言。

### Requirement: 「日志」指个人日志而非运行日志

#### Scenario: 命名不冲突

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::进入后才读取，按日期倒序显示姓名、职位与摘要
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志页眉只保留创建日志，不提供人员查找或下级日志入口
- Assertion scope: 个人业务页使用日志及下级日志文案；后台运行日志不作为本页业务数据。

### Requirement: 每人每天一条

#### Scenario: 同一天再次进入

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalRecentEditTest.java::todayCreateAndUpdateReuseOneRow
- Assertion scope: 保存后仍落在同一条记录（不新建第二条）；服务端当天创建与更新复用同一行。
- Coverage note: 未直接模拟「已有当日日志时再次进入页面」，由同一条生效与后端唯一行为联合保证。

### Requirement: 引用入口使用紧凑胶囊

#### Scenario: 小外框仍容易点按

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_reference_section_test.dart::引用任务入口保留44dp命中且放大字号不裁切
- Assertion scope: 320 宽、1.6 倍字号时引用入口宽高至少 44dp，可命中且点击只触发一次。

### Requirement: 可以关联任务

#### Scenario: 引用条数变化不改变布局

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::引用很多时 Tag 区限高并可滚动，正文卡和保存勾仍在
  - [X] pandora_actions/test/field/journal/journal_reference_section_test.dart::空态与有引用时内容区同高、空态有友好说明且不新增按钮
- Assertion scope: 空态、少量与大量引用保持同一高度；超出时区内滚动，正文、保存与历史入口位置不变。
- Coverage note: `journal_reference_visual_audit_test.dart::360×800 / 1.3 / light：区内滚动后高度不变` 是视觉审计，只作辅助证据，不计入本场景覆盖。

#### Scenario: 引用任务

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::引用任务打开全屏选择页；取消不改草稿，确认只更新草稿
- Assertion scope: 引用从全屏选择页完成，确认后任务进入当天草稿。
- Coverage note: 未直接断言「与原任务保持关联」，该关系由后端引用写入与读取接口覆盖。

#### Scenario: 引用选择确认与取消

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::引用任务打开全屏选择页；取消不改草稿，确认只更新草稿
  - [X] pandora_actions/test/field/journal/journal_task_picker_controller_test.dart::确认只回写草稿集合，不代表已保存
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::引用任务进任务详情再返回：详情 push 在外壳之上，来源与草稿都保留
- Assertion scope: 确认只更新草稿不保存日志；取消保持原引用与正文；从引用进入任务详情返回后草稿仍在。

#### Scenario: 已选可见与长名称可读

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::引用 Tag 长名可横向查看，移除按钮有语义与足够命中
  - [X] pandora_actions/test/field/journal/journal_task_picker_controller_test.dart::跨分页保留勾选，且已勾选条目的展示数据随候选刷新
- Assertion scope: 长名称可横向完整查看且不缩小字号；跨分页勾选保留，顶部已选名单可见。

### Requirement: 新日志带入当天覆盖的每日事项

#### Scenario: 跨天事项覆盖当天

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_daily_page_integration_test.dart::日志页面通过运行时依赖读取覆盖当天的事项
- Assertion scope: 日志页面按运行时依赖读取覆盖当天的事项。
- Coverage note: 未直接断言「新建日志正文自动包含该事项的一行」，现有用例只证明当天覆盖事项被读取。

### Requirement: 日志标签支持独立排序

#### Scenario: 新建与编辑拖动日志标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_reorder_test.dart::日志标签拖动
  - [X] pandora_actions/test/field/journal/journal_initial_tags_test.dart::createFormSendsSelectedExistingTagsWithJournal
  - [X] pandora_server/src/com/pandora/server/tests/integration/AnnotationMysqlTest.java::manualOrderPersistsForTasksAndJournalsWithoutChangingTheirBusinessState
- Assertion scope: 新建选择器上报拖动后的列表，创建表单断言保存一次且携带按选择顺序排列的初始标签；已有日志独立写重排顺序，MySQL 再读得到该顺序且正文不变。
- Coverage note: 拖动及实际日志创建请求分开验证，未将两步合为一个端到端测试，也未直接断言创建后没有另发标签接口。
