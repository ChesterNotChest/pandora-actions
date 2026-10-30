# Design

## Context

三处任务表面已经能拿到 `tagColorHex`：`CalendarTask` 与 `PersonalTopTaskSummary` 都由 API 映射首标签色。缺口在渲染层：

- 日卡只把 `tagTint` 画成 3/4dp 左侧条；
- 人员详情月 `+n` 列表只给 8dp 头像圆点；
- 个人十大候选行完全没有使用 `tagColorHex`。

现有共享规则 `AppColors.tagTint` 已处理首标签低饱和派生和 `null` 中性回退，见 `pandora_actions/lib/core/theme/app_colors.dart:83-97`。本次只让最外层承载已有色值，不新建配色。

## Goals / Non-Goals

**Goals:**

- 日视图完整卡、人员详情紧凑日卡、人员详情月 `+n` 行、个人十大候选行都让“整条/整卡”背景等于共享 `tagTint`。
- 无标签时保持同一中性回退。
- 测试从最外层控件属性断言背景，后代任意 `DecoratedBox` 或 chip 不能使测试假通过。
- 尽量复用现有截图机制，补足可视证据。

**Non-Goals:**

- 不修改周重叠浮窗（Q3 所有）。
- 不修改任务创建标签入口（Q2）、人员详情头像槽（Q4）、周布局。
- 不修改后端、OpenAPI 或标签排序。
- 不修改日志引用任务行；其数据模型没有标签字段，保持原样并单独报告。
- 不提交、不推送、不操作远程。

## Decisions

### 1. 最外层背景属性作为唯一判据

- 日卡：`PaperCard.color = colors.tagTint(task.tagColorHex)`，完整卡与紧凑卡同值规则。
- 溢出列表：`ListTile.tileColor = CalendarTaskTint.fill(sheetContext, task)`。`CalendarTaskTint.fill` 内部就是 `AppColors.tagTint(task.tagColorHex)`，保持共享算法。
- 候选行：`PaperCard.color = AppTheme.colors(context).tagTint(task.tagColorHex)`。

保留现有左侧条/头像圆点作为辅助视觉，不移除也不扩大；它们不再承担“整条背景”职责。这样改动面最小，不会改变卡片高度、间距或点击区。

### 2. 测试直接读取最外层控件

测试断言 `tester.widget<PaperCard>(卡片 Finder).color` 或 `tester.widget<ListTile>(行 Finder).tileColor`。不使用“后代中存在某色块”的 helper，因为该 helper 会被 3/4dp 色条满足。

### 3. 截图复用现有真实页面机制

- 日完整卡：沿用 `calendar_visual_test.dart` 的 `FieldCalendarPage` + `captureCalendarPng` 机制。
- 紧凑日卡与溢出列表：沿用 `big_brother_person_detail_screenshot_test.dart` / `big_brother_field_screenshot_test.dart` 的 `FieldPersonCalendarPage` + `RepaintBoundary`。
- 候选行：沿用 `personal_top_tasks_visual_support.dart` 的真实页面截图机制。
- 若某个机制需要改动共享夹具，只为补 `tagColorHex` 等测试数据，不改变生产行为。

### 4. 并发修改保护

`field_person_calendar_page.dart` 可能被 Q4 修改头像槽。实施时只替换 `_showDayTasks` 中 `ListTile` 的 `tileColor` 一处，先重读该段再编辑；不运行全文件格式化，不覆盖同文件其它位置。最终用 `git diff --` 核对只含预期行。

## Risks / Trade-offs

- [完整卡背景变深后文字对比度] → 使用既有 `tagTint` 的浅色明度与主文字色；现有对比度测试覆盖共享算法。
- [保留左侧条造成重复强调] → 条仅作辅助，不改变整卡背景判据；如截图发现刺眼，再单独评估，不在本次扩大改动。
- [人员详情文件与 Q4 并发] → 最小单点补丁、先读后写、逐段 diff。
- [Flutter 测试锁竞争] → 只集中运行一次定向测试；若共享 lock 被占用则报告，不删除锁。

### 5. 待关闭的视图集合

用户追加确认后，`CalendarApiRepository` 的服务端状态筛选统一为 `IN_PROGRESS`、`TO_BE_CLOSED`、`CLOSED`，供本人及人员详情三种粒度共用；继续排除待审核、已驳回。仅补读取范围与状态样例，不改变关闭审核、统计完成率或任务编辑权限。效果图与视觉夹具遵守同一集合，日视图可保留「待关闭」真实状态标签。
