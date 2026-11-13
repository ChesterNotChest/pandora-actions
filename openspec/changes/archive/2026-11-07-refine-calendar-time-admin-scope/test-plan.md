> 归档准备复核（2026-11-06）：本表记录 2350 项运行时与 131 行场景映射；周重叠/84dp/一般编辑仅日期等行已被后续 change 改写。勿把本表当作当前测试存在性或当前行为证据；归档使用 `--skip-specs`。当前事实见 [archive-review.md](archive-review.md)。

## Test Plan

| Requirement | Scenario | Test File | Test Name | 历史/当前状态 |
|---|---|---|---|---|
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 员工以有效凭据登录管理端 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | employeeCanLoginToAdminConsole; employeeAdminLoginIsGrantedWithoutPositionGate | 历史后端（当时记录，未重跑） |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 职位变化不使管理端会话失效 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java | positionChangeDoesNotDenyAdminSession | 历史后端（当时记录，未重跑） |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 凭据错误与停用账号仍被拒绝 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | credentialFailuresAreIndistinguishable; loginFailuresLogoutAndDisabledSessions | 历史后端（当时记录，未重跑） |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 资源权限矩阵保持不变 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 无枚举入口 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | credentialFailuresAreIndistinguishable; loginFailuresLogoutAndDisabledSessions | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 凭据失败先于任何登录规则 | pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | loginFailuresLogoutAndDisabledSessions | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 有效凭据不因职位被额外拒绝 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | employeeCanLoginToAdminConsole; employeeAdminLoginIsGrantedWithoutPositionGate | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 防护不改变职位、权限矩阵与登录规则 | 矩阵与职位集合不变 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 防护不改变职位、权限矩阵与登录规则 | 防护不分职位 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java | accountThresholdBlocksCorrectCredentials | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 首次登录与后续登录使用同一权限来源 | 员工首次登录 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship | 历史后端（当时记录，未重跑） |
| specs/backend--user/spec.md → 首次登录与后续登录使用同一权限来源 | 伪造客户端职位 | pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | missingOrForgedCredentialsAreUnauthenticated | 历史后端（当时记录，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 目标管理入口可达 | pandora_actions/test/admin/shell/admin_nav_test.dart | 导航中可进入目标管理页 | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 不保留任务管理导航 | pandora_actions/test/admin/shell/admin_nav_test.dart | adminNav_hasNoTaskManagementEntryOrGroupCopy | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 不扩大操作权限 | pandora_actions/test/admin/shell/admin_nav_test.dart | 外壳不提供任何业务动作 | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 非管理员以有效凭据登录 | pandora_actions/test/admin/shell/admin_admission_test.dart | employeeCanEnterAdminWorkspace | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 职位变更不触发登录资格拒绝 | pandora_actions/test/admin/shell/admin_admission_test.dart | positionChangeDoesNotClearAdminSession | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 凭据错误仍被拒绝 | pandora_actions/test/admin/shell/admin_admission_test.dart | unknownWrongDisabled_showSameAuthFailure | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 未知账号、错误密码与停用账号同一失败 | pandora_actions/test/admin/shell/admin_admission_test.dart | unknownWrongDisabled_showSameAuthFailure | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 登录开放不扩大业务权限 | pandora_actions/test/admin/shell/admin_admission_test.dart | 普通业务权限不足不触发退出管理端 | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 导航与页面不再提供任务管理 | pandora_actions/test/admin/shell/admin_routes_test.dart; pandora_actions/test/admin/shell/admin_page_bindings_test.dart | tasksRouteAndPageBindingsRemoved; tasksRouteAndPageBindingsRemoved | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 直接访问任务管理地址 | pandora_actions/test/admin/shell/admin_routes_test.dart | tasksDeepLinkShowsNotFound | 历史（当时运行，未重跑） |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 手机端任务能力保留 | pandora_actions/test/field/task_detail/task_create_page_test.dart; pandora_actions/test/field/calendar/field_calendar_page_test.dart; pandora_actions/test/api_field/calendar_api_test.dart | 新建任务页提交生成真实领域草稿并回到详情回调; 打开视图页面呈现月视图; 服务端日期交集与按需分页 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 排序拖动与刷新互不触发 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 从把手开始的拖动只重排，不触发刷新 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 普通浏览不刷新 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 主内容未回到起点时下拉只改变滚动位置 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 内层内容滚动不刷新页面 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 顶部/中段/末尾从区内拖动：只滚区内容，不刷新也不拖动页面 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 空白与短内容仍可下拉刷新 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 内容不足一屏时下拉仍可触发刷新 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 日历文字拖动不改变任务 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_dragStaysStatic_andUsesPageThreshold | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 日历时间网格纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 任务名超出格子宽度 | pandora_actions/test/core/ui/overflow_text_test.dart | 宽度超出：保持单行、可滚动、并给出贴边提示 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 日历长名称不自动滚动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 任务条上的名字完整可读 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 拖动后内容完整可读 | pandora_actions/test/core/ui/overflow_text_test.dart | 自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 未超出时不出现拖动提示 | pandora_actions/test/core/ui/overflow_text_test.dart | 宽度未超出：不滚动，也不出现任何「还能拖」的提示 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 按住时暂停并接管 | pandora_actions/test/core/ui/overflow_text_test.dart | 手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 某一周任务纵向排列超出 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_scrollsToAllTasksWithoutStackedOverlap | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 主页板块条目超出 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 超出容器高度时可以上下来回拖动，拖到底能看到全部条目 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 提示按需出现 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 提示按需出现：到一端后该侧提示撤销 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 无溢出时不强制可滑动 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 无溢出时不强制可滑动，也不出现拖动提示 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 月格摘要例外 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 五条任务显示前三条与省略号提示，且不写 +n 计数 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 两种情形同时出现 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 拖动只移动文字自身：容器尺寸与条目宽度位置不变; 超出容器高度时可以上下来回拖动 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 斜向手势只触发一边 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 横向占优的手势不触发刷新 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 轻点仍算点击 | pandora_actions/test/core/ui/overflow_text_test.dart | 轻点仍算点击：位移未超过阈值时不被拖动吞掉 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 日历不争夺横向文字拖动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_doesNotConsumePageHorizontalSwipe | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 两处手势一致 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 拖动只移动文字自身：容器尺寸与条目宽度位置不变; 拖到底能看到全部条目 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 不同情形不强行同款提示 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 宽度未超出：不滚动，也不出现任何「还能拖」的提示; 无溢出时不强制可滑动 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 日历不获得拖动提示 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_noAutoScrollOrDragHint | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 任务条不再整片实心 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_usesLowSaturationTint | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 同一状态各处一致 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart; pandora_actions/test/field/calendar/field_calendar_page_test.dart | taskTint_consistentAcrossCalendarViews; 任务块使用低饱和半透明浅色矩形且无边框圆角 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 叠加处仍可分辨 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekOverlapBlocks_keepVisibleBoundaries | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 日期与星期的显示格式统一 | 日粒度格式 | pandora_actions/test/core/ui/design_language_coverage_test.dart | Scenario 日粒度格式 → YYYY.MM.DD 周X | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 日期与星期的显示格式统一 | 月粒度格式 | pandora_actions/test/core/ui/design_language_coverage_test.dart | Scenario 月粒度格式 → YYYY.MM | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 日期与星期的显示格式统一 | 整合日期时间弹窗顶部摘要的紧凑格式 | pandora_actions/test/core/ui/paper_date_time_field_test.dart | paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 可编辑日期使用只读日期选择器 | 点按日期字段 | pandora_actions/test/core/ui/paper_date_field_test.dart | 点按只读字段打开 Material 日期选择器且不弹文本键盘；取消不改值 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 可编辑日期使用只读日期选择器 | 取消日期选择 | pandora_actions/test/core/ui/paper_date_field_test.dart | 点按只读字段打开 Material 日期选择器且不弹文本键盘；取消不改值 | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 新建任务日期时间入口使用整合只读弹窗 | 点按新建任务日期时间字段 | pandora_actions/test/core/ui/paper_date_time_field_test.dart; pandora_actions/test/field/task_detail/task_create_page_test.dart | paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels; newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 历史（当时运行，未重跑） |
| specs/frontend--design-language/spec.md → 新建任务日期时间入口使用整合只读弹窗 | 取消整合日期时间选择 | pandora_actions/test/core/ui/paper_date_time_field_test.dart; pandora_actions/test/field/task_detail/task_create_page_test.dart | paperDateTimeField_cancelAfterEditing_keepsOriginalValue; newTask_cancelDateOrTime_keepsDraft | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 三种视图按各自粒度翻阅 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 左右滑动翻月、翻周、翻日，保持层级并更新日期查询 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 翻日跨周及快速连续翻阅 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 文字上横拖达到阈值仍翻页 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | periodSwipe_taskTextReachesThreshold_flips | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 短横拖与纵向手势不翻页 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 短横拖和纵向下拉不翻月，纵向刷新仍可用 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 加载或失败状态随页运动 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | 新月份读取中也能看到页面滑入，数据到达后就地更新 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 快速连续与中途离开 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | 快速连续左滑三次仍逐次前进，落位后不残留中间页 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 纵向与标题手势不误翻 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | periodFlip_taskTextShortDrag_andVertical_doNotFlip | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 标题手势达到阈值仍翻页 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | periodSwipe_taskTextReachesThreshold_flips | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 三个任务行以内 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 三条以内显示任务行且没有省略号提示 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 超过三个任务行 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 五条任务显示前三条与省略号提示，且不写 +n 计数 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 省略号进入所在周 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 点击日期格、省略号与任务行都进入同一个周视图，任务行不直接进详情 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 查看未显示任务 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 日视图可看到该日完整任务，包含月格中未显示的任务 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 计数按任务而非文字行 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 计数按任务条目：超长标题仍是一条任务行 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 长标题静态可读路径 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | monthBar_longTitle_staticEllipsis | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月周任务条仅显示任务名称 | 月周名称与日状态 | pandora_actions/test/field/calendar/field_calendar_page_test.dart; pandora_actions/test/field/calendar/calendar_visual_test.dart | 任务块使用低饱和半透明浅色矩形且无边框圆角; 状态、起止与发起/接收层级完整 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 月周任务条仅显示任务名称 | 周时间块不省略状态语义 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_showsNameOnly_statusInSemantics | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 参考图只限定周视图主体结构 | 采用主体结构而不照搬内容 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_referenceStructure_noChrome | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 参考图只限定周视图主体结构 | 全天区按真实整日覆盖派生 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive; weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 周的范围 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_sevenColumns_mondayToSunday_headerRange | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 跨月或跨年 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_crossMonthAndYear_keepsSevenDays | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 窄屏七列日期可读 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_narrowScale_keepsSevenColumnsReadable | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 日期轴与全天区固定而泳道滚动 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_fixedDateAxis_whileTimelineScrolls | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 七列与小时刻度同时成立 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart; pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekGrid_rendersSevenColumnsAndHourRuler; weekReference_compactHourLabels_leaveWidthToDateColumns | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 紧凑小时刻度为日期列让宽 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_compactHourLabels_leaveWidthToDateColumns | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 小时泳道高度按可读性增大 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_hourLaneHeight_matchesReference | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 时间轴不画满横向小时格线 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_noHourGridLines_leaveCleanSwimlanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 空周仍保留泳道与刻度 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_emptyWeek_keepsGrid | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期泳道与二十四小时时间轴 | 纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 首末不足整日与中间整日互斥分区 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive; weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 连续整日跨列连接 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDay_connectsConsecutiveDaysIntoOneBar; weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 两行容量在后续日期恢复 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart; pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekGrid_allDay_capacityRecoversWhenEarlierRunsEnd; weekGrid_allDayBand_fillsVacatedRowsAndKeepsRecoveredBarClickable; weekReference_capture_allDayCapacityRecovery | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 隐藏日期断开横条且恢复后仍可点击 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDay_hiddenCountsRespectTwoRowCapPerDay; weekGrid_allDayBand_hiddenRunAndCountStayFixedOnScroll | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 同日超过两行按日计数 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDayBand_twoRowsShowPerDayHiddenCount | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 全天区与 +N 不随泳道滚动 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDayBand_staysFixedWhileTimelineScrolls | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | 无整日片段不占高 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_withoutFullDay_hasNoAllDayBand | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图以固定全天区承载连续整日片段 | UTC 时刻按业务日判断整日覆盖 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_utcFullDaysUseBusinessDayAllDayPartition | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 默认定位到 07:00 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_defaultsTo0700 | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 更早任务进入初始视口 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_usesVisibleSegment | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 跨周任务按本周裁剪后的片段定位 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_clipsCrossWeekTask | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 只有全天片段时不改变初始位置 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_allDay_ignoredByInitialScroll | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 按分钟定位任务 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_positionsByBusinessMinute | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 周任务块为无边框浅色矩形 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekReference_weekBlockIsPlainRectangularFill; weekBlock_usesLowSaturationTint | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_keepsBusinessWallClockMinutes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 深夜任务仍可定位 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsLateNightSegment | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 缺失时刻如实失败 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_missingTimeFailsWithoutPlaceholder | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapsNameWithinBlockBounds | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapDoesNotMoveTimeGeometry | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 续接提示不占名称列 | pandora_actions/test/field/calendar/calendar_week_reference_visual_test.dart | weekReference_continuationMarkDoesNotConsumeNameWidth | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 两日任务分段 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsCrossDayAtBusinessMidnight | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 跨多日的首末边界留泳道、中间整日到顶部 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart; pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_allDay_partialAndFullDaysAreMutuallyExclusive; weekGrid_allDayBand_connectsFullDays_andKeepsBoundaryDaysInLanes | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 周边界续接 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_clipsToWeekAndMarksContinuation | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 结束于午夜不进入次日 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endAtMidnight_hasNoNextDaySegment | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 零时长任务可见 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_zeroDurationMarkerStaysAtStart | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 两个重叠任务并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_overlapsSideBySide | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 端点相接不并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 三个重叠任务等分宽度 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_threeOverlapsEqualWidth | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 短任务提升高度仍不覆盖 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_minimumHitRect_staysSideBySide | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 一分钟端点相接仍按最终矩形并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_oneMinuteEndpoints_collideSideBySide | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 日终短任务留在画布内 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_dayEndMinimumRect_clipsToCanvas | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 月条长名称保持不动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_monthBarStaysStatic | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 周时间块长名称保持不动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 日卡名称最多两行 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_dayCardMaxTwoLines | 历史（当时运行，未重跑） |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 完整名称可由语义与详情取得 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_fullTitleInSemanticsAndDetail | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以整合日期时间弹窗选择起止 | 新建任务在同一弹窗选择日期与时分 | pandora_actions/test/core/ui/paper_date_time_field_test.dart; pandora_actions/test/field/task_detail/task_create_page_test.dart | paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels; paperDateTimeField_confirmCommitsDateAndMinuteTogether_andPreservesUtc; newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以整合日期时间弹窗选择起止 | 取消整次日期时间选择 | pandora_actions/test/field/task_detail/task_create_page_test.dart; pandora_actions/test/core/ui/paper_date_time_field_test.dart | newTask_cancelDateOrTime_keepsDraft; paperDateTimeField_cancelAfterEditing_keepsOriginalValue | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以整合日期时间弹窗选择起止 | 开始与截止分别使用同一个整合弹窗 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_integratedDialog_selectionIsScopedPerField | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以整合日期时间弹窗选择起止 | 无自由文本且提交中不可改 | pandora_actions/test/field/task_detail/task_create_page_test.dart; pandora_actions/test/core/ui/paper_date_time_field_test.dart | newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting; paperDateTimeField_disabledDoesNotOpenDialogOrWriteBack; paperDateTimeField_disabledWhileDialogOpen_doesNotWriteBack | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 整合日期时间弹窗的紧凑布局 | 紧凑双轮保留当前行与邻项 | pandora_actions/test/core/ui/paper_date_time_field_test.dart | paperDateTimeField_opensOneDialogWithSummaryCalendarAndTwoCompactWheels; paperDateTimeField_wheelDragsVertically_withOneMinuteGranularity; paperDateTimeField_hourAndMinuteEndpoints_stayIn24HourRange | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 整合日期时间弹窗的紧凑布局 | 六周月份与大字号不遮挡确定按钮 | pandora_actions/test/core/ui/paper_date_time_field_test.dart; pandora_actions/test/field/task_detail/date_editor_visual_test.dart | paperDateTimeField_sixWeekMonthAtTextScale13_keepsConfirmVisibleAndWheels50; APP 六周月份 1.3 倍字号仍保留确定按钮与 50px 双轮截图 | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 整合日期时间弹窗的年份浏览 | 远年跳转与取消不提交 | pandora_actions/test/core/ui/paper_date_time_field_test.dart | paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 整合日期时间弹窗的年份浏览 | 年份浏览受首末日期约束 | pandora_actions/test/core/ui/paper_date_time_field_test.dart | paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 整合日期时间弹窗的年份浏览 | 年份浏览后的日期与时分一次提交 | pandora_actions/test/core/ui/paper_date_time_field_test.dart | paperDateTimeField_yearJump2026To2036_respectsBounds_andCancelKeepsValue | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 默认时刻跨业务日界 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 分钟级逆序被拦下 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_rejectsReversedMinuteDeadline | 历史（当时运行，未重跑） |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 一般编辑与重提仍保留原时刻 | pandora_actions/test/field/task_detail/task_detail_page_test.dart | editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges | 历史（当时运行，未重跑） |

