## 1. 规格与测试口径

- [x] 1.1 完成 `proposal.md`、`design.md`、两个中文 delta spec 与 `tasks.md`；用 MODIFIED/REMOVED/ADDED 明确替换主规格「2 条及以上全宽 `+n`」旧条款，并同步人员详情「周 +n 打开区间浮窗、月 +n 打开日列表」的既有层级。
- [x] 1.2 写 `test-plan.md`：只做 Requirement/Scenario → 实际测试文件与测试名的映射，不预填通过或实现说明；运行证据统一留给 `verify.md`。

## 2. 纯布局：连通组峰值列宽、总数与连续性

- [x] 2.1 先补/改失败测试：`weekThreeLane_independentSingleGroup_usesFullWidth`、`weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN`、`weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN`、`weekThreeLane_peakFourGroup_keepsFixedThirds_whenOnlyOneTaskRemains`、`weekThreeLane_fourSimultaneous_thirdShowsPlus4_totalCount`、`weekThreeLane_eightSimultaneous_thirdShowsPlus8_notHiddenCount`；先确认旧实现因 2 条起全宽聚合、且按当前活动数定宽而失败。
- [x] 2.2 实现日期内正时长相交连通组（端点相接不连通）与组内峰值并发扫描；`columnCount = min(3, peak)`，组内直显片段统一使用该宽度，活动数回落时保留原列与宽度。
- [x] 2.3 补失败测试：`weekThreeLane_popoverSources_listAllActiveTasks`、`weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores`、`weekThreeLane_longTask_multipleAggregateSections_thenReturns`；覆盖 4 条起全量名单、A/B 整矩形连续且同 x/width、C 被聚合后多段恢复、长任务多个不连续聚合区。
- [x] 2.4 实现列连续性：≤3 条用最小位移部分排列并允许保留空列；4 条以上优先保留最近 0/1 列，空位按查询顺序补，隐藏任务保留列偏好。
- [x] 2.5 补/改失败测试：`weekThreeLane_endpointTouch_startsNewGroup`、`weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount`、`weekThreeLane_minimumHeight_doesNotChangeCount`、`weekThreeLane_crossDaySegments_withThirdColumnAggregate`；确保真实半开边界、全天/零时长排除和同列最小高度避让不回退。
- [x] 2.6 实现同任务连续合并：同一日期、同一列、同一组宽度下相邻直显区间合并成一个矩形，其他任务边界不切段；仅该任务自身被聚合或列位/宽度变化时切断。最小高度在合并后的列内块上计算，不改变真实起止、计数或跨日归属。

## 3. 渲染与浮窗

- [x] 3.1 先补/改失败 widget 测试：`weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns`、`weekThreeLane_eightTasks_showPlus8_withEightColorTabs`、`weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores`；确认旧实现只渲染全宽聚合块或按活动数伸缩宽度。
- [x] 3.2 改 `CalendarWeekView`：按 `columnIndex/columnCount` 计算日期列内左右与宽度；普通块按连通组固定列宽等分，第三列聚合块同宽；合并后的任务块只出现一个标题/一个矩形；聚合色标改为贴边横条，不挤占 `+n`。
- [x] 3.3 补失败测试：`weekThreeLane_popover_listsAllFourIncludingDirectTasks`、`overlapPopover_eachTaskRowUsesFullTagTint`、`overlapPopover_noAccentOnlyStrip`；点击第三列 `+4` 后必须看到 A/B/C/D 四条，且每条整行背景为标签色。
- [x] 3.4 实现浮窗整行 `CalendarTaskTint.fill` 背景，删除仅左侧窄色条；保留标签名称/语义为辅助；确认 `+n` 名单不减二。
- [x] 3.5 补/改失败测试：`weekThreeLane_blockFillUsesTagTint_notOnlyAccent`、`weekThreeLane_narrowColumnText_wrapsOrEllipsizes_withoutGeometryChange`；保证普通任务整块背景取标签色、三列窄宽下文字不溢出且不改时间坐标。

## 4. 人员详情紧凑周

- [x] 4.1 先补/改失败测试：`personWeek_threeOverlaps_showThreeColumnsWithoutPlusN`、`personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll`、`personWeek_longAB_stayContinuousInCompactHeight396`；覆盖共享组件在 358×396 卡内的连通组列宽、连续矩形、总数、浮窗和滚动。
- [x] 4.2 仅通过共用 `CalendarWeekView` / `CalendarWeekTimeLayout` / `CalendarMetrics` 生效，不新增人员专用分支，不改资料卡或人员资料 UI；初始 09:00 与卡内滚动保持。
- [x] 4.3 回归 `person_calendar_week_test.dart` 与人员详情截图测试相关入口；不触碰头像 Q4、任务创建标签 Q2、日视图、人员月溢出列表或个人十大候选。

## 5. 定向验证与截图

- [x] 5.1 运行定向 Flutter 套件：`calendar_week_time_layout_test.dart`、`calendar_week_overlap_layout_test.dart`、`calendar_week_overlap_markers_test.dart`、`calendar_week_grid_test.dart`、`field_calendar_page_test.dart`、`person_calendar_week_test.dart`；遇到共享 Flutter 构建锁先协调，不删除锁。
- [x] 5.2 运行 `dart format` 定向文件、`flutter analyze --no-pub`；将命令、时间、实际通过/失败与退出码写入 `verify.md`，不得用计划或历史结果冒充本轮运行。
- [x] 5.3 新增真实 Flutter 页面截图测试：主周视图 A/B 连续块 + C 多段 + 第三列 `+4/+5` 与人员详情紧凑周同一场景；用 `RepaintBoundary.toImage` 写 PNG 到 `.cache/refine-week-three-lane-overlap/`，不生成 SVG、不拿设计稿冒充 APP。
- [x] 5.4 打开 PNG 自检 A/B 同 x/同 width、无台阶、C 多段恢复、标签整块/整行背景、`+4/+5` 可读、紧凑周无溢出；给用户提供主周、主周浮窗（如可稳定捕获）与人员紧凑周截图路径。
- [x] 5.5 对照 delta 检查主规格旧条款是否全部被替换、test-plan 是否只映射、verify 是否只有真实证据；主规格已同步，未 commit、未 push、未操作远程。
