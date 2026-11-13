# Tasks

> 归档准备复核（2026-11-06）：本清单保留当时实施记录，30/30 已勾选，不重写历史。组 2/3 的首页待审核铃铛已被 2026-11-03 通知中心归档取代；总表只保留旧审核上下文兼容预选。组 4 的 72dp 记录为当时口径，当前实现与 delta 已是 36dp；组 5–8 的重叠布局已由 `refine-week-three-lane-overlap` 等后续 change 改写为最多三列、4 条起第三列 `+n`；组 10 的 2479 项、`2d664e9` 与 APK 为当时结果，不代表当前树。当前主规格、代码与测试证据及 `--skip-specs` 归档结论见 [archive-review.md](archive-review.md)。

## 1. 首页展开页/详情依赖与顶层返回

- [x] 1.1 写/确认测试：HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表；homeExpanded_detailReturn_removedTaskNotShown<br>homeExpanded_detailReturn_deniedClearsOldItems<br>homeExpanded_sessionInvalidated_detailHidden（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 1.2 实现：push 前捕获并重供 FieldPageDependencies；详情复用真实仓储、顶层显示+返回滚动；nav 补 removed/sessionInvalidated。
- [x] 1.3 重构并让第 1 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 2. 首页待审核探针与铃铛状态

- [x] 2.1 写/确认测试：授权总数>0：轻量探针启用铃铛，进入总表只预选待审核；加载中、真实空结果、失败三种状态可区分且失败不当成 0；bell_disabledWithoutProbeOrAction；下拉刷新重算，旧请求迟到不能覆盖新结果；账号切换后旧账号迟到响应不能启用新账号铃铛；预选待审核后真实为空仍显示空态，失败可重试且保留筛选；bell_visibleButNotReviewable_doesNotGrantReviewActions（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 2.2 实现：PendingReviewProbe 用 status=PENDING_REVIEW&page=0&size=1 取 total；外壳注入 openTaskReviews；四态、刷新/返回/会话/迟到、只可见不赋权。
- [x] 2.3 重构并让第 2 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 3. 任务总表待审核初始筛选

- [x] 3.1 写/确认测试：pendingPreset_selectsOnlyPending_firstRequestPending；普通打开任务总表仍默认全选，不携带 status 查询；pendingPreset_doesNotAddReviewActions；pendingPreset_visibleList_returnsHome；预选待审核后真实为空仍显示空态，失败可重试且保留筛选；pendingPreset_failureRetryKeepsFilter；生成三个不同任务的图标卡片示例；pendingPreset_unknownStatusFallsBackToAll（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 3.2 实现：TaskOverviewPage 接 initialStatuses；首页路由预选 PENDING_REVIEW；无参数全选、未知值回退；空态/失败/重试/返回。
- [x] 3.3 重构并让第 3 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 4. 周视图七列、历史 72dp 与 12sp

- [x] 4.1 写/确认测试：weekGrid_rendersSevenColumnsAndHourRuler；weekReference_compactHourLabels_leaveWidthToDateColumns；外观参数：小时跨度 72，泳道与全天标题字号 12（历史 test name；当前为「外观参数：小时跨度 36，泳道与全天标题字号 12」）；weekReference_noHourGridLines_leaveCleanSwimlanes；weekGrid_emptyWeek_keepsGrid；weekGrid_verticalScrollDoesNotChangeWeek（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 4.2 实现：七列/刻度/无横线不变；小时 72dp、泳道/全天 12sp + textScaler；全天两行 +N 不变（历史口径；当前 delta/主规格与测试为 36dp，全天区为一行横条加一行 +N）。
- [x] 4.3 重构并让第 4 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 5. 周视图业务时刻、名称与跨天多段

