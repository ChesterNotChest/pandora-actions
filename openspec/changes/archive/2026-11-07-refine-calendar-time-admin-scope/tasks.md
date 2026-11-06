> 归档准备复核（2026-11-06）：本清单保留当时实施记录，28/28 已勾选，不重写历史。组 1.2/1.5 的「一般编辑/重提仅日期」、组 2.7/2.8 中依赖旧最终矩形/全宽块的布局、组 4.3 的 84 小时基准均已被后续 change 改写为完整时分与全天任务、36dp、最多三列/4 条起第三列；组 3 的 Web 任务退役与开放登录仍与主规格一致。当前证据与 `--skip-specs` 结论见 [archive-review.md](archive-review.md)。

## 1. A — 时间创建

- [x] 1.1 Write failing tests: `newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes`, `newTask_cancelDateOrTime_keepsDraft`, `newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting`, `newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay`, `newTask_rejectsReversedMinuteDeadline`, `editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges`；覆盖 `frontend--field-task-detail` 的 6 个场景，先确认失败原因为缺少时分界面/提交或既有日粒度假设，不破坏现有日期测试。
- [x] 1.2 Implement: 只读日期时间入口、默认跨日、完整时刻校验与创建请求时分提交；一般编辑/重提保持既有日期编辑和原时刻。
- [x] 1.3 Refactor: 抽取共用选择器/格式化；运行 `task_create_page_test.dart`、`task_detail_page_test.dart`、`task_detail_api_test.dart` 及既有日期/模型测试，旧行为不回退。
- [x] 1.4 Write failing API/time-zone test: `createRequest_keepsSelectedMinutesInBusinessTime`，覆盖创建请求的 `startTime`/`endTime` 分钟和业务偏移；确认当前缺失测试或旧日粒度断言是唯一失败原因。
- [x] 1.5 Implement/refactor: 保持 `BusinessTime` 编解码与既有失败映射，让 1.4 转绿；如无需生产改动，只补测试并记录该事实。

## 2. B — 日历

- [x] 2.1 Write failing tests: `calendarApi_keepsBusinessWallClockMinutes`、`calendarApi_missingTimeFailsWithoutPlaceholder`、`weekGrid_positionsByBusinessMinute`、`weekGrid_splitsCrossDayAtBusinessMidnight`、`weekGrid_clipsToWeekAndMarksContinuation`、`weekGrid_endAtMidnight_hasNoNextDaySegment`、`weekGrid_zeroDurationMarkerStaysAtStart`；覆盖周视图时刻数据、跨天切段与失败边界，先确认失败原因为仍丢时分或仍按日期条布局。
- [x] 2.2 Implement: `CalendarTask` 保留完整业务墙钟，API 映射保留时分，新增周时间纯布局（逐日切段、周界裁剪、零时长标记）；不新增后端字段或端点。
- [x] 2.3 Refactor: 清理旧周条布局入口与其过期测试断言；运行数据适配、布局和既有月/日日期归属测试，确认月/日归属不因时间保留而变化。
- [x] 2.4 Write failing tests: `weekGrid_rendersSevenColumnsAndHourRuler`、`weekGrid_sevenColumns_mondayToSunday_headerRange`、`weekGrid_crossMonthAndYear_keepsSevenDays`、`weekGrid_narrowScale_keepsSevenColumnsReadable`、`weekGrid_fixedDateAxis_whileTimelineScrolls`、`weekGrid_emptyWeek_keepsGrid`、`weekGrid_initialScroll_defaultsTo0700`、`weekGrid_initialScroll_usesVisibleSegment`、`weekGrid_initialScroll_clipsCrossWeekTask`；覆盖周结构、固定日期轴、空态和按本周裁剪片段的初始滚动。
- [x] 2.5 Implement: 七列日期轴 + 24 小时时间画布、07:00/可见片段初始滚动、空/加载/失败结构保持；按既有纵向主滚动接入刷新，不改变横拖翻页阈值。
- [x] 2.6 Write failing tests: `weekGrid_overlapsSideBySide`、`weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate`、`weekGrid_threeOverlapsEqualWidth`、`weekGrid_minimumHitRect_staysSideBySide`、`weekGrid_oneMinuteEndpoints_collideSideBySide`、`weekGrid_dayEndMinimumRect_clipsToCanvas`；覆盖同日重叠、真实端点、短任务/零时长最小矩形和日终边界。
- [x] 2.7 Implement: 按最终可见/命中矩形做横向并排；正常片段保留真实顶底，短任务最小矩形只作高度例外且不纵向移位，最终矩形限制在列与 `00:00–24:00` 内。
- [x] 2.8 Write failing tests: `weekGrid_wrapsNameWithinBlockBounds`、`weekGrid_wrapDoesNotMoveTimeGeometry`、`calendarText_monthBarStaysStatic`、`calendarText_weekBlockWrapsWithoutAutoScroll`、`calendarText_dayCardMaxTwoLines`、`calendarText_fullTitleInSemanticsAndDetail`、`weekBlock_showsNameOnly_statusInSemantics`、`weekBlock_usesLowSaturationTint`、`taskTint_consistentAcrossCalendarViews`、`weekOverlapBlocks_keepVisibleBoundaries`；覆盖块内换行、静态文本、名称/状态语义和低饱和着色。
- [x] 2.9 Implement: 移除日历内 `OverflowText` 自动滚动，周块静态自然换行且不改块矩形，月条单行、日卡最多两行；完整名称置语义与详情，保留既有色彩令牌。
- [x] 2.10 Write failing tests: `periodSwipe_taskTextReachesThreshold_flips`、`periodFlip_taskTextShortDrag_andVertical_doNotFlip`、`weekGrid_verticalScrollDoesNotChangeWeek`、`calendarText_dragStaysStatic_andUsesPageThreshold`、`calendarText_doesNotConsumePageHorizontalSwipe`、`calendarText_noAutoScrollOrDragHint`；覆盖文字上短拖不翻、达阈值翻页、纵向只滚动和禁止文字横移。
- [x] 2.11 Implement: 统一文字静止与页面翻页阈值，保留短拖/纵向/迟到响应/连续翻页/辅助技术边界；完成 D3/D5 手势接线。
- [x] 2.12 Refactor/regression: 运行 `test/field/calendar`、`test/api_field/calendar_api_test.dart`、`test/core/ui/pull_to_refresh_test.dart`、`overflow_text_test.dart`、`overflow_blocks_test.dart` 及相关视觉/动画测试，复用既有正确断言，不把旧周条测试强行改成绿灯。

