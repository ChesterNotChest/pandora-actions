# frontend--field-task-overview 测试覆盖

规格：[spec.md](spec.md)

本台账覆盖该新建 capability 的全部当前 Requirement/Scenario。覆盖状态只表示测试断言是否真实走到对应 WHEN/THEN；实际运行结果与范围限制见下方「最近验证」。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 2026-10-24 当前版本覆盖

用户已确认采用三列表格与同行下拉筛选 v3。当前测试入口为 `test/field/task_overview/task_overview_page_test.dart`、`test/api_field/task_overview_api_test.dart`、`test/field/home/home_review_entry_test.dart` 和 `test/field/navigation/field_page_slots_api_injection_test.dart`。下方旧版测试名及 SHA 仅代表历史，不用作本次运行证据。

| 当前行为 | 当前测试/证据 |
|---|---|
| 仅显示名字、标签、关联人三列；标签和人员原序前二及 +n | 三列表格限制标签和关联人数量并准确显示+n；恰有三个标签和关联人时各显示+1；覆盖 0、1、2、3、5 个条目 |
| 三个下拉与重置同一行，左右滑动可达 | 筛选在同一行，可横向滑到时间与重置并打开下拉选项；截图见本次变更 evidence/ |
| 状态并集、全灭不请求与重新选中 | 状态多选并集，全灭不请求并提示，重新选中从第一页读 |
| 首页预选、未知值回退及来源返回 | 待审核入口仅预选待审核，切换入口恢复默认条件；home_review_entry_test 中未知状态回退、返回首页与资格刷新 |
| 搜索防抖、旧响应隔离、清空 | 关键词防抖、旧响应隔离、清空重查 |
| 条件组合、分页、详情返回、全部重置 | 组合筛选保持到后续页与详情返回，重置取消防抖并恢复全部条件 |
| 分页失败与去重，真实空态与失败区分 | 分页失败重试原页，追加任务去重直至末页；读取失败与空态区分，待审核重试保留条件 |
| 补充失败保留摘要与标签 | 补充信息失败保留名字和标签并明确提示；API 人员读取失败保留摘要、撤权任务移除、身份失效整页失败 |
| 窄屏、大字体及销毁后响应 | 窄屏放大字体不溢出，刷新旧响应和销毁后响应不回填（320 宽、1.6 倍字体） |
| 服务端参数和时区换算 | 范围与业务时区日期筛选完整传给服务端，支持跨月周界和重置；负偏移业务时区与跨年周界按配置换算 |
| 真实默认路由注入与月视图返回 | field_page_slots_api_injection_test 的默认页面适配器与 FieldApp 实际路由测试 |

本轮未做真实后端、手机安装包或周/日入口的端到端验收。运行命令、结果与截图见 [本次验证记录](../../changes/archive/2026-10-24-improve-mobile-task-table/verification.md)。

