## Test Plan

| Requirement | Scenario | Test File | Test Name | 最终验证 |
|---|---|---|---|---|
| specs/frontend--field-task-detail/spec.md → 新建任务表单以日期与时刻选择起止时间 | 新建任务选择日期与时分 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_usesDateAndTimePickers_andSubmitsSelectedMinutes | 🟢 green |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以日期与时刻选择起止时间 | 取消日期或时刻选择 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_cancelDateOrTime_keepsDraft | 🟢 green |
| specs/frontend--field-task-detail/spec.md → 新建任务表单以日期与时刻选择起止时间 | 无自由文本且提交中不可改 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_timeEntryIsReadOnly_andDisabledWhileSubmitting | 🟢 green |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 默认时刻跨业务日界 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_defaultStartRoundsUp_toNextHalfHourAcrossDay | 🟢 green |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 分钟级逆序被拦下 | pandora_actions/test/field/task_detail/task_create_page_test.dart | newTask_rejectsReversedMinuteDeadline | 🟢 green |
| specs/frontend--field-task-detail/spec.md → 新建任务按业务时区提交完整时分 | 一般编辑与重提仍保留原时刻 | pandora_actions/test/field/task_detail/task_detail_page_test.dart | editAndResubmit_preserveStoredMinutes_whenOnlyDateChanges | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 目标管理入口可达 | pandora_actions/test/admin/shell/admin_nav_test.dart | 导航中可进入目标管理页 | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 不保留任务管理导航 | pandora_actions/test/admin/shell/admin_nav_test.dart | adminNav_hasNoTaskManagementEntryOrGroupCopy | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端导航提供目标管理入口 | 不扩大操作权限 | pandora_actions/test/admin/shell/admin_nav_test.dart | 外壳不提供任何业务动作 | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 非管理员以有效凭据登录 | pandora_actions/test/admin/shell/admin_admission_test.dart | employeeCanEnterAdminWorkspace | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 职位变更不触发登录资格拒绝 | pandora_actions/test/admin/shell/admin_admission_test.dart | positionChangeDoesNotClearAdminSession | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 凭据错误仍被拒绝 | pandora_actions/test/admin/shell/admin_admission_test.dart | unknownWrongDisabled_showSameAuthFailure | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 未知账号、错误密码与停用账号同一失败 | pandora_actions/test/admin/shell/admin_admission_test.dart | unknownWrongDisabled_showSameAuthFailure | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端登录不按职位拦截 | 登录开放不扩大业务权限 | pandora_actions/test/admin/shell/admin_admission_test.dart | 普通业务权限不足不触发退出管理端 | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 导航与页面不再提供任务管理 | pandora_actions/test/admin/shell/admin_routes_test.dart; pandora_actions/test/admin/shell/admin_page_bindings_test.dart | tasksRouteAndPageBindingsRemoved | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 直接访问任务管理地址 | pandora_actions/test/admin/shell/admin_routes_test.dart | tasksDeepLinkShowsNotFound | 🟢 green |
| specs/frontend--admin-shell/spec.md → 管理端不提供任务管理入口、路由或页面 | 手机端任务能力保留 | pandora_actions/test/field/task_detail/task_create_page_test.dart; pandora_actions/test/field/calendar/field_calendar_page_test.dart; pandora_actions/test/api_field/calendar_api_test.dart | 新建任务页提交生成真实领域草稿并回到详情回调; 打开视图页面呈现月视图; 服务端日期交集与按需分页 | 🟢 green |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 员工以有效凭据登录管理端 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | employeeCanLoginToAdminConsole; employeeAdminLoginIsGrantedWithoutPositionGate | 🟢 green |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 职位变化不使管理端会话失效 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java | positionChangeDoesNotDenyAdminSession | 🟢 green |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 凭据错误与停用账号仍被拒绝 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | credentialFailuresAreIndistinguishable; loginFailuresLogoutAndDisabledSessions | 🟢 green |
| specs/backend--role-permission/spec.md → 管理端登录不按职位拦截 | 资源权限矩阵保持不变 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship; adminAdmissionAndCompanyConfigurationAreDistinct | 🟢 green |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 无枚举入口 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | credentialFailuresAreIndistinguishable; loginFailuresLogoutAndDisabledSessions | 🟢 green |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 凭据失败先于任何登录规则 | pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | loginFailuresLogoutAndDisabledSessions | 🟢 green |
| specs/backend--user/spec.md → 不泄露账号存在性且凭据失败先于准入 | 有效凭据不因职位被额外拒绝 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java; pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | employeeCanLoginToAdminConsole; employeeAdminLoginIsGrantedWithoutPositionGate | 🟢 green |
| specs/backend--user/spec.md → 防护不改变职位、权限矩阵与登录规则 | 矩阵与职位集合不变 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship; adminAdmissionAndCompanyConfigurationAreDistinct | 🟢 green |
| specs/backend--user/spec.md → 防护不改变职位、权限矩阵与登录规则 | 防护不分职位 | pandora_server/src/com/pandora/server/tests/AuthServiceTest.java | accountThresholdBlocksCorrectCredentials; sourceThresholdBlocksAcrossAccounts | 🟢 green |
| specs/backend--user/spec.md → 首次登录与后续登录使用同一权限来源 | 员工首次登录 | pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java | employeeHierarchyDegeneratesToSelfForEveryRelationship | 🟢 green |
| specs/backend--user/spec.md → 首次登录与后续登录使用同一权限来源 | 伪造客户端职位 | pandora_server/src/com/pandora/server/tests/AuthControllerTest.java | missingOrForgedCredentialsAreUnauthenticated | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 排序拖动与刷新互不触发 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 从把手开始的拖动只重排，不触发刷新 | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 普通浏览不刷新 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 主内容未回到起点时下拉只改变滚动位置 | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 内层内容滚动不刷新页面 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 顶部/中段/末尾从区内拖动：只滚区内容，不刷新也不拖动页面 | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 空白与短内容仍可下拉刷新 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 内容不足一屏时下拉仍可触发刷新; 空结果状态同样可触发 | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 日历文字拖动不改变任务 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_dragStaysStatic_andUsesPageThreshold | 🟢 green |
| specs/frontend--design-language/spec.md → 下拉刷新与内容拖动具有明确边界 | 日历时间网格纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 任务名超出格子宽度 | pandora_actions/test/core/ui/overflow_text_test.dart | 宽度超出：保持单行、可滚动、并给出贴边提示 | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 日历长名称不自动滚动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 任务条上的名字完整可读 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 拖动后内容完整可读 | pandora_actions/test/core/ui/overflow_text_test.dart | 自动滚动到末尾后停顿并回卷，末尾没有任何字符被永久遮住 | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 未超出时不出现拖动提示 | pandora_actions/test/core/ui/overflow_text_test.dart | 宽度未超出：不滚动，也不出现任何「还能拖」的提示 | 🟢 green |
| specs/frontend--design-language/spec.md → 放不下的单行文本自动滚动并可手动拖动查看 | 按住时暂停并接管 | pandora_actions/test/core/ui/overflow_text_test.dart | 手指按住：自动滚动暂停并由该次拖动接管，抬手后恢复 | 🟢 green |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 某一周任务纵向排列超出 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_scrollsToAllTasksWithoutStackedOverlap | 🟢 green |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 主页板块条目超出 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 超出容器高度时可以上下来回拖动，拖到底能看到全部条目 | 🟢 green |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 提示按需出现 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 提示按需出现：到一端后该侧提示撤销 | 🟢 green |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 无溢出时不强制可滑动 | pandora_actions/test/core/ui/overflow_blocks_test.dart | 无溢出时不强制可滑动，也不出现拖动提示 | 🟢 green |
| specs/frontend--design-language/spec.md → 堆叠超出的内容可纵向拖动查看 | 月格摘要例外 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 五条任务显示前三条与省略号提示，且不写 +n 计数 | 🟢 green |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 两种情形同时出现 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 拖动只移动文字自身：容器尺寸与条目宽度位置不变; 超出容器高度时可以上下来回拖动 | 🟢 green |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 斜向手势只触发一边 | pandora_actions/test/core/ui/pull_to_refresh_test.dart | 横向占优的手势不触发刷新 | 🟢 green |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 轻点仍算点击 | pandora_actions/test/core/ui/overflow_text_test.dart | 轻点仍算点击：位移未超过阈值时不被拖动吞掉 | 🟢 green |
| specs/frontend--design-language/spec.md → 两个拖动方向各有所指 | 日历不争夺横向文字拖动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_doesNotConsumePageHorizontalSwipe | 🟢 green |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 两处手势一致 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 拖动只移动文字自身：容器尺寸与条目宽度位置不变; 拖到底能看到全部条目 | 🟢 green |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 不同情形不强行同款提示 | pandora_actions/test/core/ui/overflow_text_test.dart; pandora_actions/test/core/ui/overflow_blocks_test.dart | 宽度未超出：不滚动，也不出现任何「还能拖」的提示; 无溢出时不强制可滑动 | 🟢 green |
| specs/frontend--design-language/spec.md → 拖动手势在各处一致 | 日历不获得拖动提示 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_noAutoScrollOrDragHint | 🟢 green |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 任务条不再整片实心 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_usesLowSaturationTint | 🟢 green |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 同一状态各处一致 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart; pandora_actions/test/field/calendar/field_calendar_page_test.dart | taskTint_consistentAcrossCalendarViews; 任务块使用低饱和半透明底色与细边界，不是高饱和实心块 | 🟢 green |
| specs/frontend--design-language/spec.md → 任务的着色统一为低饱和半透明 | 叠加处仍可分辨 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekOverlapBlocks_keepVisibleBoundaries | 🟢 green |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 三种视图按各自粒度翻阅 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 左右滑动翻月、翻周、翻日，保持层级并更新日期查询 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 翻日跨周及快速连续翻阅 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 快速翻日清除旧日任务与分页，迟到响应不能覆盖当前日期 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 文字上横拖达到阈值仍翻页 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | periodSwipe_taskTextReachesThreshold_flips | 🟢 green |
| specs/frontend--field-calendar/spec.md → 横向滑动翻阅相邻日期范围 | 短横拖与纵向手势不翻页 | pandora_actions/test/field/calendar/calendar_period_swipe_test.dart | 短横拖和纵向下拉不翻月，纵向刷新仍可用 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 加载或失败状态随页运动 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | 新月份读取中也能看到页面滑入，数据到达后就地更新; 新月份读取失败时错误态随页面滑入，并保留重试入口 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 快速连续与中途离开 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | 快速连续左滑三次仍逐次前进，落位后不残留中间页; 翻页中途返回上一层级，不残留半程日/周页 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 纵向与标题手势不误翻 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | periodFlip_taskTextShortDrag_andVertical_doNotFlip | 🟢 green |
| specs/frontend--field-calendar/spec.md → 翻页状态、快速连续与中断收束 | 标题手势达到阈值仍翻页 | pandora_actions/test/field/calendar/calendar_period_animation_test.dart | periodSwipe_taskTextReachesThreshold_flips | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 三个任务行以内 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 三条以内显示任务行且没有省略号提示 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 超过三个任务行 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 五条任务显示前三条与省略号提示，且不写 +n 计数 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 省略号进入所在周 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 点击日期格、省略号与任务行都进入同一个周视图，任务行不直接进详情 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 查看未显示任务 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 日视图可看到该日完整任务，包含月格中未显示的任务 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 计数按任务而非文字行 | pandora_actions/test/field/calendar/field_calendar_page_test.dart | 计数按任务条目：超长标题仍是一条任务行 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月格最多三个任务行并可进入所在周 | 长标题静态可读路径 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | monthBar_longTitle_staticEllipsis | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月周任务条仅显示任务名称 | 月周名称与日状态 | pandora_actions/test/field/calendar/field_calendar_page_test.dart; pandora_actions/test/field/calendar/calendar_visual_test.dart | 任务块使用低饱和半透明底色与细边界，不是高饱和实心块; 状态、起止与发起/接收层级完整 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 月周任务条仅显示任务名称 | 周时间块不省略状态语义 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekBlock_showsNameOnly_statusInSemantics | 🟢 green |
| specs/frontend--field-calendar/spec.md → 参考图只限定周视图主体结构 | 采用主体结构而不照搬内容 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_referenceStructure_noChrome | 🟢 green |
| specs/frontend--field-calendar/spec.md → 参考图只限定周视图主体结构 | 参考图中的全天区不成为要求 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_hasNoAllDayStrip | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 周的范围 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_sevenColumns_mondayToSunday_headerRange | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 跨月或跨年 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_crossMonthAndYear_keepsSevenDays | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 窄屏七列日期可读 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_narrowScale_keepsSevenColumnsReadable | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图按周一开始并采用固定日期轴 | 日期轴固定而网格滚动 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_fixedDateAxis_whileTimelineScrolls | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期轴与二十四小时时间网格 | 七列与小时刻度同时成立 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_rendersSevenColumnsAndHourRuler | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期轴与二十四小时时间网格 | 空周仍保留网格 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_emptyWeek_keepsGrid | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图使用七列日期轴与二十四小时时间网格 | 纵向滚动不翻周 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_verticalScrollDoesNotChangeWeek | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 默认定位到 07:00 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_defaultsTo0700 | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 更早任务进入初始视口 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_usesVisibleSegment | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图初始滚动取本周可见片段 | 跨周任务按本周裁剪后的片段定位 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_initialScroll_clipsCrossWeekTask | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 按分钟定位任务 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_positionsByBusinessMinute | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | UTC 时刻按业务时区定位 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_keepsBusinessWallClockMinutes | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 深夜任务仍可定位 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsLateNightSegment | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务按业务时刻定位 | 缺失时刻如实失败 | pandora_actions/test/api_field/calendar_api_test.dart | calendarApi_missingTimeFailsWithoutPlaceholder | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 周块名称按可用高度自然换行 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapsNameWithinBlockBounds | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图任务名称按块内高度换行 | 块高不足不改时间坐标 | pandora_actions/test/field/calendar/calendar_week_grid_test.dart | weekGrid_wrapDoesNotMoveTimeGeometry | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 两日任务分段 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_splitsCrossDayAtBusinessMidnight | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 周边界续接 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_clipsToWeekAndMarksContinuation | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 结束于午夜不进入次日 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endAtMidnight_hasNoNextDaySegment | 🟢 green |
| specs/frontend--field-calendar/spec.md → 周视图跨天任务按日切分 | 零时长任务可见 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_zeroDurationMarkerStaysAtStart | 🟢 green |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 两个重叠任务并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_overlapsSideBySide | 🟢 green |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 端点相接不并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_endpointTouchReusesLaneOnlyWhenRectsSeparate | 🟢 green |
| specs/frontend--field-calendar/spec.md → 同日重叠任务并排显示 | 三个重叠任务等分宽度 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_threeOverlapsEqualWidth | 🟢 green |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 短任务提升高度仍不覆盖 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_minimumHitRect_staysSideBySide | 🟢 green |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 一分钟端点相接仍按最终矩形并排 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_oneMinuteEndpoints_collideSideBySide | 🟢 green |
| specs/frontend--field-calendar/spec.md → 短任务与零时长最小可操作矩形 | 日终短任务留在画布内 | pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart | weekGrid_dayEndMinimumRect_clipsToCanvas | 🟢 green |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 月条长名称保持不动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_monthBarStaysStatic | 🟢 green |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 周时间块长名称保持不动 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_weekBlockWrapsWithoutAutoScroll | 🟢 green |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 日卡名称最多两行 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_dayCardMaxTwoLines | 🟢 green |
| specs/frontend--field-calendar/spec.md → 日历视图文本不自动滚动 | 完整名称可由语义与详情取得 | pandora_actions/test/field/calendar/calendar_text_gesture_test.dart | calendarText_fullTitleInSemanticsAndDetail | 🟢 green |