## 3. C — Web + auth

- [x] 3.1 Write failing tests: `adminNav_hasNoTaskManagementEntryOrGroupCopy`、`tasksRouteAndPageBindingsRemoved`、`tasksDeepLinkShowsNotFound`；覆盖 Web 任务管理导航、路由、绑定与深链删除，保留目标管理入口。
- [x] 3.2 Implement: 删除 `AdminRoutes.tasks`、导航任务项、任务页面/功能目录、页面绑定与页面依赖；分组名收缩为「目标」，`/tasks` 走工作区页面不存在。
- [x] 3.3 Refactor/regression: 运行 `test/admin/shell` 与保留的 Web 页面绑定测试；同时运行 `task_create_page_test.dart`、`task_detail_page_test.dart`、`field_calendar_page_test.dart`、`api_field/calendar_api_test.dart`，确认其他路由、目标入口、登录外壳和手机任务能力不破损。
- [x] 3.4 Write failing tests: `employeeCanEnterAdminWorkspace`、`positionChangeDoesNotClearAdminSession`、`unknownWrongDisabled_showSameAuthFailure`、`employeeCanLoginToAdminConsole`、`employeeAdminLoginIsGrantedWithoutPositionGate`、`positionChangeDoesNotDenyAdminSession`、`validEmployeeCredentialsReachAdminLoginWithoutPositionRejection`；覆盖非管理员准入、职位变化不清会话和统一认证失败。
- [x] 3.5 Implement: 服务端管理端登录/会话/当前身份去掉职位准入；保留账号存在性保护、统一凭据失败、频控与资源权限矩阵；前端只按凭据/服务端准入显示，不推断停用原因。
- [x] 3.6 Refactor/regression: 更新后端认证测试与 `admin_admission_test.dart` 的旧职位拒绝断言；运行 `AuthServiceTest`、`AuthControllerTest`、`PermissionEvaluatorTest`、`test/admin/shell`，不修改手机任务能力或任务 API。
- [x] 3.7 Run full affected suites once and record real evidence: 清空 `HTTP_PROXY`/`HTTPS_PROXY`、设 `NO_PROXY=localhost,127.0.0.1,::1`；所有新增/改动测试转绿，复用的既有测试经复核，未运行或失败项保留在 verify 中，不预填通过。

## 4. 紧凑日期时间选择与周视图复核

- [x] 4.1 先补有意义的失败测试：同一弹窗的日历与双列纵向轮、50px 时间轮、取消原子性、提交禁用、六周月份及放大文字；删除独立小时表盘的生产入口和专用测试。
- [x] 4.2 实现组合选择器，保留完整年月日、24 小时时分、默认跨日与 UTC 提交；生成真实浅深色及窄屏截图，父代理检视。
- [x] 4.3 对照原参考图修正周泳道的小时侧栏、有效列宽、无圆角无边框矩形和放大的小时跨度；逐日完整覆盖的片段在固定两行全天区跨列连接，各日期列以 `+N` 表示隐藏数量，部分时段在下方按真实时间纵向呈现；保留日期归属、并排、详情与翻页手势。（历史口径：84dp/两行全天区；当前为 36dp/一行横条加一行 `+N`，重叠为最多三列、4 条起第三列 `+n`。）
- [x] 4.4 完成新规格独立复核、目标测试及前端完整套件，更新真实测试台账与 verify；分支使用 `feat-minutes-count`，不保留旧分支名。