## 历史场景映射（2026-10-23，已被下方新版替代）

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 视图页眉进入任务总表 | 从视图进入并返回 | 部分覆盖 | [field_page_slots_api_injection_test.dart](../../../pandora_actions/test/field/navigation/field_page_slots_api_injection_test.dart)::FieldApp 把注入的真实适配器集交给生产路由页面<br>[field_header_followup_v2_visual_test.dart](../../../pandora_actions/test/field/followup/field_header_followup_v2_visual_test.dart)::周视图 360x800-scale-1.3-light：完整周范围在实际 PageHeader，不占正文日期栏 | 月视图已走真实 FieldApp 路由进入总表、返回并断言日历 State 保留；周视图页眉入口只断言存在与不挤压周范围。日视图入口、周/日点击进入总表尚未端到端覆盖。 |
| 授权全量任务分页 | 多页任务 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::分页失败重试原页，去重并到达末页<br>::后续页沿用同一关键词与状态选择<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::多个状态以并集参数交给服务端分页，全灭不请求<br>::分页保留服务端全部可见集合，不加日期或创建人筛选，人员失败不丢任务 | 页面去重、重试原页、末页停止；页面后续页沿用同一关键词与状态；适配器断言 page/size、状态并集、关键词 trim、无日期/创建人参数，以及 total/last 来自同一服务端结果。 |
| 授权全量任务分页 | 读取失败与权限失效 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::失败与真正空态区分，销毁后迟到结果无异常<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::无效分页不冒充空态，补充请求身份失效整页失败 | 网络失败与真实空态区分、销毁后迟到结果无异常；缺 total/last 判为格式失败，补充人员请求 401 使整页失败。整页任务详情全部 403/404 被逐条丢弃时仍显示什么，未单独断言。 |
| 移动端字段卡片 | 字段映射 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::卡片字段、窄屏长文本、详情返回刷新，并输出验收截图<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::分页保留服务端全部可见集合，不加日期或创建人筛选，人员失败不丢任务 | 页面断言名称/状态/日期/关联人/任务内容、无创建人、日期采用 `YYYY.MM.DD 周X`、详情按钮末行右侧；适配器断言真实 detail、assigneeIds 与业务时区日期转换。 |
| 移动端字段卡片 | 补充信息失败 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::补充信息失败明确说明且保留摘要<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::分页保留服务端全部可见集合，不加日期或创建人筛选，人员失败不丢任务 | 详情缺失时保留名称/状态/日期并显示「补充信息读取失败」；人员读取失败只影响人员字段且不丢任务。 |
| 移动端字段卡片 | 图标的字段含义 | 部分覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::卡片字段、窄屏长文本、详情返回刷新，并输出验收截图 | 断言「日期」「任务内容」文字标签存在且旧字段/旧标题不出现；未逐项断言不存在任何日期或内容图标。 |
| 总表详情闭环 | 详情修改后返回 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::卡片字段、窄屏长文本、详情返回刷新，并输出验收截图 | 点击详情传入原任务 id；返回后再次调用第一页，断言调用记录为 `[0, 0]`。 |
| 状态标签并集筛选 | 关闭部分状态 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::生成三个不同任务的图标卡片示例<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::多个状态以并集参数交给服务端分页，全灭不请求 | 页面熄灭进行中后卡片消失、其他状态保留；适配器把选中状态转为重复 `status` 并集参数。 |
| 状态标签并集筛选 | 全部熄灭与重新点亮 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::生成三个不同任务的图标卡片示例 | 全部熄灭显示「请选择要展示的任务状态。」且无任务卡片；重新点亮进行中后从第一页读取并只显示进行中。 |
| 任务列表精简呈现 | 打开任务列表 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::卡片字段、窄屏长文本、详情返回刷新，并输出验收截图 | 页眉为「任务列表」，无「任务一览」「已加载」等冗余说明；搜索框与卡片直接呈现。 |
| 任务列表关键词搜索 | 输入并修改关键词 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::搜索防抖、分页重置、清空与迟到响应<br>::后续页沿用同一关键词与状态选择<br>[task_overview_api_test.dart](../../../pandora_actions/test/api_field/task_overview_api_test.dart)::多个状态以并集参数交给服务端分页，全灭不请求 | 防抖后提交 trim 关键词、旧响应不覆盖新结果、分页重置；后续页沿用同一关键词与状态；适配器断言关键词参数。 |
| 任务列表关键词搜索 | 清空搜索 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::搜索防抖、分页重置、清空与迟到响应 | 清空后以空关键词从第一页重读，所有调用页均为 0。 |

## 本轮实现证据（2026-10-23）

- 主 spec SHA256：`7b2f69db47665fac8f41870cfefcf1fc5701fb5aea405371b54c4cde51875165`
- 版本/证据：bell core **53 通过 / 0 失败**，nav/API **60 通过**；报告 `.cache/fix-home-review-bell-report.md`。
- 旧历史 SHA256 只适用于当时版本。

