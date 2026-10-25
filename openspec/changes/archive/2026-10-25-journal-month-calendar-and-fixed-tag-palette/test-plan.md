# Test Plan

## frontend--field-journal

### Requirement: 日志首页使用本人月历

#### Scenario: 按日期操作

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::creation opens editor and saves existing date with same id
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::written date opens read and return refreshes month while preserving it
- Assertion scope: 已有测试确认页眉创建进入编辑器且今天已有记录仍保存同一 id；跨月测试确认切换月份、跨月补读去重，并可从摘要进入只读全文。两者都没有点击“已写日期格”，也没有断言从阅读页返回后重新读取并保留月份。
- Coverage note: 已写日期进入全文与返回刷新仍是计划用例；该 `[ ]` 行尚未创建。

#### Scenario: 窗口外空日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写
- Assertion scope: 点击窗口外空日期后停留月历，显示“仅可补写今天、昨天和前天”的提示，不进入编辑器。

#### Scenario: 六周小屏日期行可读且可滚动

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 计划断言 360×800/1.3/六周下每个日期行纵向高度至少 48dp 且随文字尺度增长，日期单行不越界；七列只均分可用宽度（不要求 48dp 宽）；PageHeader/底部导航固定，正文可纵向滚动，摘要仍为 3 条。
- Coverage note: 现有临时 harness 已复现 9.607dp 的截图证据 `../visuals/journal_calendar_current_360x800_text130_aug2026.png`；该证据只用于诊断。具名测试尚未创建，保持 `[ ]`，不把它冒称已运行；截图不额外要求一组 golden 用例名。

#### Scenario: 普通屏保持一屏

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日格最低高度随字号增大，六周小屏滚动且普通屏一屏
- Assertion scope: 同一个计划测试还断言 430×932/1.0/五周无需正文滚动，PageHeader、底部导航和 3 条摘要同屏可见；不得用一律撑大或删减摘要来实现小屏滚动。
- Coverage note: 普通屏一屏与六周小屏滚动共用上述 `[ ]` 用例，尚未创建；没有额外的普通屏 golden 测试要求。

### Requirement: 月历下方展示近三天日志摘要

#### Scenario: 近三天含未提交日期

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日期单独一行，正文间隔12且最多两行，窗口外空日期不能补写
- Assertion scope: 已有测试确认近三天摘要正文最多两行、日期与正文间距至少 12dp，并确认窗口外空日期不进入编辑。现有 360/390/430 + 1.3 字号矩阵还断言旧历史按钮的位置，不能直接作为“入口已移除”的验证。
- Coverage note: 入口移除后的摘要/月份切换验证需改造现有矩阵。

#### Scenario: 月初查看之前月份

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 月初切换月份时近三天摘要继续保持当前业务日的今天/昨天/前天；跨月只读取相关月份一次；迟到的旧月份响应不能覆盖当前月份。

### Requirement: 日志页眉日期与动作

#### Scenario: 创建今天日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::creation opens editor and saves existing date with same id
- Assertion scope: 点击“创建日志”进入今天编辑器；保存已有日期复用同一记录 id，不新增重复日志。

#### Scenario: 跨日与返回

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::business day rollover refreshes today marker without moving browsed month
- Assertion scope: 计划断言应用恢复可见或跨业务日界后，今天边框更新、所浏览月份不被自动切走，仍只在三天窗口内允许补写。
- Coverage note: 现有页面没有跨业务日界后“不切走浏览月份”的具名断言；该 `[ ]` 行尚未创建。

#### Scenario: 窄屏或字号放大

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::六周月份与返回本月按钮在窄屏放大字号下仍可达
- Assertion scope: 360×800、1.3 字号下六周月份不溢出，上个月与“回到本月”可达，摘要底部不压过底部导航；没有断言页眉创建与人员两个动作的几何关系。
- Coverage note: 页眉唯一人员动作在放大字号下的位置仍需入口改造后的具名断言。

#### Scenario: 从日志页眉查找人员后返回

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 计划断言月历页眉只有创建日志和一个人员查找动作，`PaperGlyph.person` 只出现一次，tooltip/辅助技术名称为“人员查找”；点击后通过真实根 Navigator 打开同一 `PeopleLookupPage`，显式使用当前 `SessionController` 和注入的只读 `PeopleLookupRepository`；返回后仍停留原月份，不调用旧 `openSubordinates`、不产生人员选择或写请求；页面打开期间退出或换账号时立即关闭且不显示旧数据。
- Coverage note: 生产代码尚未改接，当前页眉旧动作为“查看下级日志”；该 `[ ]` 用例名尚未创建。不能把页面/API 测试当作入口级证据。

### Requirement: 上级查看下级日志列表

#### Scenario: 进入并查看下级日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::进入后才读取，按日期倒序显示姓名、职位与摘要
  - [X] pandora_actions/test/api_field/journal_api_test.dart::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要
  - [ ] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 页面测试确认进入页面后才读取、按业务日期倒序显示姓名/职位/摘要，本人日志不在替身列表；API 测试确认请求 `/api/journals/subordinates` 并映射姓名、职位和摘要。两者都没有验证新的“保留路由或既有入口进入”，旧页眉按钮路径不再作为入口证据。
