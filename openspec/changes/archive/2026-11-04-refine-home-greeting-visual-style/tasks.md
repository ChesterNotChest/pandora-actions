# Tasks

## 1. 首页令牌、背景与共享外壳默认

- [x] 1.1 新增仅供首页使用的 `HomePalette`（浅/深语义角色）并在 `AppTheme` 注册，保持 `AppColors`、全局圆角/字级/任务标签不变；用现有主题/色板测试与新增 `非首页不读取HomePalette且全局档位不变` 验证。覆盖 `standard--frontend-visual-style / 首页参考图局部视觉例外 / 首页局部半径字级与渐变` 及 `frontend--field-home / 首页参考图几何、颜色与真实渲染 / 参考颜色与内嵌字体`。
- [x] 1.2 给 `FieldPageFrame` 增加可选 `backgroundGradient`（默认 null，保持 `colors.pageGradient`/`colors.paper`），实现 D2 的 objectBoundingBox 等价向量 `(455.98464, 602.01087)`、stops `[0,.52,1]`；用 `gesture_and_frame_test.dart::未传backgroundGradient保持原pageGradient与paper` 和 frame 自定义渐变断言验证。覆盖 `standard--frontend-visual-style / 首页参考图局部视觉例外 / 首页局部半径字级与渐变`。
- [x] 1.3 在 `home_reference_geometry_test.dart` 断言首页 23/25 圆角、17/22/23/13/12/11.5 字级与背景 8 点来源（着色器方向/物理向量/颜色），并确认页面无整页 SVG/PNG；覆盖 `frontend--field-home / 首页参考图几何、颜色与真实渲染 / 参考颜色与内嵌字体` 与 `实际 Flutter 渲染对照`。

## 2. 真实会话问候、头像隔离与生命周期

- [x] 2.1 新增 `HomeGreetingHeader`：真实 `FieldPageDependencies.user` 姓名/头像、四时段业务墙钟、边界 Timer、前台恢复和会话变化刷新，84 高、头像 `radius:23`、姓名 left77/基线46/23/600；用 `home_greeting_test.dart` 的问候、边界、生命周期、无会话用例验证。覆盖 `frontend--field-home / 首页问候使用真实会话与业务时段` 全部五个 Scenario。
- [x] 2.2 `UserAvatar` 增加可选 `fallbackBackgroundColor`（默认 butter 不变）并让首页传 `HomePalette.accent`；用 `user_avatar_test.dart::fallbackBackgroundColor默认保持butter且首页可覆写` 与其他调用方回归验证。覆盖 `frontend--field-home / 首页问候使用真实会话与业务时段 / 真实姓名与头像或首字降级`。
- [x] 2.3 首页头像按 `user.id` key/重置并显式传 `dependencies.avatarRepository`；新增 A→B pending 中间帧测试，断言不显示 A 的图片/姓名、B 完成后只显示 B；覆盖 `frontend--field-home / 首页问候使用真实会话与业务时段 / 切换用户不显示上一用户头像`。

## 3. 390×844 三段布局与公司摘要卡

- [x] 3.1 将 `FieldHomePage` 改为问候 84 / 摘要 `(16,84,358,126)` r23 / 间距16 / 每日事项 `(16,226,358,602)` r25 / 底部16，并按 `layoutScale` 适配大字；迁移旧 1:6 断言，用 `home_reference_geometry_test.dart::390x844 首页问候-摘要-每日事项三段几何` 与窄屏三段用例验证。覆盖 `frontend--field-home / 首页公司摘要与每日事项分区 / 顶部与下方比例、其他尺寸保持三段结构`。
- [x] 3.2 重构 `HomeSummaryStrip` 为固定 126 高卡片 `Stack`：标题双行、分栏线、目标仅描边框、任务预览（首标签原色优先、无标签首页 #E6EAE6）、准确 `+n`、状态层与既有展开/重试链路；用摘要几何、标签优先、目标仅描边、长内容/状态、展开测试验证。覆盖 `frontend--field-home / 顶部摘要密度与每日事项文本` 及 `首页参考图几何、颜色与真实渲染 / 参考颜色与内嵌字体`。
- [x] 3.3 `NotificationBell` 增加可选 `size`（默认56，首页48）并让 48 盒、徽标 0/1/99/100/128 在浅/深主题不越 card；用 `home 48 size badges 99+/128 light/dark not clipped` 与既有 count 用例验证。覆盖 `frontend--field-home / 顶部摘要密度与每日事项文本 / 参考摘要内几何与双行标题`。
- [x] 3.4 更新 `home_page_test`、`home_top_action_test`、`home_density_test`、`home_layout_smoke_test`、`home_narrow_layout_test` 中旧 1:5/1:6、96 周高、点按坐标等过期断言，保留业务断言；用 focused home 测试验证。覆盖 `frontend--field-home / 视觉改造不改变首页既有业务链路` 与 `真实 API 与独立状态保留`。

