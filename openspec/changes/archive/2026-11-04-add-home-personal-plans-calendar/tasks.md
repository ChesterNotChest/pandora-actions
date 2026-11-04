# Tasks

## 1. 每日事项领域与控制器

- [x] 1.1 创建私有每日事项领域模型、失败类型、读取/写入端口和业务时间辅助，确保只有 `id/content/start_time`、表单固定业务日零点、拖动保留原时刻；补充领域测试。覆盖 `frontend--field-daily-plans`「私有每日事项与共享任务隔离」「新建、编辑与删除」「长按拖放改期」相关场景。验证：`flutter test test/field/daily_plans/daily_plans_domain_test.dart`。
- [x] 1.2 实现 `DailyPlansController`：完整数组月缓存、完整快照替换、失败保留旧快照、刷新中状态、同账号刷新与在途 PATCH 的 epoch 协调、可见性/会话失效、账号隔离和迟到响应丢弃；补充纯控制器测试。覆盖「首页月历与连续滚动」「加载、失败与刷新」「账号隔离与迟到响应」相关场景。验证：`flutter test test/field/daily_plans/daily_plans_controller_test.dart`。

## 2. 共享连续月视图扩展

- [x] 2.1 为 `CalendarContinuousMonthView`/`CalendarMonthWeekRow` 增加可选 `laneCount`、`weekOverlayBuilder`、`statusOverlayBuilder`、`scrollBy`、`suspendUserScroll`，默认值保持任务/人员月历语义；增加每日事项专用状态文案入口和默认行为回归测试。覆盖「现有月历不受影响」「首次加载不闪整页」「状态文案使用每日事项」相关场景。验证：`flutter test test/field/calendar/calendar_continuous_month_test.dart test/field/person_calendar/person_calendar_continuous_mode_test.dart`。

## 3. 首页与展开层重构

- [x] 3.1 重构首页为顶部公司摘要条约 1/6、下方每日事项区约 5/6：删除首页个人十大任务/今天日志组件与请求，顶部公司标题改为「公司十大重要事项」，通知入口进入独立右侧列；补充首页控制器/布局测试。覆盖「首页公司摘要与每日事项分区」「公司十大目标展示」「公司摘要名称与状态呈现」「顶部摘要密度与每日事项文本」「首页无完整页眉且不提供共享任务新建」「首页固定通知入口与未读徽标」相关场景。验证：`flutter test test/field/home/home_controller_test.dart test/field/home/home_page_test.dart test/field/home/home_layout_smoke_test.dart`。
- [x] 3.2 收窄 `HomeExpandedPage` 为公司目标与公司十大重要事项两类，保留根 Navigator 依赖重放、详情返回列表位置和返回首页比例；补充展开页测试。覆盖 `frontend--field-home-expanded` 全部场景。验证：`flutter test test/field/home/home_expansion_test.dart test/field/home/home_expanded_navigation_test.dart`。
- [x] 3.3 迁移所有受影响旧 home 四格测试为新布局，保留公司摘要、通知、导航、失败和返回核心断言；补浅/深主题滚动后铃铛固定、1/99 徽标、精确既有测试名映射；检查 `api_field`、`field_app`、导航相关首页断言。覆盖 `frontend--field-home` 通知与独立状态场景。验证：`flutter test test/field/home test/field/navigation test/field/notifications test/api_field/home_api_test.dart`。证据：492e 已补完 88/88 旧 home 测试，包含 `+n`、留白和信息几何。

## 4. 每日事项月历 UI

- [x] 4.1 实现每日事项区标题、月份上下文、新建入口、共享周序列月历、两条可见与正确 `+n`、隐藏事项浮窗、每日事项状态层和空/失败/断网态；条目只显示正文，不显示时刻。补充页面/弹窗测试。覆盖「每日前两条与隐藏计数」「隐藏事项浮窗」「首次加载不闪整页」「状态文案使用每日事项」相关场景。验证：`flutter test test/field/daily_plans/daily_plans_calendar_test.dart`。
- [x] 4.2 实现可见条目与浮窗条目的真实长按拖动、浮窗仅视觉隐藏且源 Draggable 保持挂载、跨周跨月、边缘自动滚动、只改年月日并保留原时分秒毫秒、取消/失败恢复、停止 timer；用真实 startGesture/move/up 测试，而非直接调 controller。覆盖「长按拖放改期」「刷新中保留旧快照」「同账号刷新不取消在途PATCH」「离开可见或会话失效」相关场景。验证：`flutter test test/field/daily_plans/daily_plans_drag_test.dart`。
- [x] 4.3 实现表单仅内容+业务日期、固定业务日 `00:00:00.000` 的 POST/PATCH、成功后关闭表单、内容/日期校验、编辑删除与失败保留；补长正文可读和保存关闭测试。覆盖「新建、编辑与删除」全部场景。验证：`flutter test test/field/daily_plans/daily_plans_editor_test.dart`。

## 5. API 适配与装配

- [x] 5.1 在父代理合入后端生成客户端后，实现 `DailyPlansApiRepository`：Bearer、GET 完整数组（无 page/size/owner）、POST/PATCH `DailyItemView`、DELETE `Void`、错误映射和响应仅 id/content/start_time；接入 `FieldDataSources`/`FieldPageDependencies`，补 API 测试与请求断言。覆盖「只显示当前账号的数据」「越权写入不伪装成功」「新建提交业务日零点」「表单编辑提交业务日零点」「仅改内容也提交业务日零点」「可见条目换日」及删除场景。验证：`flutter test test/api_field/daily_plans_api_test.dart`。证据：父侧已完成真实 adapter 接线和 7 项 API 测试。

## 6. 集成验证与截图

- [x] 6.1 运行相关 Flutter 测试与 `flutter analyze`，修复异常/溢出/计时器泄漏；确认旧 home 四格断言已迁移而不是删除。最终执行 `flutter test --no-pub --reporter expanded`，3002 项全部通过；`flutter analyze --no-pub` 无问题；`dart format --output=none --set-exit-if-changed lib test tool` 检查通过。旧首页公司摘要、通知、三级导航、依赖重放、失败隔离和布局断言已迁移保留，独立复核的两项浮窗/业务日缺陷已修复。
- [x] 6.2 用真实 `RepaintBoundary` 渲染 390×844 浅色/深色和窄屏首页，缓存到本地目录、不提交二进制；检查截图无异常、铃铛固定且每日事项状态文案不出现任务。验证：截图文件实际生成并目视核对，测试过程无 Flutter exception。