- Coverage note: 下级列表不再从月历页眉快捷进入；保留路由/深链进入的路由级测试仍是计划用例，`[ ]` 行尚未创建。

#### Scenario: 打开下级日志全文

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::点条目进入只读全文
  - [X] pandora_actions/test/field/journal/journal_read_page_test.dart::窗口外展示单一正文与引用任务，不提供修改入口
- Assertion scope: 列表条目点击后发出对应 `read:<id>` 导航意图；全文页确认窗口外只读、没有修改/保存/重写入口且不触发写请求。没有断言从全文返回列表后的滚动位置。
- Coverage note: “返回回到列表原位置”仍缺导航级断言。

#### Scenario: 没有下级或下级无日志

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::没有可查看的下级日志时是空态，不是错误
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::空列表仍可按人员筛选并重置，条件从第一页生效
- Assertion scope: 空集合显示“暂无可查看的下级日志”而非错误；空列表仍可修改人员条件并从第一页重查、可重置筛选。

#### Scenario: 返回保留草稿

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_navigation_integration_test.dart::下级日志列表由保留路由直接进入并返回月历，保留草稿与位置
- Assertion scope: 计划断言从下级日志列表返回日志月历后，当天未保存草稿、已引用任务和页面位置保持；没有现成断言覆盖该路径。
- Coverage note: 该 `[ ]` 用例与“进入并查看下级日志”的保留路由用例同名计划，尚未创建。

#### Scenario: 读取失败

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_subordinate_page_test.dart::读取失败可重试，重试后显示列表
- Assertion scope: 首次读取失败显示错误和“重新读取”；失败状态不清空错误、不把空集合冒充成功；重试后显示下级列表且读取次数增加。

### Requirement: 日志按月查看历史

#### Scenario: 新增

- Test/check:
  - [X] pandora_actions/test/field/journal/field_journal_page_test.dart::输入新正文并保存：同一条生效，成功后保存勾禁用
- Assertion scope: 编辑页保存新正文后同一记录生效，保存勾回到禁用；未断言新记录在对应月份月历中的出现。
- Coverage note: 新增日志 → 月历可查仍缺端到端断言。

#### Scenario: 按月查看历史

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::cross-month recent summaries are deduplicated and independent of browsing month
  - [X] pandora_actions/test/field/journal/journal_calendar_page_test.dart::older month response cannot replace current month
- Assertion scope: 切换月份会重新读取该月与相关近三天月份；旧响应不能覆盖当前月；阅读入口可从摘要打开。没有断言“点击已写日期”或返回后重新读取并保留月份。
- Coverage note: 月历按月历史的主路径只部分覆盖；已写日期进入与返回保持月份仍待补测。

#### Scenario: 月历首页无查看全部

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar has no history view all and still browses months
- Assertion scope: 计划断言月历首页不存在“历史日志 · 查看全部”文本、按钮或同义入口，同时切换月份、回到本月和近三天摘要仍可用。
- Coverage note: 现有测试反而通过 `journal-history-button` 定位并点击旧入口；当前没有任何“入口不存在”的具名断言。

#### Scenario: 历史列表直接访问

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::进入后才读取，按日期倒序展示统一格式日期
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::点条目进入只读全文（复用同一只读视图）
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::空结果呈现真实空态，不填占位条目
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::首取失败：如实失败并可重试成功
  - [X] pandora_actions/test/field/journal/journal_history_page_test.dart::下一页失败：保留已加载内容、不显示为已到末尾
  - [X] pandora_actions/test/field/journal/journal_read_page_test.dart::窗口外展示单一正文与引用任务，不提供修改入口
- Assertion scope: 组件级历史页确认进入后才读取、日期倒序与统一格式、条目打开只读全文、空态、首取失败重试、下一页失败保留已加载内容且不误显示结束；全文页确认窗口外只读、没有修改/保存/重写入口且不触发写请求。
- Coverage note: 只覆盖历史页组件，不覆盖真实深链、路由进入或从全文返回；现有导航集成用例点击的是将被移除的首页入口，改造前不能作为本场景证据。

#### Scenario: 未进入不预取历史

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::journal calendar does not prefetch history list
- Assertion scope: 计划断言停留在月历首页时历史列表读取次数为零，且不呈现历史列表加载态。
- Coverage note: 现有 `field_journal_page_test` 只对独立编辑页断言 `historyCallCount == 0`，不是日志月历首页；该 `[ ]` 行尚未创建。

### Requirement: 已写日志阅读返回刷新月历

