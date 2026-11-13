# Proposal

## Why

带标签任务在日视图、人员详情月 `+n` 列表和个人十大候选列表中仍只显示左侧色条、头像圆点或标签 chip，没有把标签色铺到整条任务表面。用户已明确要求任务条/任务卡的最外层背景取标签色，局部装饰不能替代。

## What Changes

- 按用户追加决定，将本人及人员详情月、周、日日历的服务端筛选范围纳入待关闭（`TO_BE_CLOSED`）；保持原有关联条件与关闭审核，不改 AI 完成率统计口径。

- 纠正视图规格中的已驳回展示示例；月、周、日截图夹具沿用真实接口的 `IN_PROGRESS` / `TO_BE_CLOSED` / `CLOSED` 状态边界，避免效果图误导实现。
- 日视图的完整任务卡与人员详情紧凑任务卡，均由最外层 `PaperCard` 承载 `AppColors.tagTint(task.tagColorHex)`。
- 人员详情月视图 `+n` 溢出任务列表的每一行，由 `ListTile.tileColor` 承载同一标签底色。
- 个人十大“添加任务”候选任务的每一行，由最外层 `PaperCard` 承载同一标签底色。
- 无标签时继续使用 `AppColors.tagTint(null)` 的既有中性回退。
- 测试直接断言最外层卡片/行的背景，不允许后代色条或 chip 冒充整条背景。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-calendar`: 日视图任务卡增加整卡标签底色要求。
- `frontend--field-person-calendar`: 人员详情紧凑日卡与月 `+n` 溢出任务行增加整行标签底色要求。
- `frontend--field-personal-top-tasks`: 候选任务行增加整行标签底色要求。

## Impact

- `pandora_actions/lib/field/features/calendar/calendar_day_view.dart`
- `pandora_actions/lib/field/features/person_calendar/field_person_calendar_page.dart`
- `pandora_actions/lib/field/features/personal_top_tasks/widgets/personal_top_tasks_picker_view.dart`
- 对应组件/页面测试与现有截图测试
- 不修改后端、OpenAPI、Q2 新建任务标签入口、Q3 周重叠弹窗、Q4 头像槽、周布局或日志引用任务。
