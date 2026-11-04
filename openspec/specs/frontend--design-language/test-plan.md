# frontend--design-language 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 下拉刷新与内容拖动具有明确边界 | 排序拖动与刷新互不触发 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::从把手开始的拖动只重排，不触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 普通浏览不刷新 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::主内容未回到起点时下拉只改变滚动位置 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 内层内容滚动不刷新页面 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::顶部/中段/末尾从区内拖动：只滚区内容，不刷新也不拖动页面 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 空白与短内容仍可下拉刷新 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::内容不足一屏时下拉仍可触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 日历文字拖动不改变任务 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_dragStaysStatic_andUsesPageThreshold | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 下拉刷新与内容拖动具有明确边界 | 日历时间网格纵向滚动不翻周 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_verticalScrollDoesNotChangeWeek | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 任务名超出格子宽度 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度超出：保持单行、可滚动、并给出贴边提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 日历长名称不自动滚动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 任务条上的名字完整可读 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 拖动后内容完整可读 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 未超出时不出现拖动提示 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度未超出：不滚动，也不出现任何「还能拖」的提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 放不下的单行文本自动滚动并可手动拖动查看 | 按住时暂停并接管 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 某一周任务纵向排列超出 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_scrollsToAllTasksWithoutStackedOverlap | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 主页板块条目超出 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::超出容器高度时可以上下来回拖动，拖到底能看到全部条目 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 提示按需出现 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::提示按需出现：到一端后该侧提示撤销 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 无溢出时不强制可滑动 | 已覆盖 | [overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::无溢出时不强制可滑动，也不出现拖动提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 堆叠超出的内容可纵向拖动查看 | 月格摘要例外 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 两种情形同时出现 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::拖动只移动文字自身：容器尺寸与条目宽度位置不变<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::超出容器高度时可以上下来回拖动 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 斜向手势只触发一边 | 已覆盖 | [pull_to_refresh_test.dart](../../../pandora_actions/test/core/ui/pull_to_refresh_test.dart)::横向占优的手势不触发刷新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 轻点仍算点击 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::轻点仍算点击：位移未超过阈值时不被拖动吞掉 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 两个拖动方向各有所指 | 日历不争夺横向文字拖动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_doesNotConsumePageHorizontalSwipe | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 两处手势一致 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::拖动只移动文字自身：容器尺寸与条目宽度位置不变<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::拖到底能看到全部条目 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 不同情形不强行同款提示 | 已覆盖 | [overflow_text_test.dart](../../../pandora_actions/test/core/ui/overflow_text_test.dart)::宽度未超出：不滚动，也不出现任何「还能拖」的提示<br>[overflow_blocks_test.dart](../../../pandora_actions/test/core/ui/overflow_blocks_test.dart)::无溢出时不强制可滑动 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 拖动手势在各处一致 | 日历不获得拖动提示 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_noAutoScrollOrDragHint | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 任务条不再整片实心 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 同一状态各处一致 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::taskTint_consistentAcrossCalendarViews<br>[field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::任务块使用低饱和半透明浅色矩形且无边框圆角 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 任务的着色统一为低饱和半透明 | 叠加处仍可分辨 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekOverlapBlocks_keepVisibleBoundaries | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日期与星期的显示格式统一 | 整合日期时间弹窗顶部摘要的紧凑格式 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels | 摘要固定为 `M月D日周X` 与 `HH:mm`；字段值用 `YYYY.MM.DD 周X HH:mm`。 |
| 可编辑日期使用只读日期选择器 | 点按日期字段 | 已覆盖 | [paper_date_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_field_test.dart)::点按只读字段打开 Material 日期选择器且不弹文本键盘；取消不改值 | 一般日期字段仍打开日期粒度 Material 选择器，未因新建任务整合弹窗而改变。 |
| 可编辑日期使用只读日期选择器 | 取消日期选择 | 已覆盖 | [paper_date_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_field_test.dart)::点按只读字段打开 Material 日期选择器且不弹文本键盘；取消不改值 | 一般日期选择器取消后不写回。 |
| 新建任务日期时间入口使用整合只读弹窗 | 点按新建任务日期时间字段 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels<br>[task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 新建任务只读入口只打开一个整合弹窗，日历与 24 小时双轮同时出现，无自由文本和旧旋转表盘。 |
| 新建任务日期时间入口使用整合只读弹窗 | 取消整合日期时间选择 | 已覆盖 | [paper_date_time_field_test.dart](../../../pandora_actions/test/core/ui/paper_date_time_field_test.dart)::paperDateTimeField_cancelAfterEditing_keepsOriginalValue<br>[task_create_page_test.dart](../../../pandora_actions/test/field/task_detail/task_create_page_test.dart)::newTask_cancelDateOrTime_keepsDraft | 日期和时分一起保持原值，确认后才一次更新。 |

| 日期与星期的显示格式统一 | 日粒度格式 | 已覆盖 | [design_language_coverage_test.dart](../../../pandora_actions/test/core/ui/design_language_coverage_test.dart)::Scenario 日粒度格式 → YYYY.MM.DD 周X | 本轮全套覆盖，日期格式未改变。 |
| 日期与星期的显示格式统一 | 月粒度格式 | 已覆盖 | [design_language_coverage_test.dart](../../../pandora_actions/test/core/ui/design_language_coverage_test.dart)::Scenario 月粒度格式 → YYYY.MM | 本轮全套覆盖，月份格式未改变。 |
| 首页自然换行局部例外 | 首页长文本 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::任务两行省略、目标与今天日志完整换行，区标题用 body 档<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::日志溢出使用展开全文而非+1 | 四格任务两行省略、日志/目标完整换行；溢出使用 `+n`/“展开全文”，格内不滚动。 |
| 多行文本块以独立纵向滚动呈现且不截断 | 长段落完整可读 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::今天的长日志可在本区读到末句且仍可打开全文 | 首页预览不滚动并提供全文入口；任务详情/日志全文的独立滚动由既有组件测试覆盖，本轮未重跑其完整断言。 |
| 堆叠超出的内容可纵向拖动查看 | 主页板块条目超出 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::十条仅容纳三条时显示+7且不能格内滚动 | 十格十条时格内不滚动、显示 `+7`，展开页可读原集合。 |
| 拖动手势在各处一致 | 两处手势一致 | 部分覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新 | 首页四格明确不套用单行拖动；其他非日历页面的既有拖动断言未在本轮定向中重跑。 |
| 任务的着色统一为低饱和半透明 | 任务条不再整片实心 | 已覆盖 | [tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比 | 任务底色按首标签派生为低饱和、`0.60` 叠加；状态不再决定主体底色。 |
| 任务的着色统一为低饱和半透明 | 同一状态各处一致 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::状态只影响底色，不改变同一任务卡的高度<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 首页任务卡与日历周条均按同一 `tagTint` 派生；未逐视图比对同一真实任务截图。 |
| 任务的着色统一为低饱和半透明 | 重叠任务并排且仍可分辨 | 部分覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekOverlapBlocks_keepVisibleBoundaries | 重叠条保留可见边界；未专项断言同标签色重叠时的最终颜色与文字对比。 |

## 最近验证

- 时间：2026-10-22 +08:00；本轮为独立 review 收尾（年份直选、邻项渐隐、测试清理、台账修正），未提交、未推送。
- 主 spec SHA256：`aeb83c6bb11ef783160e1f82fbf27b9b326199d66db2dfa99a2f219d58210170`。
- 本轮定向：`paper_date_time_field_test.dart` 11 通过、`task_create_page_test.dart` 9 通过、`task_detail_page_test.dart` 43 通过、`date_editor_visual_test.dart` 3 通过；合计 66 通过、0 失败。
- 既有一般日期选择器回归与 API：`paper_date_field_test.dart` 4 通过、`task_detail_api_test.dart` 15 通过，均属上一轮未改代码证据，本轮按要求未重跑。
- 视觉：真实截图保存在 `.cache/compact-picker-screenshots/`；390×844 浅/深色日历、年份直选、六周 1.3 倍字号；双轮 50、邻项渐隐、按钮未挤出。
- Analyze：`dart analyze lib/core/ui test/core/ui test/field/task_detail` 全部 No issues；本轮未跑全仓 analyze，父将统一 full Flutter。
- OpenSpec：`openspec validate refine-calendar-time-admin-scope --strict` 通过；`openspec validate --specs --strict --json` 48/48 通过。
- 范围：同 worktree 另一 DSH 正在改 calendar，未并发运行全量 Flutter；未受影响的既有条目与历史记录保留。

## 父代理最终回归（2026-10-22）

本轮最终工作树统一执行 `flutter test --no-pub -r expanded`：2350 通过、0 失败、0 跳过；`flutter analyze --no-pub`：No issues found。此结果包含上述场景及既有保护；前文的局部运行范围保留作为实施记录。

## 本分支增量验证（feat-tag-n-comment）

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`83154b423c06a0519c368a3df657990caa802e3ada80e31948431138d9f8e34d`。
- 本地定向命令：`flutter test --no-pub -r expanded test/field/annotations test/api_field/annotation_api_test.dart test/field/home test/field/journal/field_journal_page_test.dart test/field/task_detail/task_detail_page_test.dart test/core/theme/app_theme_test.dart test/core/ui/design_language_coverage_test.dart` → 296 通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：本轮未运行全量 Flutter，未做浅深主题、系统字号与读屏器真机验收；既有历史运行记录仅代表当时版本。

## 2026-10-24 月视图纵向手势例外

- 月视图正文纵向手势用于翻月，周与日视图横向手势用于翻周、翻日，同一控件不争同一方向。
- 覆盖：`calendar_period_swipe_test.dart` 的月视图翻月与横向不翻月两条；`calendar_text_gesture_test.dart` 的月条纵向起手达到阈值仍翻月、短纵向与横向不翻月；`calendar_visual_test.dart` 的 1.3 字号 6 周月格内滚动仍可达。
- 运行：`flutter test test/field/calendar` → 256 通过。

## Current Mapping

### Requirement: 首页紧凑顶部局部例外

#### Scenario: 首页无完整页眉

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::首页无页眉，通知从安全区下开始且不遮挡两区
  - [X] pandora_actions/test/field/home/home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何
- Assertion scope: 现有用例断言首页无完整 `PageHeader`；新增用例断言安全区后出现 84 高问候头部、没有旧 24px 空白操作区、没有共享任务新建按钮。
- Coverage note: 几何用例覆盖 84 高问候与无 PageHeader；安全区位移由 `header_visual_audit_test` 覆盖。

#### Scenario: 首页刷新与安全区仍生效

- Test/check:
  - [X] pandora_actions/test/field/home/home_review_entry_test.dart::下拉刷新重新读取通知未读数
  - [X] pandora_actions/test/field/home/home_greeting_test.dart::安全区下问候与下拉刷新
- Assertion scope: 现有用例断言首页下拉刷新会重新读取通知未读数；新增用例断言问候/摘要整体从安全区 24 下开始，且在问候区域起手下拉仍触发共用刷新，不吞掉问候点击。
- Coverage note: 现有刷新用例观察通知计数副作用；新增用例补安全区位置和问候区域手势。

### Requirement: 我的概览紧凑顶部局部例外

#### Scenario: 我的概览不占用完整空页眉

- Test/check:
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览不保留完整空页眉：24px 紧凑留白，无栏目名/返回/刷新
  - [X] pandora_actions/test/field/profile/field_profile_page_test.dart::概览 SafeArea 保留：紧凑留白从安全区下方开始，子页返回栏恢复
- Assertion scope: 「我的」概览保留约 24px 紧凑留白，不显示完整空页眉/栏目名/返回/刷新；留白从安全区下方开始；资料/改密子页恢复标准页眉与返回。
- Coverage note: 该场景是首页问候改造**不改变**的另一局部例外；映射用于证明「我的」仍保留 24px，而不是把首页的 84 高问候头部扩散到其他页面。