## Coverage Notes

- 当前 delta 共 103 个 Scenario；逐行核对文件、具名测试及断言，103 行均有真实测试，机械检查无缺失定位。
- 前端完整套件 `flutter test --no-pub --reporter expanded`：2316 通过、0 失败、0 跳过。后端对应认证与权限目标套件：23 通过、0 失败、0 跳过。完整后端运行情况单独记入 `verify.md`，不由本表推导通过。
- 红灯证据：创建时分行为 10 失败；详情 API 回读分钟 2 失败；旧周布局/API 行为 6 失败；新纯布局接口 18 失败；旧刻度/内边距各 2 失败；Web 导航与路由 12 失败；服务端职位准入 2 失败、2 错误。已正确的现有安全校验不人为制造红灯。
- 额外边界：详情 API→draft→只改日期→edit/resubmit 保留 09:15/10:29；窄屏真实字体宽度与重叠小标记、查询顺序 lane、非顶部滚动/顶部刷新均有回归。
- 场景可共享具名测试中的多个断言；修改名称/路径只为对齐实际测试，未删除场景。Web 任务专用代码/测试随 REMOVED capability 退役，保留手机端功能回归。
- 运行环境：Flutter 3.47.5 / Dart 3.13.4，使用 `--no-pub`，进程内清空代理并设置 `NO_PROXY=localhost,127.0.0.1,::1`。详细命令、限制和交付版本见 `verify.md`。