| Requirement | Scenario | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 待审核入口复用任务总表并预选状态 | 从首页铃铛进入时只预选待审核 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::pendingPreset_selectsOnlyPending_firstRequestPending | initialStatuses={pendingReview}，首请求 page0/只 PENDING_REVIEW，无日期/本人/下属/创建人。 |
| 待审核入口复用任务总表并预选状态 | 日历入口仍默认全选 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::普通打开任务总表仍默认全选，不携带 status 查询 | 实际在 bell 文件。 |
| 待审核入口复用任务总表并预选状态 | 预选状态不授予审核动作 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::pendingPreset_doesNotAddReviewActions | 不新增一键同意/驳回；详情仍按后端资格。 |
| 预选状态下的空态、失败与返回 | 预选列表正常显示并可返回 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::pendingPreset_visibleList_returnsHome | 实际在 home_review_entry_test，不在 overview。 |
| 预选状态下的空态、失败与返回 | 状态变化后为空仍显示真实空态 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | 实际在 bell 文件。 |
| 预选状态下的空态、失败与返回 | 读取失败与重试保留筛选 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::pendingPreset_failureRetryKeepsFilter | 失败与空态区分，重试保留待审核/关键词，从 page0 读取。 |
| 状态标签并集筛选 | 关闭部分状态 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::生成三个不同任务的图标卡片示例 | 熄灭进行中→卡片消失、其他保留；适配器并集参数。 |
| 状态标签并集筛选 | 全部熄灭与重新点亮 | 已覆盖 | [task_overview_page_test.dart](../../../pandora_actions/test/field/task_overview/task_overview_page_test.dart)::生成三个不同任务的图标卡片示例 | 全灭提示无卡；重新点亮从 page0 读取。 |
| 状态标签并集筛选 | 未知或空初始状态回退全选 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::pendingPreset_unknownStatusFallsBackToAll | 实际在 home_review_entry_test，不在 overview。 |

- 路径更正：`pendingPreset_visibleList_returnsHome`、`pendingPreset_unknownStatusFallsBackToAll` 在 `home_review_entry_test.dart`；`pendingPreset_selectsOnlyPending_firstRequestPending`、`pendingPreset_doesNotAddReviewActions`、`pendingPreset_failureRetryKeepsFilter` 在 `task_overview_page_test.dart`。
- 限制：未运行全项目 Flutter；真实后端 + 页面端到端未联调。



## 最近验证

- 时间：2026-10-23 +08:00。
- 版本：`e43a8da` 加本轮工作区修复与测试；本台账与修复同批提交，未改写历史提交。
- 主 spec SHA256：`fef0cd315cf0a63eb3e360fbbdc987cfdfcc452be00ee18a216d98e980482375`（历史版本，仅适用于当时验证）。
- 命令与环境：Windows 10，Flutter 3.47.5（Dart 3.13.4），在 `pandora_actions` 下执行 `flutter test test/field/task_overview test/api_field/task_overview_api_test.dart test/field/home test/field/journal/journal_recent_edit_test.dart test/field/journal/journal_read_page_test.dart test/api_field/journal_api_test.dart test/field/followup/field_header_followup_v2_visual_test.dart test/field/navigation/field_page_slots_api_injection_test.dart --no-pub --reporter expanded`。
- 结果：本轮定向 Flutter 套件 164 项通过、0 失败、0 跳过（`00:36 +164: All tests passed!`，含本 capability 与同批受影响页面）；全量 Flutter 套件未在本轮本地运行。定向命令日志：`.cache/pr-review-20261023/reports/logs/flutter-targeted-final.log`。
- 限制或尚未运行项：未运行全量 Flutter 套件；前端由 CI 验证，但 CI 未执行 MySQL 用例（`PANDORA_MYSQL_TEST` 未设置），不能把 backend 绿作为真实数据库验证；周/日入口端到端导航和「全部详情 403 时整页表现」仍是缺口。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。
