# Test Plan

## Test Plan

| Requirement | Scenario | Test File | Test Name | Initial State |
|---|---|---|---|---|
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 七列与小时刻度同时成立 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_rendersSevenColumnsAndHourRuler | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 紧凑小时刻度为日期列让宽 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_compactHourLabels_leaveWidthToDateColumns | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 小时泳道高度按可读性增大 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 外观参数：小时跨度 72，泳道与全天标题字号 12 | 🔴 red（RED 文件现值 80，需按设计 72 改断言） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 时间轴不画满横向小时格线 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_noHourGridLines_leaveCleanSwimlanes | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 泳道与全天字号紧凑但语义完整 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 外观参数：小时跨度 72，泳道与全天标题字号 12 | 🔴 red（待改 12sp/72 断言） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 空周仍保留泳道与刻度 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_emptyWeek_keepsGrid | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 按分钟定位任务 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_positionsByBusinessMinute | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 周任务块为无边框浅色矩形 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_usesLowSaturationTint | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_keepsBusinessWallClockMinutes | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 深夜任务仍可定位 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsLateNightSegment | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 缺失时刻如实失败 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_missingTimeFailsWithoutPlaceholder | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 普通块进详情而聚合块进浮窗 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapsNameWithinBlockBounds | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapDoesNotMoveTimeGeometry | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 续接提示不占名称列 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_continuationMarkDoesNotConsumeNameWidth | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 聚合块不显示单条任务名 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 完全相同的时段只有 +2，不画任一任务普通条 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 两日任务分段 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsCrossDayAtBusinessMidnight | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 跨多日的首末边界留泳道、中间整日到顶部 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 周边界续接 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_clipsToWeekAndMarksContinuation | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 结束于午夜不进入次日 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endAtMidnight_hasNoNextDaySegment | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 零时长任务可见 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_zeroDurationMarkerStaysAtStart | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 同日多段普通块 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_sameDayMultiplePieces_withPlus2 | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务按真实边界分段 | 部分重叠只聚合交集 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 部分重叠只拆出冲突段，被完全覆盖的任务没有普通条 | 🔴 red（RED 日志：22 项中 9 项布局 RED） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务按真实边界分段 | 真实端点相接不计重叠 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 端点相接不算重叠，两个任务都保留普通条 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 完全重叠只显示 +2 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 完全相同的时段只保留聚合区段，不保留任一任务普通条 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 一长任务多处独立 +2 且中间仍显示 A | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 多个分离冲突各自分段，不合并成一条长冲突 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠聚合计数与不吞并 | 起止变化时 +n 随区间准确改变 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 传递重叠按三个真实边界分段，不完全覆盖的尾段保留 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 正常相交任务仍计入该段 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | weekOverlap_normalIntersection_counts | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 最小矩形与零时长不参与统计 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 零时长标记不参与重叠拆分，也不虚构时长 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠分段排除端点与全天对象 | 全天任务不参与泳道聚合 | pandora_actions/test/field/calendar/calendar_week_overlap_layout_test.dart | 完整全天任务不参与下方冲突，也不因冲突被拆成普通条 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 聚合块与相邻任务条的连续适配 | 聚合块与相邻块连续贴合 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 部分重叠：10:00 显示 +2，B 无普通条，标记占满泳道宽 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 聚合块与相邻任务条的连续适配 | 窄屏色标仍可辨认 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapBlock_narrowScale_showsColorTabs | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 短任务提升高度仍不覆盖 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_minimumHitRect_noOverlapCount | 🔴 red（旧用例需改造） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 一分钟端点相接不并排且语义可定位 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_oneMinuteEndpoints_notPlus2_semanticsLocatable | 🔴 red（拟新增/改造） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 日终短任务留在画布内 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_dayEndMinimumRect_clipsToCanvas | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小矩形不参与重叠统计 | 零时长任务可见且语义完整 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_zeroDurationMarkerStaysAtStart | 🟢 baseline green（布局基线；点击/语义待补） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗锚定与尺寸 | 浮窗锚定且不遮挡所点聚合块 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗锚定与尺寸 | 窄屏与大字号边界不溢出 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_narrowScale_staysInSafeArea | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 打开浮窗列出此段确切任务 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击 +2 打开锚定浮窗，列出两条任务，点击行打开详情 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 跨多个聚合段的任务保持真实起止与顺序 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_crossSegmentTask_keepsRealStartEndOrderLongTitle | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗任务清单 | 段外任务不进入浮窗 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_excludesOutsideTasks | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 点项进详情并返回保留滚动 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 浮窗任务行打开详情，返回后仍是周视图 | 🔴 red（RED 日志；真实内容断言待补） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 浮窗详情复用依赖快照并显示真实内容 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_detailUsesFieldPageActionsAndRealDeps | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 关闭浮窗回到原泳道 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 点击浮窗外关闭并回到周视图，不误进日视图 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 重叠段浮窗交互与无障碍 | 读屏与键盘可操作 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | overlapPopover_a11y_focusSemantics48dp | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 今天保留黄色提示 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 选中日期没有黑色圈或框 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 月视图去掉所选日黑色圆圈，今天仍为黄色，点击日期仍进周 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 今天与选中同日不叠加轮廓 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | calendarDateMarker_todaySelected_noDoubleOutline | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 日期点击与日视图不变 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | 周视图去掉所选日黑色边框，今天仍为黄色，点击日期仍进日视图 | 🔴 red（RED 日志） |
| specs/frontend--field-calendar/spec.md → 周/月日期标记不以黑色轮廓表示选中 | 窄屏与大字号不因去轮廓而溢出 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | calendarDateMarker_narrowScale_noOverflow | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 有授权待审核任务时启用并进入带筛选总表 | pandora_actions/test/field/home/home_review_entry_test.dart | 授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | 🔴 red（bell 7 项中 6 RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 无授权待审核任务时保持禁用 | pandora_actions/test/field/home/home_review_entry_test.dart | 加载中、真实空结果、失败三种状态可区分且失败不当成 0 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 注入回调后进入 | pandora_actions/test/field/home/home_review_entry_test.dart | 授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 未注入回调时禁用 | pandora_actions/test/field/home/home_review_entry_test.dart | bell_disabledWithoutProbeOrAction | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 加载中与读取失败不伪装成空 | pandora_actions/test/field/home/home_review_entry_test.dart | 加载中、真实空结果、失败三种状态可区分且失败不当成 0 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 返回或刷新后重算资格 | pandora_actions/test/field/home/home_review_entry_test.dart | 下拉刷新重算，旧请求迟到不能覆盖新结果 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 会话切换不继承旧资格 | pandora_actions/test/field/home/home_review_entry_test.dart | 账号切换后旧账号迟到响应不能启用新账号铃铛 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 资格与列表竞态为空仍显示空态 | pandora_actions/test/field/home/home_review_entry_test.dart | 预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | 🔴 red（bell RED） |
| specs/frontend--field-home/spec.md → 首页独立待审核入口 | 只可见不等于有审核资格 | pandora_actions/test/field/home/home_review_entry_test.dart | bell_visibleButNotReviewable_doesNotGrantReviewActions | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 逐级返回 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 🟢 baseline green（2 条 nav 基线，0856eea） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 详情始终顶层可见 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 🟢 baseline green（2 条 nav 基线，0856eea） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 依赖跨根路由仍可用 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | homeExpanded_dependencyScope_pushedRoute_keepsRealDeps | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-home-expanded/spec.md → 展开页允许滚动并遵循三级返回 | 权限变化或刷新失败后的返回 | pandora_actions/test/field/home/home_expanded_navigation_test.dart | homeExpanded_detailReturn_removedTaskNotShown | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 从首页铃铛进入时只预选待审核 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_selectsOnlyPending_firstRequestPending | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 日历入口仍默认全选 | pandora_actions/test/field/home/home_review_entry_test.dart | 普通打开任务总表仍默认全选，不携带 status 查询 | 🟢 baseline green（bell 文件 1 条基线） |
| specs/frontend--field-task-overview/spec.md → 待审核入口复用任务总表并预选状态 | 预选状态不授予审核动作 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_doesNotAddReviewActions | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 预选列表正常显示并可返回 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_visibleList_returnsHome | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 状态变化后为空仍显示真实空态 | pandora_actions/test/field/home/home_review_entry_test.dart | 预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | 🔴 red（bell RED） |
| specs/frontend--field-task-overview/spec.md → 预选状态下的空态、失败与返回 | 读取失败与重试保留筛选 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_failureRetryKeepsFilter | 🔴 red（拟新增，待补齐） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 关闭部分状态 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | 生成三个不同任务的图标卡片示例 | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 全部熄灭与重新点亮 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | 生成三个不同任务的图标卡片示例 | 🟢 baseline green（既有守卫，未重跑） |
| specs/frontend--field-task-overview/spec.md → 状态标签并集筛选 | 未知或空初始状态回退全选 | pandora_actions/test/field/task_overview/task_overview_page_test.dart | pendingPreset_unknownStatusFallsBackToAll | 🔴 red（拟新增，待补齐） |

