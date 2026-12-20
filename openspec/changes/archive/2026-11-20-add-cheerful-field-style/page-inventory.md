# 员工端风格验收清单

此文件区分可达入口、基础渲染与完整业务状态验收；列出文件不代表全部状态已验证。所有截图为真实 Flutter Widget 加显式测试数据。

## 路由入口

- `login`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `home`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `notifications`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `notificationDetail`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `calendar`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `taskOverview`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `calendarPersonalTopTasks`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `legacyJournalPersonalTopTasks`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `taskOverviewPendingReview`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `journal`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `journalHistory`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `journalSubordinates`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `journalHistoryDetail`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `ai`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `profile`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `profileEdit`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `profilePassword`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `personCalendar`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `taskDetail`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `taskCreate`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `customers`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。
- `customerDetail`：生产路由，浅/深/320宽1.5倍字号渲染入口在 `cheerful_style_render_test.dart`。

## 页面与临时界面源码

- `lib/field/features/annotations/tag_management_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/home/home_expanded_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/domain/journal_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/ui/journal_calendar_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/ui/journal_history_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/ui/journal_read_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/ui/journal_subordinate_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/journal/ui/journal_task_picker_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/notifications/notification_journal_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/notifications/notification_task_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/person_calendar/field_person_calendar_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/task_overview/task_overview_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_ai_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_calendar_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_customer_list_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_customer_detail_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/features/customer/customer_import_page.dart`：导入草稿使用共享表单与动作组件；单元格编辑、匹配行色和 X 排除由 `customer_import_test.dart` 覆盖。
- `lib/field/pages/field_home_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_journal_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_personal_top_tasks_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_profile_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_task_create_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/field/pages/field_task_detail_page.dart`：通过统一主题取色，具体正常/加载/空/失败/禁用/焦点/长文本覆盖以测试和截图记录为准。
- `lib/core/people_lookup/people_lookup_page.dart`：共享界面继承所在端的主题，日期轮、表单和人员选择不改变业务逻辑。
- `lib/core/auth/login/shared_login_page.dart`：共享界面继承所在端的主题，日期轮、表单和人员选择不改变业务逻辑。
- `lib/core/ui/paper_fields.dart`：共享界面继承所在端的主题，日期轮、表单和人员选择不改变业务逻辑。
- `lib/core/ui/paper_date_field.dart`：共享界面继承所在端的主题，日期轮、表单和人员选择不改变业务逻辑。
- `lib/core/ui/paper_date_time_field.dart`：共享界面继承所在端的主题，日期轮、表单和人员选择不改变业务逻辑。

## 非路由弹窗与面板入口

- `lib/field/features/annotations/initial_tag_selector.dart:116`：`final List<TagLabel>? selected = await showDialog<List<TagLabel>>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/annotations/tag_management_page.dart:164`：`final saved = await showDialog<TagLabel>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/annotations/tag_management_page.dart:180`：`final confirmed = await showDialog<bool>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/calendar/calendar_month_picker.dart:33`：`return showDialog<DateTime>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/daily_plans/daily_plan_editor_sheet.dart:17`：`return showModalBottomSheet<bool>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/daily_plans/daily_plan_editor_sheet.dart:129`：`final bool? confirmed = await showDialog<bool>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/journal/ui/journal_calendar_page.dart:285`：`await showDialog<void>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/journal/ui/journal_history_page.dart:86`：`final DateTime? date = await showPaperDatePicker(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/journal/ui/journal_subordinate_page.dart:123`：`final selected = await showPaperDatePicker(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/person_calendar/field_person_calendar_page.dart:1003`：`await showModalBottomSheet<void>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/task_detail/task_detail_body.dart:173`：`final bool leave = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/task_detail/task_detail_body.dart:216`：`final bool confirmed = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/features/task_detail/task_detail_body.dart:241`：`final bool confirmed = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/pages/field_journal_page.dart:453`：`final bool confirmed = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/pages/field_journal_page.dart:471`：`final bool confirmed = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/field/pages/field_profile_page.dart:269`：`final bool confirmed = await showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_field.dart:18`：`Future<DateTime?> showPaperDatePicker({`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_field.dart:161`：`final DateTime? picked = await showPaperDatePicker(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_field.dart:324`：`final DateTime? picked = await showPaperDatePicker(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_time_field.dart:69`：`Future<DateTime?> showPaperDateTimePicker({`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_time_field.dart:83`：`return showDialog<DateTime>(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_date_time_field.dart:151`：`final DateTime? picked = await showPaperDateTimePicker(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_layout.dart:105`：`Future<bool> showPaperConfirmDialog(`；使用当前主题，交互状态不因主题变化而更改。
- `lib/core/ui/paper_layout.dart:114`：`final bool? result = await showDialog<bool>(`；使用当前主题，交互状态不因主题变化而更改。

## 尚待逐项验收的范围

各页业务状态与弹窗组合尚需随定向测试核对；截图审阅完成前不将文件清单视作全站验收通过。完整的真实身份/数据库/真机及全量测试不属于首版截图检查。

## 我的页原地主题开关补充

`lib/field/features/profile/profile_theme_switch.dart` 复用 ProfileActionRow，位于修改密码下方；`lib/main_field.dart` 生产根恢复独立本机偏好。未新增路由。实际截图 `outputs/style-review/theme-switch/` 覆盖两主题浅深和320宽大字，已查看；真机持久化与用户审阅待完成。

- `lib/field/pages/field_customer_directory_page.dart`：新增生产页面入口，具体风格与状态覆盖沿用对应页面渲染记录核对。
