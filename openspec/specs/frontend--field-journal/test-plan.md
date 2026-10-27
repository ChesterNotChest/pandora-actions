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
| 当天编辑与历史阅读分区 | 从历史列表返回保留草稿 | 未覆盖 | — | 没有从 `/journal/history` 真实返回日志主页面并断言草稿、引用与滚动位置的用例。 |
| 当天编辑与历史阅读分区 | 不新增底部顶层入口 | 未覆盖 | — | 没有对新增 `/journal/subordinates` 后底部导航仍为五个入口的直接断言。 |
| 已保存日志提供独立评论区 | 窗口外历史正文只读但可以评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::task/journal本人及他人评论均无删除入口，新发表后仍不可删除<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖评论列表、发表与所有评论无删除入口；**未**建立窗口外 `JournalReadPage` 注入评论仓库的页面集成断言，也未验证评论不重触发报告。 |
| 已保存日志提供独立评论区 | 当天日志尚未保存 | 未覆盖 | — | 代码仅在 `existingEntry.id` 存在时挂载评论区，没有“本地草稿无 id 时评论区不请求/不提交”的定向测试。 |
| 日志支持共享多标签且不写入原文 | 日志标记与引用不同 | 部分覆盖 | [annotation_api_test.dart](../../../pandora_actions/test/api_field/annotation_api_test.dart)::标签资格与顺序来自服务端，标记不调用日志或任务保存<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | API 测试覆盖 TASK 标记路径与“不调用日志/任务保存”；组件测试覆盖 JOURNAL 只读顺序。**未**在真实 `FieldJournalPage` 中验证日志标签写入不增加引用、不改正文、不触发报告。 |
| 近三天已有日志修改 | 历史正文修改 | 已覆盖 | [journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存<br>::昨日可修改，失败保留输入，报告失败仍保存并保留引用<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::近三天改写按原 id 提交并保留报告失败的已保存结果 | 页面测试今天/昨天可编辑、预填正文、保存后退出编辑、失败保留输入、报告失败仍保存；API 测试 PUT 原 id、只提交 content、保留结构化引用并解析 `saved=true`/报告失败。服务端窗口边界见 [backend--journal test-plan](../backend--journal/test-plan.md)。 |
| 近三天已有日志修改 | 窗口外只读 | 已覆盖 | [journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外全文只读 窗口外展示单一正文与引用任务，不提供修改入口<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::窗口外、未来或他人日志不提供修改 2026-08-29 00:00:00.000 true<br>::前天编辑跨零点超出窗口时不提交且保留输入 | 窗口外/未来/非本人不显示修改入口；编辑中跨零点越界时客户端不提交且保留输入。 |
| 当天编辑与历史阅读分区 | 从首页阅读日志并返回 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要复用全文路由并返回；全文页今天可修改。返回首页四宫格与位置由首页既有测试保护。 |

## 本轮同步映射（mapping-only）

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::creation opens editor and saves existing date with same id
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
- Assertion scope: 创建今天进入编辑器并更新同一 id；跨月切换读取保持近三天摘要；已写日期阅读返回后等待导航完成并刷新摘要，保留月份与选中。
- Coverage note: 未覆盖“近三天空日期进入按日补写”的独立路径。

#### Scenario: 窗口外空日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写
- Assertion scope: 点击窗口外空日期只提示可补写今天/昨天/前天，不进入编辑器。

#### Scenario: 六周小屏日期行可读且可滚动

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 360×800/1.3 六周日期行高度 >=48dp 且高于 1.0 普通屏，日期单行；七列均分宽度（不要求 48dp 宽）；正文可滚动，PageHeader/底导固定，3 条摘要保留。

#### Scenario: 普通屏保持一屏

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 430×932/1.0 五周 `maxScrollExtent<=0.1`，3 条摘要 hit-testable，页眉/底部导航固定。

### Requirement: 月历下方展示近三天日志摘要

#### Scenario: 近三天含未提交日期

- 缺失日志允许补写今天、昨天、前天；历史列表页增加补写入口，按目标日期读取并保存。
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
- Assertion scope: 页眉唯一 person 动作为“人员查找”，打开共享 `PeopleLookupPage`，使用注入 repository/当前 SessionController；返回保留月份，不调用旧 `openSubordinates`；logout 关闭并清空旧数据。
- Coverage note: 只实际覆盖 logout，未单独覆盖 A→B 换账号。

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

### Requirement: 日志按月查看历史

#### Scenario: 新增

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用
- Assertion scope: 编辑页保存新正文后同一记录生效、保存勾禁用。
- Coverage note: 未断言新记录出现在对应月份月历；该 THEN 部分仍缺端到端。

#### Scenario: 按月查看历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 切换月份读取当前月并去重，旧响应不覆盖；摘要可进入阅读。
- Coverage note: 未单独点击“已写日期格”验证返回保留月份；该路径由阅读返回用例部分覆盖。

#### Scenario: 月历首页无查看全部

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 月历首页无 `journal-history-button`/“历史日志 · 查看全部”；切换月份和回到本月仍可用，历史列表读取次数为 0。

#### Scenario: 历史列表直接访问

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::历史列表进只读全文再返回：来源仍是历史列表，分页与滚动位置保留
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::空结果呈现真实空态，不填占位条目
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::首取失败：如实失败并可重试成功
- Assertion scope: 通过 `/journal/history` 直接路由进入列表；分页、滚动、空态、失败和全文返回路径保持；首页不再暴露入口。
- Coverage note: 未单独验证“深链 + 失败/结束”的所有组合。

#### Scenario: 未进入不预取历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 月历首页 `historyCallCount==0`，切换月份后仍为 0，不呈现历史列表加载态。

### Requirement: 已写日志阅读返回刷新月历

#### Scenario: 已写日志修改返回刷新

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::阅读返回后迟到响应在切换月份或页面卸载时不更新
- Assertion scope: 阅读 Future 未完成时月历不刷新；完成后仅当前页面/月份刷新摘要并保留选中。迟到响应/卸载保护尚未有具名断言。
- Coverage note: 第二个 `[ ]` 用例仍 pending；实现有 mounted/月份检查，但未作为执行证据。

## 2026-10-26 日志布局审阅映射

以下为测试源码映射，执行结果见 `docs/validation/journal-layout-20261026.md`。

| Requirement | Scenario / 行为 | Test/check | 范围 |
|---|---|---|---|
| 正文右上角文字保存仅在变动时启用 | 保存圆形入口与变动状态（保留原场景标识，实际为文字保存） | `field_journal_page_test.dart`::保存勾的启用与保存结果；`journal_visual_golden_test.dart`::390×844 浅色：无取消入口，文字保存位于正文右上方 | 变动、改回原样、保存互斥、失败保留、报告状态；保存位置与底部留白。旧圆形及取消入口断言已按审阅移除，控制器基线恢复测试仍保留。 |
| 当天编辑与历史阅读分区 | 返回保留月份与草稿 | `journal_calendar_page_test.dart`::cross-month recent summaries are deduplicated and independent of browsing month | 近三天已有日志直接进入按日编辑器；返回月历恢复可见并刷新，跨月数据去重；窗口外继续走阅读 Future。 |
| 日志页眉日期与动作 | 二级页面单行日期页眉 | `field_journal_page_test.dart`::独立编辑页保留正文引用与保存，不显示月历历史入口；本轮实际 Flutter 页面截图 | 返回键与日期同一行，不显示日志月历文字。截图使用本地样例，不代表后端联调。 |
| 日志支持共享多标签且不写入原文 | 两列胶囊与添加资格 | `annotation_sections_test.dart`::日志标签等宽两列，添加入口仍遵循权限且选择可用；::无编辑资格时仅展示标签，保持服务端顺序 | 两列等宽填满一行、右侧加号与选择入口；无权限时隐藏增删，服务端选择顺序保留。 |
| 已保存日志提供独立评论区 | 标题、刷新图标、细分隔线和内嵌发表框 | `annotation_sections_test.dart`::日志评论区共用卡片，刷新为图标，输入框内字数及发表且失败保留 | 空新发表状态不崩溃，列表与输入同卡；字数与发表同行；失败保留草稿，无自动重发；任务目标仍保留原布局。 |
| 日志首页使用本人月历 | 普通屏保持一屏、窗口外空日期 | `journal_calendar_page_test.dart`::日格最低高度随字号增大，六周小屏滚动且普通屏一屏；::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写 | 56dp 网格摘要间距下保留三卡，按实际内边距核算高度；空日期提示不允许创建。居中位置另有实际截图。 |

## PR #45 review regression
- `field_journal_page_test.dart`: semantic save tap performs one write; unchanged, busy and saved states omit tap action.
- `annotation_sections_test.dart`: pending published marker survives refresh failure, paged results deduplicate and restore server order; task tags retain zero run spacing.
