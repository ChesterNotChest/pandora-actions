# Test Plan

<!-- Mapping only, not execution. [X] means the existing test was read and its declared
     assertions match; [ ] means unconfirmed or no adequate evidence. -->

## frontend--field-calendar

### Requirement: 视图呈现的内容为任务

#### Scenario: 某日的日视图内容

- Test/check:
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::日视图可看到该日完整任务，包含月格中未显示的任务
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::只包含归属所选日期的任务，不含其它日期任务
- Assertion scope: 日视图显示所选日期的完整任务，包含月格未显示项；其它日期任务不出现。

#### Scenario: 只出现我参与且已通过的任务

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 1 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::本人创建且本人关联的任务保留在日历结果中
- Assertion scope: 请求 `status` 恰为 `IN_PROGRESS/TO_BE_CLOSED/CLOSED` 且 `associatedOnly=true`；本人创建且本人关联的任务仍保留在结果中。
- Coverage note: 该映射证明客户端请求过滤合同，不证明服务端实际只返回该集合；没有伪造服务端响应来验证“只出现”结果。`待关闭保留在...` 是 `calendar_api_test.dart:54-56` 双层循环生成的运行时名称（personId=null/77，days=1/7/31），文件内是模板字符串。

#### Scenario: 自己创建且自己也被关联

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::本人创建且本人关联的任务保留在日历结果中
- Assertion scope: 同一任务 creatorId 与当前用户关联同时成立时仍进入日历结果，`total` 为 1。
- Coverage note: 用例夹具设置 `creatorId=42`（与测试当前用户一致）并断言请求带 `associatedOnly=true`；夹具没有单独的关联字段，“也关联本人”是从请求合同推断，不是响应中观察到的第二条关联记录。

#### Scenario: 审批通过后进入视图

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_layout_test.dart::进行中先于已关闭，即使已关闭任务截止时间更近
  - [ ] pandora_actions/test/field/calendar/calendar_approval_transition_test.dart::approvalTransitionRefreshesCalendarVisibility — 计划中，文件尚未创建
- Assertion scope: 已关闭任务可参与日历布局排序，证明 CLOSED 不是布局层排除状态。
- Coverage note: 现有布局用例只证明 CLOSED 任务能进入布局；审批动作、服务端状态变更和重新读取后的可见性没有端到端用例。计划中的 `calendar_approval_transition_test.dart` 尚未创建，故保持未勾选，不能把本行当作已覆盖。

#### Scenario: 关闭审核期间仍可见

- Test/check:
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 1 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在本人日历 31 天查询中
  - [X] pandora_actions/test/api_field/calendar_api_test.dart::待关闭保留在人员详情日历 1 天查询中
- Assertion scope: 1/7/31 天及人员详情请求均包含 `TO_BE_CLOSED`，不排除待关闭；响应中的待关闭任务保留 `TaskStatus.toBeClosed`，total 不丢失。
- Coverage note: 测试名由 `calendar_api_test.dart:54-56` 的 personId/days 循环生成；本行使用运行时名称，文件内模板为 `待关闭保留在${personId == null ? '本人' : '人员详情'}日历 $days 天查询中`。这些是静态请求/响应映射，不覆盖“进行中 → 待关闭”“关闭被驳回 → 进行中”“审批通过 → 已关闭”的状态转换，也不覆盖刷新后月/周/日视图重新读取的可见性；不能把本行当作完整状态流转证明。

#### Scenario: 全部被过滤时保持空态

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_controller_test.dart::该日没有任务：空状态而不是失败或加载中
  - [X] pandora_actions/test/field/calendar/field_calendar_page_test.dart::该日没有任务时呈现空状态，不用其它日期任务或占位条目填充
- Assertion scope: 无任务时 controller 进入真实空态；页面显示「这一天没有任务」，不显示重试、不混入其他日期任务。
- Coverage note: 两个用例只构造“完全没有任务”或“任务在其它日期”的夹具；没有在空态夹具中混入仅本人创建未关联、待审核或已驳回任务，因此不证明这三类被排除后的空态。排除集合的请求过滤另见本计划“只出现我参与且已通过的任务”，不是本场景的页面级证明。

