# Test Plan

| Requirement | Scenario | 位置 | 断言要点 |
|---|---|---|---|
| 周视图以固定全天区承载连续整日片段 | 单行横条在后续日期顺延 | `calendar_week_time_layout_test.dart`（`weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd`） | 隐藏数 `[2,1,0,0,0,0,0]`；A 周一、B 周二、C 周三轮到该行 |
| 同上 | 隐藏日期断开横条 | 同上（`weekGrid_allDay_overlappingRunsShareSingleRowAndHideExtras`） | 被折叠任务从轮到它的首日起条，不跨折叠日连接 |
| 同上 | 同日超过一条横条按日计数 | `calendar_week_grid_test.dart`（`weekGrid_allDayBand_singleRowShowsMergedHiddenCount`） | 只画一条横条，计数行显示 `+2`，点击进入完整列表 |
| 同上 | 跨天同数合并为一个 +N | 同上 | 只在落点日期列出现一个 `+2`，与其相邻且同数的日期列不重复出现 |
| 同上 | 全天区与 +N 不随泳道滚动 | `calendar_week_grid_test.dart`（`weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll`） | 滚动后全天区与 `+N` 位置不变 |
| 同上 | 无整日片段不占高 | `calendar_week_grid_test.dart`（`weekGrid_allDayBand_...`） | 无整日片段时不渲染全天带 |
| 周视图使用七列日期泳道与二十四小时时间轴 | 泳道与全天字号紧凑但语义完整 | `calendar_week_reference_visual_test.dart` | 全天横条保持单行，`+N` 计数行独立存在 |
| 重叠分段排除端点与全天对象 | 全天任务不参与泳道聚合 | `calendar_week_overlap_markers_test.dart` | 整日任务只进全天区，`+n` 不因它加一 |
| 周布局单行容量 | 夹具整日任务被折叠 | `calendar_week_fixture_layout_test.dart` | 全天片段只剩一段，隐藏计数非零 |
