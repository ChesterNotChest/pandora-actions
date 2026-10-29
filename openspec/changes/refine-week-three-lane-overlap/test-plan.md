# Test Plan

本文件只做 Requirement / Scenario 到实际测试文件与测试名的映射；运行命令、通过/失败和截图证据统一记录在 `verify.md`。

| Requirement | Scenario | Test File | Test Name |
|---|---|---|---|
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | 按分钟定位任务 | `pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart` | `weekGrid_positionsByBusinessMinute` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | 周任务块为无边框浅色矩形 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_blockFillUsesTagTint_notOnlyAccent` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | `pandora_actions/test/api_field/calendar_api_test.dart` | `calendarApi_keepsBusinessWallClockMinutes` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | 深夜任务仍可定位 | `pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart` | `weekGrid_splitsLateNightSegment` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | 缺失时刻如实失败 | `pandora_actions/test/api_field/calendar_api_test.dart` | `calendarApi_missingTimeFailsWithoutPlaceholder` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务按业务时刻定位 | 普通块进详情而聚合块进浮窗 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_popover_listsAllFourIncludingDirectTasks` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | `pandora_actions/test/field/calendar/calendar_week_grid_test.dart` | `weekGrid_wrapsNameWithinBlockBounds` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | `pandora_actions/test/field/calendar/calendar_week_grid_test.dart` | `weekGrid_wrapDoesNotMoveTimeGeometry` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务名称按块内高度换行 | 续接提示不占名称列 | `pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart` | `weekReference_continuationMarkDoesNotConsumeNameWidth` |
| `specs/frontend--field-calendar/spec.md` → 周视图任务名称按块内高度换行 | 聚合块不显示单条任务名 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns` |
| `specs/frontend--field-calendar/spec.md` → 周视图跨天任务按日切分 | 同日多段普通块 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores` |
| `specs/frontend--field-calendar/spec.md` → 同日重叠按真实半开边界分段 | 部分重叠只按交集并排 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN` |
| `specs/frontend--field-calendar/spec.md` → 同日重叠按真实半开边界分段 | 真实端点相接不计重叠 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_endpointTouch_startsNewGroup` |
| `specs/frontend--field-calendar/spec.md` → 周视图连通组峰值决定列宽 | 独立单条与纯两条、纯三条组使用各自宽度 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `weekThreeLane_independentSingleGroup_usesFullWidth`; `personWeek_threeOverlaps_showThreeColumnsWithoutPlusN` |
| `specs/frontend--field-calendar/spec.md` → 周视图连通组峰值决定列宽 | 连通组峰值决定列宽且组内暂时单条不扩宽 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `weekThreeLane_peakFourGroup_keepsFixedThirds_whenOnlyOneTaskRemains`; `personWeek_longAB_stayContinuousInCompactHeight396` |
| `specs/frontend--field-calendar/spec.md` → 周视图第三列承载区间总数聚合 | 两条完全重叠显示两列 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN`; `weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN` |
| `specs/frontend--field-calendar/spec.md` → 周视图第三列承载区间总数聚合 | 三条完全重叠显示三列 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_pureThreeGroup_usesThirds_withoutPlusN` |
| `specs/frontend--field-calendar/spec.md` → 周视图第三列承载区间总数聚合 | 四条重叠前两列直显且第三列为 `+4` | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_fourSimultaneous_thirdShowsPlus4_totalCount`; `weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns` |
| `specs/frontend--field-calendar/spec.md` → 周视图第三列承载区间总数聚合 | 八条重叠第三列为 `+8` | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_eightSimultaneous_thirdShowsPlus8_notHiddenCount`; `weekThreeLane_eightTasks_showPlus8_withEightColorTabs` |
| `specs/frontend--field-calendar/spec.md` → 周视图第三列承载区间总数聚合 | 长任务可多个不连续聚合区间且中间恢复直显 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_longTask_multipleAggregateSections_thenReturns` |
| `specs/frontend--field-calendar/spec.md` → 周视图重叠列位保持连续 | 长任务 A/B 跨多次密度变化保持列位与宽度 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart`; `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores`; `personWeek_longAB_stayContinuousInCompactHeight396` |
| `specs/frontend--field-calendar/spec.md` → 同任务相邻直显区间合并 | A/B 整矩形连续且 C 在聚合前后多段恢复 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart`; `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `weekThreeLane_longABC_withLocalD_keepsABContinuous_andCRestores`; `personWeek_longAB_stayContinuousInCompactHeight396` |
| `specs/frontend--field-calendar/spec.md` → 同任务相邻直显区间合并 | 长任务多个聚合区间之间的直显段合并 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_longTask_multipleAggregateSections_thenReturns` |
| `specs/frontend--field-calendar/spec.md` → 重叠分段排除端点与全天对象 | 正常相交任务仍计入该段 | `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_pureTwoGroup_usesHalfWidths_withoutPlusN` |
| `specs/frontend--field-calendar/spec.md` → 重叠分段排除端点与全天对象 | 最小矩形与零时长不参与统计 | `pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart` | `weekGrid_minimumHitRect_noOverlapCount` |
| `specs/frontend--field-calendar/spec.md` → 重叠分段排除端点与全天对象 | 全天任务不参与泳道聚合 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart`; `pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart` | `weekThreeLane_allDay_doesNotIncreaseIntervalCount`; `weekThreeLane_allDayAndZeroDuration_doNotIncreaseCount` |
| `specs/frontend--field-calendar/spec.md` → 聚合块与相邻任务条的连续适配 | 聚合块与相邻块连续贴合 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_fourTasks_renderTwoDirectAndThirdPlus4EqualColumns` |
| `specs/frontend--field-calendar/spec.md` → 聚合块与相邻任务条的连续适配 | 窄屏色标仍可辨认 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_eightTasks_showPlus8_withEightColorTabs` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗锚定与尺寸 | 浮窗锚定且不遮挡所点聚合块 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_popover_listsAllFourIncludingDirectTasks` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗锚定与尺寸 | 窄屏与大字号边界不溢出 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_narrowScale_staysInSafeArea` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗任务清单 | 打开浮窗列出此段确切任务 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `weekThreeLane_popover_listsAllFourIncludingDirectTasks` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗任务清单 | 跨多个聚合段的任务保持真实起止与顺序 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗任务清单 | 段外任务不进入浮窗 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_excludesOutsideTasks` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗任务清单 | 每条任务整行使用标签底色 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_eachTaskRowUsesFullTagTint` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗交互与无障碍 | 点项进详情并返回保留滚动 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_detailUsesFieldPageActionsAndRealDeps` |
| `specs/frontend--field-calendar/spec.md` → 重叠段浮窗交互与无障碍 | 读屏与键盘可操作 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `overlapPopover_a11y_focusSemantics48dp` |
| `specs/frontend--field-calendar/spec.md` → 周/月日期标记不以黑色轮廓表示选中 | 今天保留黄色提示 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `calendarDateMarker_todaySelected_noDoubleOutline` |
| `specs/frontend--field-calendar/spec.md` → 周/月日期标记不以黑色轮廓表示选中 | 窄屏与大字号不因去轮廓而溢出 | `pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart` | `calendarDateMarker_narrowScale_noOverflow` |
| `specs/frontend--field-person-calendar/spec.md` → 共享日志 marker 与日周月任务布局 | 周任务泳道与日志日轴 | `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll`; `personWeek_threeOverlaps_showThreeColumnsWithoutPlusN` |
| `specs/frontend--field-person-calendar/spec.md` → 共享日志 marker 与日周月任务布局 | +n 简单任务列表 | `pandora_actions/test/field/person_calendar/person_calendar_week_test.dart` | `personWeek_fourOverlaps_showThirdColumnPlus4_andPopoverAll` |

## Coverage Notes

- 本表只映射行为场景与测试名，不声明任何测试已通过；实际运行证据见 `verify.md`。
- 视觉夹具状态合法性另有 `pandora_actions/test/field/calendar/calendar_visual_fixture_contract_test.dart` 守卫，日历截图夹具只允许进行中/已关闭。
- local/UTC 夹具输入回归映射到 `pandora_actions/test/field/calendar/calendar_week_fixture_layout_test.dart` 的 `weekThreeLane_visualDayFixture_localWallClockNormalized` 与 `weekThreeLane_visualDayFixture_computesWithBoundedColumns`；运行证据见 `verify.md`。
- 主周与人员紧凑周的真实 Flutter 截图证据由 `pandora_actions/test/field/calendar/week_three_lane_screenshot_test.dart` 生成，不使用 SVG 或设计稿冒充 APP。