## Coverage Notes

- 本表是 **2026-10-22 的历史映射**，不是当前 133 个 Scenario 的全覆盖：表内 131 行对应当时 delta；当前 delta 还缺「重叠任务并排且仍可分辨」「优先显示跨天较长任务」「`+n` 进入所在周」「跨天条不重复计数」四个 Scenario，已在下方补当前定位（未执行）。历史表中部分行对应已改名/替换场景，不能把 131+4 当作当前 133 的完整覆盖证明。
- 按精确字符串核对，表内约 20 个具名定位在当前测试树中已不存在（如 `weekGrid_overlapsSideBySide`、`weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate`、`periodSwipe_taskTextReachesThreshold_flips`）。代表性旧名可在历史提交中找到，说明是历史测试而非凭空编造；但不得当作当前存在性或通过证明。
- 历史验收（仅适用于当时源版本）：Flutter 全套 2350 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题。后端 777 通过 + 1 个外部真实模型测试跳过。`verify.md` 仍为 `DECISION: FAIL`，本表不把 2350 或 131/131 写成当前通过。
- 当前 delta 的 84dp/两行全天区/一般编辑仅日期行已被后续 change 改写为 36dp、单行横条加计数、完整时分与全天任务；这些历史行只作过程记录。

## 当前补充映射（未执行）