- [x] 5.1 写/确认测试：weekGrid_positionsByBusinessMinute；weekBlock_usesLowSaturationTint；calendarApi_keepsBusinessWallClockMinutes；weekGrid_splitsLateNightSegment；calendarApi_missingTimeFailsWithoutPlaceholder；点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情；weekGrid_wrapsNameWithinBlockBounds；weekGrid_wrapDoesNotMoveTimeGeometry；weekReference_continuationMarkDoesNotConsumeNameWidth；完全相同的时段只有 +2，不画任一任务普通条；weekGrid_splitsCrossDayAtBusinessMidnight；weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive；weekGrid_clipsToWeekAndMarksContinuation；weekGrid_endAtMidnight_hasNoNextDaySegment；weekGrid_zeroDurationMarkerStaysAtStart；weekGrid_sameDayMultiplePieces_withPlus2（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 5.2 实现：真实墙钟分钟定位；普通块详情/+n 浮窗入口；跨天按日切分且同日允许多普通段；名称换行/续接不回退。
- [x] 5.3 重构并让第 5 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 6. 重叠真实边界分段核心

- [x] 6.1 写/确认测试：部分重叠只拆出冲突段，被完全覆盖的任务没有普通条；端点相接不算重叠，两个任务都保留普通条；完全相同的时段只保留聚合区段，不保留任一任务普通条；多个分离冲突各自分段，不合并成一条长冲突；传递重叠按三个真实边界分段，不完全覆盖的尾段保留；weekOverlap_normalIntersection_counts；零时长标记不参与重叠拆分，也不虚构时长；完整全天任务不参与下方冲突，也不因冲突被拆成普通条（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 6.2 实现：按真实半开区间活动集合扫描；+n=段内任务数；完全/部分/多处/计数变化；端点、最小矩形、零时长、全天排除；不吞并传递组。
- [x] 6.3 重构并让第 6 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 7. 重叠块渲染、连续适配与短段

- [x] 7.1 写/确认测试：部分重叠：10:00 显示 +2，B 无普通条，标记占满泳道宽；overlapBlock_narrowScale_showsColorTabs；weekGrid_minimumHitRect_noOverlapCount；weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable；weekGrid_dayEndMinimumRect_clipsToCanvas；weekGrid_zeroDurationMarkerStaysAtStart_semanticsClickable（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 7.2 实现：全宽普通/+n 块、同宽贴合、标签色窄标；短任务最小矩形不参与统计；稳定 Key/语义/焦点，不新增短任务列表。
- [x] 7.3 重构并让第 7 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 8. 浮窗内容、跨段真实起止与无障碍

- [x] 8.1 写/确认测试：点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情；overlapPopover_narrowScale_staysInSafeArea；overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle；overlapPopover_excludesOutsideTasks；overlapPopover_detailUsesFieldPageActionsAndRealDeps<br>浮窗任务行打开详情，返回后仍是周视图；overlapPopover_detailUsesFieldPageActionsAndRealDeps；点击浮窗外关闭并回到周视图，不误进日视图；overlapPopover_a11y_focusSemantics48dp（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 8.2 实现：锚定/安全区/内部滚动；只列本段、真实完整起止、顺序去重、长标题；复用 FieldPageActions + 真实 deps；关闭/详情返回保滚动；焦点/48dp。
- [x] 8.3 重构并让第 8 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 9. 周/月日期标记去黑色选中轮廓

- [x] 9.1 写/确认测试：周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图；月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周；calendarDateMarker_todaySelected_noDoubleOutline；calendarDateMarker_narrowScale_noOverflow（实际 test name 已对齐；证据见 test-plan 与实现报告）
- [x] 9.2 实现：月格/周日期轴移除 ink 圆/框；今天 butter 保留；同日不叠加；日期点击/日视图/年月面板不变；窄屏 1.3 不溢出。
- [x] 9.3 重构并让第 9 组测试转绿；既有 baseline green 守卫保持绿，不弱化断言

## 10. 整合全量证据与最终核对

- [x] 10.1 完成最终全量：`flutter test --no-pub -r expanded` → +2479 All tests passed, exit 0；`flutter analyze --no-pub` → No issues found!, exit 0；`dart format --output=none --set-exit-if-changed` → 38 files, 0 changed
- [x] 10.2 已按最终真实结果更新 test-plan（73/73 green）与主/补充台账；verify.md 已按 instructions 生成
- [x] 10.3 已完成范围/台账/证据核对；源码 2d664e9 已推 dev，本记录随验证文档提交，APK code14 已构建并验签、提供本地产物，未上传部署；未改已审 proposal/design/spec/review