## 4. 共享日历可选几何/表头与默认回归

- [x] 4.1 新增 `CalendarWeekGeometry` 与 `weekdayHeader` 可选参数，`CalendarMonthWeekRow` 按覆盖值绘制日期圆/基线/颜色/分隔线，未传时完全沿用 `CalendarMetrics`；用 `daily_plans_visual_geometry_test.dart` 与任务/人员默认回归验证。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 共享日历默认不变`。
- [x] 4.2 新增任务默认 120/日期圆 28、人员紧凑 88/日期圆22、无覆盖无泄漏的精确回归；用 `calendar_continuous_geometry_override_test.dart` 验证，不改变共享默认。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 共享日历默认不变`。

## 5. 每日事项卡头部、周几何与两条 +n

- [x] 5.1 将 `DailyPlansSection` 改为 r25 卡面：112 高头部（标题22/700@264、副文案12/400@288、月份23/600@332、新建中心(346,262)/48）、40 高星期表头（13/600@364）、首周顶线 y378、视口到827；用 `390x844 周高 132 与日期基线 404-536-668-800` 验证。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 参考周几何与日期基线`。
- [x] 5.2 按参考几何绘制每日事项两条（44.57×34、top38/76、r9、11.5 两行）与 `+n`（28.57×18、r9、水平中心 x195、顶边 y620、#F5E7CC），复用 `DailyPlansSection` 覆盖层并保留拖放/点击/浮窗；用五条 `+3` 几何与现有三条 `+1` 用例验证。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 两条事项与 +n 几何`。
- [x] 5.3 浮窗样式改用首页令牌（card/18 圆角/rule/15 字号）但保持只列隐藏项、点击编辑、长按拖出、外部/返回/滚动关闭和位置逻辑；用现有浮窗/拖放测试验证。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 视觉改造后业务交互保留`。
- [x] 5.4 保留每日事项全部业务回归（无限滚动、跨月/跨日、新建/编辑/删除、跨周月拖放与边缘滚动、失败回滚、账号隔离、权限、共享默认）；跑 daily_plans 现有 focused 套件。覆盖 `frontend--field-daily-plans / 每日事项月历视觉几何 / 窄屏大字与深色仍可滚动、视觉改造后业务交互保留`。

## 6. 真实渲染与可用性验收

- [x] 6.1 新增 `home_reference_render_test.dart`：390×844、`MediaQuery` padding 0 真实渲染，采样 8 点（±1）并写出 `.cache/home-style-review/actual-home-greeting-light.png`；覆盖 `frontend--field-home / 首页参考图几何、颜色与真实渲染 / 实际 Flutter 渲染对照`。
- [x] 6.2 生成并人工核对 390×844 light/dense/dark 与 360×800/1.3 实际截图（dense/dark 用于首屏差异与可用性检查），确认无溢出、深色不串浅色卡、窄屏可滚动；覆盖 `frontend--field-home / 首页参考图几何、颜色与真实渲染 / 窄屏大字与深色可用` 与 `frontend--field-daily-plans / 每日事项月历视觉几何 / 窄屏大字与深色仍可滚动`。
- [x] 6.3 运行 focused home/daily/shared/header/avatar/notifications 回归与 `flutter analyze`、`dart format`，记录命令与结果到实际日志，不写报告台账；覆盖 `standard--frontend-visual-style / 员工端页眉与纸面自然衔接并以操作图标为主 / 首页问候头部` 与 `frontend--design-language / 首页紧凑顶部局部例外 / 首页无完整页眉、首页刷新与安全区仍生效`。

## Workflow follow-up

- 父级收尾：公共 spec sync/archive、test-plan sidecar 与最终差异/截图审核。
