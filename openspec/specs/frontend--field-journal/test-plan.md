# frontend--field-journal 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：并入 PR #35 新增的下级日志入口/列表以及因此受影响的页眉场景，并合并 dev #31 的近三天已有日志修改、`feat-tag-n-comment` 的日志评论区与共享标签场景；未改动的当天编辑、引用选择、分页加载等既有行保留原有测试，不在此重复声明。覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 上级查看下级日志列表 | 进入并查看下级日志 | 已覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::日志页页眉出现「查看下级日志」，点击进入下级列表<br>[journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::进入后才读取，按日期倒序显示姓名、职位与摘要<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::journal 下级日志：走 /api/journals/subordinates，映射姓名、职位与摘要 | 页眉入口、列表渲染、真实 API 路径三层；未做真实后端 + 页面端到端。 |
| 上级查看下级日志列表 | 打开下级日志全文 | 部分覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::点条目进入只读全文 | 只断言导航目标；只读页无修改/保存由既有 `journal_read_page.dart` 约束与测试覆盖，但没有从下级列表实际入栈再返回的断言。 |
| 上级查看下级日志列表 | 没有下级或下级无日志 | 已覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::没有可查看的下级日志时是空态，不是错误 | 空集合显示空态而非失败；替身不补本人日志。 |
| 上级查看下级日志列表 | 返回保留草稿 | 未覆盖 | — | 没有从 `/journal/subordinates` 真实返回日志主页面并断言草稿、引用与滚动位置的用例。 |
| 上级查看下级日志列表 | 读取失败 | 已覆盖 | [journal_subordinate_page_test.dart](../../../pandora_actions/test/field/journal/journal_subordinate_page_test.dart)::读取失败可重试，重试后显示列表 | 首次失败呈现可重试失败态，重试后成功；空集合不被当作失败。 |
| 日志页眉日期与动作 | 日期位于真实页眉 | 已覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::日期只出现一次且实际位于页眉，正文只有一个输入区<br>[field_journal_face_header_test.dart](../../../pandora_actions/test/field/navigation/field_journal_face_header_test.dart)::日志面根没有切换入口，十大任务面根只有一条回到日志的动作 | 断言日期唯一、入口只在十大任务面；未断言入口命中区尺寸。 |
| 日志页眉日期与动作 | 窄屏或字号放大 | 已覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::360/420 宽、1.3 字号：页眉日期不溢出且仍在页眉内 | 页面在 360/420 宽与 1.3 字号下捕获溢出；未单独断言 48 逻辑像素命中区。 |
| 日志页眉日期与动作 | 日志面只显示日志 | 已覆盖 | [field_journal_page_test.dart](../../../pandora_actions/test/field/journal/field_journal_page_test.dart)::页眉仍是共享 PageHeader：只有当天日期，不放刷新入口，也不放「个人十大任务」入口 | 页眉日期唯一、无刷新与个人十大任务入口；正文不混入任务列表由页面结构断言。 |
| 当天编辑与历史阅读分区 | 从历史列表返回保留草稿 | 未覆盖 | — | 没有从 `/journal/history` 真实返回日志主页面并断言草稿、引用与滚动位置的用例。 |
| 当天编辑与历史阅读分区 | 不新增底部顶层入口 | 未覆盖 | — | 没有对新增 `/journal/subordinates` 后底部导航仍为五个入口的直接断言。 |
| 已保存日志提供独立评论区 | 窗口外历史正文只读但可以评论 | 部分覆盖 | [annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::他人评论没有删除入口<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::超过旧2000上限的评论仍可正常发表 | 组件级覆盖评论列表、发表与本人删除入口；**未**建立窗口外 `JournalReadPage` 注入评论仓库的页面集成断言，也未验证评论不重触发报告。 |
| 已保存日志提供独立评论区 | 当天日志尚未保存 | 未覆盖 | — | 代码仅在 `existingEntry.id` 存在时挂载评论区，没有“本地草稿无 id 时评论区不请求/不提交”的定向测试。 |
| 日志支持共享多标签且不写入原文 | 日志标记与引用不同 | 部分覆盖 | [annotation_api_test.dart](../../../pandora_actions/test/api_field/annotation_api_test.dart)::标签资格与顺序来自服务端，标记不调用日志或任务保存<br>[annotation_sections_test.dart](../../../pandora_actions/test/field/annotations/annotation_sections_test.dart)::无编辑资格时仅展示标签，保持服务端顺序 | API 测试覆盖 TASK 标记路径与“不调用日志/任务保存”；组件测试覆盖 JOURNAL 只读顺序。**未**在真实 `FieldJournalPage` 中验证日志标签写入不增加引用、不改正文、不触发报告。 |
| 近三天已有日志修改 | 历史正文修改 | 已覆盖 | [journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存<br>::昨日可修改，失败保留输入，报告失败仍保存并保留引用<br>[journal_api_test.dart](../../../pandora_actions/test/api_field/journal_api_test.dart)::近三天改写按原 id 提交并保留报告失败的已保存结果 | 页面测试今天/昨天可编辑、预填正文、保存后退出编辑、失败保留输入、报告失败仍保存；API 测试 PUT 原 id、只提交 content、保留结构化引用并解析 `saved=true`/报告失败。服务端窗口边界见 [backend--journal test-plan](../backend--journal/test-plan.md)。 |
| 近三天已有日志修改 | 窗口外只读 | 已覆盖 | [journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外全文只读 窗口外展示单一正文与引用任务，不提供修改入口<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::窗口外、未来或他人日志不提供修改 2026-08-29 00:00:00.000 true<br>::前天编辑跨零点超出窗口时不提交且保留输入 | 窗口外/未来/非本人不显示修改入口；编辑中跨零点越界时客户端不提交且保留输入。 |
| 日志的新增与历史查询 | 阅读历史全文 | 已覆盖 | [journal_history_page_test.dart](../../../pandora_actions/test/field/journal/journal_history_page_test.dart)::独立历史列表子视图 点条目进入只读全文（复用同一只读视图）<br>[journal_read_page_test.dart](../../../pandora_actions/test/field/journal/journal_read_page_test.dart)::窗口外全文只读 窗口外展示单一正文与引用任务，不提供修改入口 | 历史列表点条目进入全文；窗口外只读。近三天已有日志可修改由本表首行与 journal_recent_edit_test 覆盖。 |
| 当天编辑与历史阅读分区 | 从首页阅读日志并返回 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要复用全文路由并返回；全文页今天可修改。返回首页四宫格与位置由首页既有测试保护。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`8506DA36E28D1647F026C0DF6D433D46F6095923368B03CB70C7CDBB208F6BDA`。
- 命令与环境：`flutter test --no-pub test/field/navigation test/field/personal_top_tasks test/field/journal test/field/home test/field/calendar test/api_field/profile_api_test.dart`；Windows 10，Flutter 3.47.5。
- 结果：744 通过、0 失败、0 跳过；本能力文件包含在该批次内。
- 限制：不是 journal 单独全套；未运行真实后端端到端；`从历史列表返回保留草稿` 与底部入口数量仍是缺口。

### 2026-10-23 合并后定向验证（PR #35 × dev）

- 时间：2026-10-23 02:22 +08:00（本地定向，非全量）。
- 版本：合并 `origin/dev@c849f803` 后的工作树；提交后见本分支 merge commit。
- 主 spec SHA256：`00EC43A550170F7C7958B741B299A566DFDED2BA45C1A4519D37FE85A30C3226`。
- 命令与环境：合并后执行 `flutter test --no-pub test/field/calendar test/api_field/calendar_api_test.dart test/field/journal test/field/navigation/field_journal_face_header_test.dart test/field/annotations test/api_field/journal_api_test.dart test/api_field/annotation_api_test.dart`；Windows，Dart/Flutter 测试 VM；结果 454 通过、0 失败、0 跳过。日志：`.cache/integrate-pr32-pr35-20261023/view-frontend-targeted.log`。
- 限制：未运行全量 Flutter；未启动真实后端做端到端；`返回保留草稿`与底部入口数量仍是缺口。

### 2026-10-23 PR #35 既有验证

- 时间：2026-10-23 +08:00（本地定向，非全量）。
- 版本：基线 `1cda9d9` + 本轮审查修改（工作树；提交后见 PR head）。
- 主 spec SHA256：`D6C4CB2B7E3D168B33102B3657797C65CC7A3CFC728EE1850F3D297CFFE0965D`（#35 合并前内容）。
- 命令与环境：`flutter test --no-pub test/field/journal/journal_subordinate_page_test.dart test/field/journal/field_journal_page_test.dart test/field/navigation/field_journal_face_header_test.dart test/api_field/journal_api_test.dart`；Windows，Dart/Flutter 测试 VM。
- 结果：本轮定向 7 个文件合计 114 通过、0 失败、0 跳过（见 `reports/view-frontend-baseline.log`）；其中上述用例均包含在运行内。
- 限制：未运行全量 Flutter；未启动真实后端做端到端；`返回保留草稿`与底部入口数量仍是缺口。

### 2026-10-23 dev #31 既有验证

- 时间：2026-10-23（Asia/Shanghai）。
- 版本：合并 `feat-tag-n-comment@74b967f` 与 `origin/dev@88f1b5e` 的工作树；合并提交见 git 历史。
- 主 spec SHA256：`bad1c5f82b227ae3d7bb479128cde33433e315b301016cbb20e1ee4461b8a7d0`（dev #31 合并前内容）。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行 `flutter test --no-pub -r expanded test/field/home test/field/journal/journal_read_page_test.dart test/field/journal/journal_recent_edit_test.dart test/field/journal/journal_history_page_test.dart test/field/annotations test/api_field/annotation_api_test.dart test/api_field/journal_api_test.dart test/api_field/task_overview_api_test.dart test/field/task_overview`。
- 结果：本次定向 Flutter 套件 202 项通过、0 失败、0 跳过；日志见 `E:/AI/pandora-actions/.cache/integrate-pr32-pr35-20261023/tag-targeted-flutter.log`。
- 限制或尚未运行项：本台账不重复验证服务端 MySQL 事务窗口；最新 CI 未执行 MySQL 用例（`JournalMysqlTest` 报 `Tests run: 9, Skipped: 9`），不能由 backend 绿推导数据库验证。`JournalReadPage` 同时挂载修改入口与评论/标签区由代码路径保证，现有页面测试未注入评论/标签仓库做同屏断言，评论/标签行为由组件级测试覆盖。未运行全量 Flutter 套件。

## PR #37 批量标签回归（2026-10-23）

`journal_api_test.dart` 下级日志用例验证同页有/无标签均来自摘要，整页只发一次列表请求，不逐条读标签。
执行结果见 `openspec/verification/2026-10-23-pr37-review-followup.md`，旧运行记录仅适用于历史版本。

## 2026-10-23 三日补写规则

- 缺失日志允许补写今天、昨天、前天；历史列表页增加补写入口，按目标日期读取并保存。
- `journal_backfill_test.dart`：三日窗口、跨日仍在窗口内成功、越界/未来拒绝、按日期隔离草稿、失败保留输入、历史记录保留身份与引用，以及日期选择器和编辑页入口。
- `journal_api_test.dart`：按指定业务日期读取和保存，不把补写日期替换为今天。
- 不提供日志删除操作，移除该操作的恢复场景；评论与标签自身的操作不变。

- 本地定向验证：日志前端及 API 测试 185 项通过；静态分析与规格校验结果见本次审核记录。

## 2026-10-23 PR #38 历史引用草稿修复

- 基线：`eb04d4890ae2843f362a21e8426797b2aada0bdd`，本次修复见后续提交。
- `journal_backfill_test.dart::次日恢复草稿只恢复正文并固定原引用`：真实控制器当天通过本机保存点留下正文及引用改动，次日补写恢复仅保留正文；断言本机草稿、同一日志身份和最终保存的原引用。
- `journal_backfill_test.dart::编辑中跨日保存失败仍固定原引用并同步草稿`：指定日期编辑器打开当天已有日志，修改后前进一天；提交失败、刷新及重试均保留正文和原引用。
- Windows 本地执行 `flutter test --no-pub test/field/journal test/api_field/journal_api_test.dart`：187 项通过，0 失败；其中补写文件 7 项通过。
- `openspec validate --all`：58 项通过，0 失败；`git diff --check` 通过。
- 未执行全仓回归、生产 HTTP/数据库端到端、后端测试或部署；本次未采集覆盖率。
- 静态分析：首次 `dart analyze` 的分析服务发生 Windows VM 崩溃；改用 `flutter analyze --no-pub lib/field/features/journal/state/journal_editor_controller.dart test/field/journal/journal_backfill_test.dart` 重跑通过，No issues found。

## 2026-10-24 月历与十二色变更（未验证）

本轮按用户要求不运行测试。旧首页编辑布局、随机颜色及连续调色盘流程的历史断言不代表当前页面；新场景及待回归范围见 `openspec/changes/journal-month-calendar-and-fixed-tag-palette/implementation.md`。
当前 spec SHA256：`97db13668027d5374066078504af789cca65820ec1d7d43a81016b6bc30c027c`。

## 2026-10-25 自动化验证
月历与近三天摘要：`test/field/journal/journal_calendar_page_test.dart`；月历API：`test/api_field/journal_api_test.dart`；独立编辑器既有保存/草稿/权限断言保留在原测试文件。