### Requirement: 任务名称不拼接展示前缀

#### Scenario: 保留真实名称

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::390×844 浅色：状态、起止与发起/接收层级完整
- Assertion scope: 日卡显示真实任务名「需求评审」；状态作为独立文字「进行中」出现在同一卡片内，不拼进名称；待审核、已驳回不出现，待关闭独立显示。

#### Scenario: 效果图沿用真实任务集合

- Test/check:
  - [X] pandora_actions/test/field/calendar/calendar_visual_fixture_contract_test.dart::日历视觉夹具仅使用实际视图允许的任务状态
- Assertion scope: 日历视觉夹具的状态仅允许 `ongoing/toBeClosed/closed`，待审核与已驳回只作为排除边界输入，不作为截图中的可显示任务。
- Coverage note: 该用例只检查八个具名日历夹具函数的状态集合，不检查任务名称来源，也不覆盖人员详情截图夹具。原映射的个人十大“真实业务长名”用例不属于日历/人员详情效果图，已移除；没有一条用例逐项断言所有日历截图中的名称都来自真实集合。

### Requirement: 日视图任务卡整卡使用首标签底色

#### Scenario: 带标签日卡整卡着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
  - [X] pandora_actions/test/field/calendar/calendar_visual_test.dart::390×844 浅色：状态、起止与发起/接收层级完整
- Assertion scope: 完整日卡最外层 `PaperCard.color` 等于 `tagTint('#AABBCC')`；日视图实际卡片同样断言该底色，不是只有窄条或标签 chip。

#### Scenario: 无标签日卡保持中性回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
- Assertion scope: 无标签任务的最外层 `PaperCard.color` 等于 `tagTint(null)`。

## frontend--field-person-calendar

### Requirement: 人员详情紧凑日卡整卡使用首标签底色

#### Scenario: 紧凑日卡整卡着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
- Assertion scope: `CalendarDayView(compact: true)` 的最外层 `PaperCard.color` 等于 `tagTint('#AABBCC')`。
- Coverage note: 该测试直接渲染紧凑 `CalendarDayView`，不是完整人员详情页；人员详情页的紧凑卡截图存在，但没有在该用例中断言整卡 `PaperCard.color`。

#### Scenario: 紧凑日卡无标签回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::日视图完整卡与紧凑卡的最外层背景都取标签底色
- Assertion scope: 紧凑无标签卡最外层颜色等于 `tagTint(null)`。

### Requirement: 人员详情月溢出任务行整行使用首标签底色

#### Scenario: 溢出列表行整行着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::人员详情月 +n 列表任务行最外层 tileColor 取标签底色
  - [X] pandora_actions/test/field/person_calendar/big_brother_field_screenshot_test.dart::employee month plus n task rows use tag tint png
- Assertion scope: 月 `+n` 列表第一行 `ListTile.tileColor` 等于 `tagTint('#AABBCC')`；截图用例用人员详情页渲染整行标签色并写出 PNG。

#### Scenario: 溢出列表行无标签回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::人员详情月 +n 列表任务行最外层 tileColor 取标签底色
- Assertion scope: 第二行无标签任务的 `ListTile.tileColor` 等于 `tagTint(null)`。

## frontend--field-personal-top-tasks

### Requirement: 候选任务行整行使用首标签底色

#### Scenario: 候选行整行着色

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_visual_test.dart::候选任务行整行标签底色 png
- Assertion scope: 候选行最外层 `PaperCard.color` 等于 `tagTint('#AABBCC')`；视觉测试在真实候选页渲染同一底色并写出 PNG。

#### Scenario: 候选行无标签回退

- Test/check:
  - [X] pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::个人十大候选行最外层卡片背景取标签底色
- Assertion scope: 无标签候选行最外层 `PaperCard.color` 等于 `tagTint(null)`。