## Coverage Notes

- 本表覆盖 change 内 4 个 delta spec 的全部 73 个 Scenario（calendar 51、home 9、home-expanded 4、task-overview 9），无未映射项。
- 审查门禁：第 2 轮 `APPROVE_WITH_CHANGES` / `CHANGES_APPLIED: yes`（hash `644a9f…`），本表与 tasks 在门禁后生成。
- 既有守卫：日历/总表/周视图的相关测试保持 `🟢 baseline green（既有守卫，未重跑）`；首页导航 2 条基线已在 `0856eea` 为 green（详情 current/滚动位置），但不含真实详情数据断言。
- 新增 RED 证据：日历 `calendar_week_overlap_layout_test.dart` + `calendar_week_overlap_markers_test.dart` 共 22 项、19 RED（布局 9 / widget 10）；bell `home_review_entry_test.dart` 7 项、6 RED；导航 2 项 baseline green。
- 日历两个 RED 文件目前在 `.cache/fix-week-overlap-markers` 工作树，父侧 ff 同步到本 worktree 后路径与表中一致；本计划按目标路径登记。
- 标 `🔴 red（拟新增，待补齐）` 的行是精确拟增加测试名；实现 DSH 必须按此名补齐并保留完整 GIVEN/WHEN/THEN 断言，不以相似名称或仅不抛异常代替。
- 外观参数本轮设计为 72dp/12sp；日历 RED 文件当前“外观参数：小时跨度 80…”需按设计改为 72 后重跑，不能把 80 当验收值。
- 浮窗详情须复用 `FieldPageActions.openTaskDetail` 与真实 `FieldPageDependencies`；跨聚合段任务须显示任务真实完整起止，不能显示聚合段起止。
- 未实现前不得把任何 `🔴` 行写成通过；本阶段未运行实现测试，未生成 verify。
