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
