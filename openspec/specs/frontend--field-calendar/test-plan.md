# frontend--field-calendar 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 横向滑动翻阅相邻日期范围 | 三种视图按各自粒度翻阅 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::左右滑动翻月、翻周、翻日，保持层级并更新日期查询 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 翻日跨周及快速连续翻阅 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 文字上横拖达到阈值仍翻页 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::periodSwipe_taskTextReachesThreshold_flips | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 横向滑动翻阅相邻日期范围 | 短横拖与纵向手势不翻页 | 已覆盖 | [calendar_period_swipe_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_swipe_test.dart)::短横拖和纵向下拉不翻月，纵向刷新仍可用 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 加载或失败状态随页运动 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::新月份读取中也能看到页面滑入，数据到达后就地更新 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 快速连续与中途离开 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::快速连续左滑三次仍逐次前进，落位后不残留中间页 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 纵向与标题手势不误翻 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::periodFlip_taskTextShortDrag_andVertical_doNotFlip | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 翻页状态、快速连续与中断收束 | 标题手势达到阈值仍翻页 | 已覆盖 | [calendar_period_animation_test.dart](../../../pandora_actions/test/field/calendar/calendar_period_animation_test.dart)::periodSwipe_taskTextReachesThreshold_flips | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 三个任务行以内 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::三条以内显示任务行且没有省略号提示 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 超过三个任务行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::五条任务显示前三条与省略号提示，且不写 +n 计数 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 省略号进入所在周 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::点击日期格、省略号与任务行都进入同一个周视图，任务行不直接进详情 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 查看未显示任务 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::日视图可看到该日完整任务，包含月格中未显示的任务 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 计数按任务而非文字行 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::计数按任务条目：超长标题仍是一条任务行 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月格最多三个任务行并可进入所在周 | 长标题静态可读路径 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::monthBar_longTitle_staticEllipsis | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月周任务条仅显示任务名称 | 月周名称与日状态 | 已覆盖 | [field_calendar_page_test.dart](../../../pandora_actions/test/field/calendar/field_calendar_page_test.dart)::任务块使用低饱和半透明底色与细边界，不是高饱和实心块<br>[calendar_visual_test.dart](../../../pandora_actions/test/field/calendar/calendar_visual_test.dart)::状态、起止与发起/接收层级完整 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 月周任务条仅显示任务名称 | 周时间块不省略状态语义 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_showsNameOnly_statusInSemantics | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 参考图只限定周视图主体结构 | 采用主体结构而不照搬内容 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_referenceStructure_noChrome | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 参考图只限定周视图主体结构 | 参考图中的全天区不成为要求 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_hasNoAllDayStrip | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 周的范围 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_sevenColumns_mondayToSunday_headerRange | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 跨月或跨年 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_crossMonthAndYear_keepsSevenDays | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 窄屏七列日期可读 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_narrowScale_keepsSevenColumnsReadable | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图按周一开始并采用固定日期轴 | 日期轴固定而网格滚动 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_fixedDateAxis_whileTimelineScrolls | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期轴与二十四小时时间网格 | 七列与小时刻度同时成立 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_rendersSevenColumnsAndHourRuler | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期轴与二十四小时时间网格 | 空周仍保留网格 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_emptyWeek_keepsGrid | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图使用七列日期轴与二十四小时时间网格 | 纵向滚动不翻周 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_verticalScrollDoesNotChangeWeek | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 默认定位到 07:00 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_defaultsTo0700 | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 更早任务进入初始视口 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_usesVisibleSegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图初始滚动取本周可见片段 | 跨周任务按本周裁剪后的片段定位 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_initialScroll_clipsCrossWeekTask | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 按分钟定位任务 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_positionsByBusinessMinute | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_keepsBusinessWallClockMinutes | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 深夜任务仍可定位 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_splitsLateNightSegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务按业务时刻定位 | 缺失时刻如实失败 | 已覆盖 | [calendar_api_test.dart](../../../pandora_actions/test/api_field/calendar_api_test.dart)::calendarApi_missingTimeFailsWithoutPlaceholder | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_wrapsNameWithinBlockBounds | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | 已覆盖 | [calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekGrid_wrapDoesNotMoveTimeGeometry | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 两日任务分段 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_splitsCrossDayAtBusinessMidnight | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 周边界续接 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_clipsToWeekAndMarksContinuation | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 结束于午夜不进入次日 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_endAtMidnight_hasNoNextDaySegment | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 周视图跨天任务按日切分 | 零时长任务可见 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_zeroDurationMarkerStaysAtStart | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 同日重叠任务并排显示 | 两个重叠任务并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_overlapsSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 同日重叠任务并排显示 | 端点相接不并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 同日重叠任务并排显示 | 三个重叠任务等分宽度 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_threeOverlapsEqualWidth | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 短任务提升高度仍不覆盖 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_minimumHitRect_staysSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 一分钟端点相接仍按最终矩形并排 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_oneMinuteEndpoints_collideSideBySide | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 短任务与零时长最小可操作矩形 | 日终短任务留在画布内 | 已覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekGrid_dayEndMinimumRect_clipsToCanvas | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 月条长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_monthBarStaysStatic | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 周时间块长名称保持不动 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_weekBlockWrapsWithoutAutoScroll | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 日卡名称最多两行 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_dayCardMaxTwoLines | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 日历视图文本不自动滚动 | 完整名称可由语义与详情取得 | 已覆盖 | [calendar_text_gesture_test.dart](../../../pandora_actions/test/field/calendar/calendar_text_gesture_test.dart)::calendarText_fullTitleInSemanticsAndDetail | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`a68443cb0307e851e26a8e1e3e9c7ba0fb1eeeead8a00b025000fada131d7a4a`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。