#### Scenario: 已写日志修改返回刷新

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::已写日期阅读修改返回后等待导航结束并刷新月历摘要，保留月份和选中
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::阅读返回后迟到响应在切换月份或页面卸载时不更新
- Assertion scope: 计划用可等待的阅读路由在返回后断言 `loadJournalMonth` 再次调用、近三天摘要显示修改后的正文，`_month` 与选中日期保持不变；迟到响应在月份切换或页面卸载后不得 setState/覆盖。
- Coverage note: 现有 `_openDate` 调用后立即返回，没有等待或刷新；两个 `[ ]` 用例名尚未创建。`JournalNavigator.openJournalRead` 当前返回 `void`，计划要求实现时改成可等待完成（或新增等价的 awaitable 路径），不改变阅读页作为根 Navigator overlay 的来源保留语义。

## frontend--field-navigation

### Requirement: 日志入口的两个面与入口方向

#### Scenario: 从视图页眉进入十大任务面

- Test/check:
  - [X] pandora_actions/test/field/journal/journal_flip_integration_test.dart::两面保活：日志页眉不再有入口，从十大任务面切回后草稿仍在
- Assertion scope: 测试直接驱动同一日志面控制器切到个人十大任务，确认另一面仍挂载、草稿保留、可从“切换到日志”返回；没有真实点击视图页眉的入口。
- Coverage note: 视图页眉点击进入仍缺入口级用例，现有测试覆盖的是面容器的保活/回落路径。

#### Scenario: 日志页眉不含任务入口

- Test/check:
  - [ ] pandora_actions/test/field/journal/journal_calendar_page_test.dart::日志正式入口唯一人员查找打开PeopleLookupPage，返回保留月份；退出/换账号关闭，不调用旧下级
- Assertion scope: 计划同时断言页眉不出现“切换到个人十大任务”或“查看下级日志”，只有一个“人员查找”动作；该测试也覆盖正式日志入口的打开、正常返回和退出/换账号关闭，现有 `field_journal_face_header_test` 的“日志面页眉增加「查看下级日志」”旧断言不能作为通过证据。
- Coverage note: 该 `[ ]` 用例名尚未创建；当前生产页眉仍是“创建日志 + 查看下级日志”。

#### Scenario: 从十大任务面回到日志

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_face_header_test.dart::日志面根没有切换入口，十大任务面根只有一条回到日志的动作
- Assertion scope: 十大任务面存在唯一的“切换到日志”动作，动作位于真实 PageHeader 内；点击后只改面，路由仍停在个人十大任务面，日志面可见。

#### Scenario: 动作有文字说明

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_journal_face_header_test.dart::日志面根没有切换入口，十大任务面根只有一条回到日志的动作
- Assertion scope: 该测试以 tooltip“切换到日志”定位回落动作，确认动作存在且位于页眉；未单独断言长按、悬停或首次呈现的说明文案。
- Coverage note: 文字说明的呈现方式没有独立测试，仅验证了 tooltip 标识。

## frontend--field-tag-management

### Requirement: 标签表单直接选择固定十二色

#### Scenario: 弹窗内选色

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::创始人在App从十二色创建标签并编辑
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::创建表单不读取全部颜色，十二色按四列三行直接展示
- Assertion scope: 创建/编辑都在原弹窗内完成；创建表单直接渲染 4 列、12 个色块，没有旧调色盘或 HEX 输入；未选色时创建禁用，选色后保存对应色值。
- Coverage note: 未在该用例中断言键盘/1.3 字号下的滚动布局；本映射不声称这些布局已被现有标签测试覆盖，需另行验证。

#### Scenario: 编辑已有标签

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::编辑非预设旧色：改名保留原色，主动选择后替换
- Assertion scope: 编辑旧非预设色时只改名称保留原色，主动选择预设色后才替换并保存。

#### Scenario: 取消或保存失败

- Test/check:
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::保存失败保留表单和颜色，删除必须确认影响
  - [X] pandora_actions/test/field/annotations/tag_management_test.dart::取消创建不保存名称或选色，下次打开重新选择
- Assertion scope: 保存失败保留名称与所选色；取消不保存名称/选色，重新打开回到未选择状态；删除有影响说明并要求确认。

#### Scenario: 保存中等待

- Test/check:
  - [ ] pandora_actions/test/field/annotations/tag_management_test.dart::保存中点击遮罩或系统返回不关闭，Completer完成后成功只生效一次并刷新父列表
  - [ ] pandora_actions/test/field/annotations/tag_management_test.dart::保存中阻断重复提交，失败保留表单和错误可重试，空闲取消不提交
- Assertion scope: 计划用 `Completer` 控制的保存 repository：请求未完成时点遮罩、系统返回和取消都不关闭弹窗，保存按钮不可再次触发；完成成功后弹窗关闭一次、父列表刷新且只反映一次结果；失败时弹窗、名称、颜色和错误仍在，可重试；空闲取消不调用保存。
- Coverage note: 现有标签测试的 repository 立即返回，没有保存中窗口，也没有外部 dismiss/back；两个 `[ ]` 用例名尚未创建。P3 的同 user 职位变更、语义合并、色板行高、旧非法色等仍是 PR 建议，不纳入本场景。
