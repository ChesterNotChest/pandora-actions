## 1. 实现与验证

- [x] 1.1 将现有通知铃铛移入问候页眉并保留原有状态和交互。
  - 场景：`frontend--field-home / 首页固定通知入口与未读徽标 / 右上固定并打开通知列表`
  - 场景：`frontend--field-home / 首页固定通知入口与未读徽标 / 未读数量边界`
  - 场景：`frontend--field-home / 首页固定通知入口与未读徽标 / 全部已读仍可查看历史`
  - 场景：`frontend--field-home / 顶部摘要密度与每日事项文本 / 参考摘要内几何与单行标题`
  - 已执行：`flutter test --no-pub test/core/ui/header_visual_audit_test.dart`（e109 原始）→ **8 passed / 8 failed**；8 个首页用例均在原第 263 行 `topRect.contains(bellRect.topLeft)` 失败，说明它们仍断言铃铛在旧 `HomeSummaryStrip` 内。修复后的测试未入库，不能计入覆盖。
  - 已执行：`home_layout_smoke_test.dart`、`home_reference_geometry_test.dart`、`home_reference_render_test.dart`、`home_notification_badge_test.dart`、`home_review_entry_test.dart`、`home_page_test.dart`、`home_narrow_layout_test.dart`（e109 原始）定向回归 → 71/71 通过；含通知未读数读取、通知列表导航和 0/1/99/100/128 徽标用例。e109 geometry 12/12 通过，但不验证单行标题（见 1.2）。

- [x] 1.2 核验浅色、深色、窄屏和大字号布局及未读数与导航。
  - 场景：`frontend--field-home / 首页固定通知入口与未读徽标 / 右上固定并打开通知列表`
  - 场景：`frontend--field-home / 首页固定通知入口与未读徽标 / 未读数量边界`
  - 场景：`frontend--field-home / 顶部摘要密度与每日事项文本 / 参考摘要内几何与单行标题`
  - 已执行：e109 `header_visual_audit_test.dart` → **8 passed / 8 failed**；8 个首页用例在旧第 263 行 `topRect.contains(bellRect.topLeft)` 失败，未验证问候页眉右侧、命中区右侧边界或与日期内容不重叠。修复后的测试未入库，不能声称已通过。
  - 已执行：e109 其余首页定向回归 71/71 通过；`home_reference_render_test.dart::320x640 1.3 标题与铃铛不重叠且无溢出` 与 `home_reference_geometry_test.dart::360x800 与 320x640 大字三段顺序和剩余高度` 通过；10 个 0/1/99/100/128 × light/dark 徽标用例与铃铛导航用例通过。
  - 覆盖缺口：e109 `home_reference_geometry_test.dart::390x844 摘要卡内部几何与右标题双行` 12/12 通过，但只断言 `maxLines=2`，不验证规格要求的单行标题、高度 17/24、右标题 17/600 或标题/预览不重叠；修复后的断言测试未入库。任务 `[x]` 只表示归档实现任务完成，不表示 header/单行测试覆盖通过；对应 test-plan 行保持 `[ ]`。

- [x] 1.3 删除空月提示，并验证空日历和新建入口保留、失败状态仍可重试。
  - 场景：`frontend--field-daily-plans / 加载、失败与刷新 / 空态、断网与无权限可区分`
  - 场景：`frontend--field-daily-plans / 加载、失败与刷新 / 状态文案使用每日事项`
  - 已执行：`flutter test --no-pub test/field/daily_plans/daily_plans_calendar_test.dart` → 18/18 通过。
  - 实际断言：`空结果是真实空态且不显示重试` 断言旧「本月还没有每日事项」不存在，`DailyPlansKeys.calendar` 空月历和 `DailyPlansKeys.addButton` 新建入口保留，且没有「重新读取」；`失败态显示每日事项文案和重试且不出现任务` 实际断言通用网络文案「网络不可用，请检查连接后重试。」、`重新读取` 和无「任务」；`无权限状态文案使用每日事项且不出现任务` 验证权限说明、重试和无「任务」。
  - 覆盖边界：`失败态显示每日事项文案和重试且不出现任务` 的名称含「每日事项」，但实际未断言「每日事项」文案；test-plan 对应 `[ ]` 仍保留。刷新失败后的重试入口和旧条目可编辑也未由本次执行覆盖（test-plan 两个 `[ ]`）；本任务 `[x]` 仅基于空态/断网/无权限及初始失败重试的已执行证据，不把上述缺口算作通过。
