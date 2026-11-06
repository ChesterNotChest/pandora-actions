# Tasks

## 1. 变更与规格

- [x] 1.1 创建 `fix-task-tag-surfaces` 规格增量，覆盖日卡、人员详情紧凑日卡、人员详情月 `+n` 行、个人十大候选行的整条标签底色；运行 `openspec validate fix-task-tag-surfaces --strict` 通过。

## 2. 日视图完整与紧凑卡

- [x] 2.1 在 `calendar_day_view.dart` 为完整卡和紧凑卡的 `PaperCard` 设置 `colors.tagTint(task.tagColorHex)`，并核对无标签仍回退 `tagTint(null)`。
- [x] 2.2 在现有日视图测试中直接断言最外层 `PaperCard.color`，覆盖带标签与无标签；运行对应测试通过。
- [x] 2.3 复用 `calendar_visual_test.dart` 现有机制，补带标签日视图截图并核对最外层卡背景。

## 3. 人员详情溢出列表

- [x] 3.1 在 `field_person_calendar_page.dart` 的 `_showDayTasks` 中仅给 `ListTile` 增加 `tileColor: CalendarTaskTint.fill(...)`；先重读该段，避免覆盖 Q4 头像槽改动。
- [x] 3.2 在现有测试中直接断言 `ListTile.tileColor`，覆盖带标签任务；运行对应测试通过。证据：该断言实际位于 `pandora_actions/test/field/task_tags/task_tag_surfaces_test.dart::人员详情月 +n 列表任务行最外层 tileColor 取标签底色`；`person_calendar_navigation_test.dart` 只覆盖 `+n` 导航，不含该断言，原定位已过期。
- [x] 3.3 复用 `big_brother_field_screenshot_test.dart` 现有 `+n` 夹具与截图机制，补溢出列表截图并核对整行底色。

## 4. 个人十大候选行

- [x] 4.1 在 `personal_top_tasks_picker_view.dart` 为候选 `PaperCard` 设置 `AppTheme.colors(context).tagTint(task.tagColorHex)`。
- [x] 4.2 在现有候选列表测试中直接断言最外层 `PaperCard.color`，覆盖带标签与无标签；运行对应测试通过。
- [x] 4.3 复用 `personal_top_tasks_visual_support.dart` 现有截图机制，补候选列表截图并核对整行底色。

## 5. 集中验证与边界核对

- [x] 5.3 纠正日视图及共享月周截图夹具中的待审核、已驳回样例，修正规格示例，补充合法状态断言。
- [x] 5.4 Q3 周布局稳定后已重新运行日视图导航截图测试，替换旧图；追加待关闭后再次渲染并验证状态标签。
- [x] 5.5 本人及人员详情日历请求纳入待关闭，新增 1/7/31 天范围的六项接口用例并通过；保持排除待审核、已驳回。

- [x] 5.1 只集中运行一次定向 Flutter 测试（日卡、人员详情溢出、候选、相关截图），记录命令、退出码与通过数；若共享 lock 竞争则报告，不删除锁。
- [x] 5.2 核对 `git diff --` 只涉及 3 个生产文件、相关测试和本 OpenSpec change；确认未触碰 Q2/Q3/Q4、后端、OpenAPI、日志引用任务；不 commit、不 push。