下表只补历史表缺失的四个当前 Scenario；`当前定位存在（未执行）` 表示已在当前测试代码中找到对应具名断言，不代表运行通过。`优先显示跨天较长任务` 与 `跨天条不重复计数` 仍属当前主规格有效行为。

| Requirement | Scenario | Test File | Test Name | Status |
|---|---|---|---|---|
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 重叠任务并排且仍可分辨 | pandora_actions/test/field/calendar/calendar_week_overlap_markers_test.dart | weekThreeLane_twoTasks_renderTwoHalfColumns_withoutPlusN; weekThreeLane_blockFillUsesTagTint_notOnlyAccent; overlapPopover_eachTaskRowUsesFullTagTint | 当前定位存在（未执行） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 优先显示跨天较长任务 | pandora_actions/test/field/calendar/calendar_layout_test.dart | 长跨度任务优先展示，短任务隐藏数准确 | 当前定位存在（未执行） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | `+n` 进入所在周 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 点击日期格、`+n` 提示与任务行都进入同一个周视图，任务行不直接进详情 | 当前定位存在（未执行） |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 跨天条不重复计数 | pandora_actions/test/field/calendar/calendar_layout_test.dart | 跨天条与当天任务共同占用覆盖数，隐藏计数不重复 | 当前定位存在（未执行） |
