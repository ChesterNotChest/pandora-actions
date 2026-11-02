## Why
周视图顶部全天区当前把两条横条与一行 `+N` 计数排成三层，整体占高偏多；跨天任务还会在每一天列下各挂一个相同数字，看起来像重复。用户希望全天区只保留两行高，并把相同数量的折叠提示合并成一个。

## What Changes
- 全天区改为固定两行高：第一行承载全天横条，第二行只承载 `+N` 计数；横条上限由两条降为一条。
- 同一天被折叠的任务按稳定顺序计数；连续多天折叠数量相同时合并为一个 `+N`，落在该段最后一天的日期列，数量不同时仍按天分别显示。
- 更新周视图布局与规格中「两行横条容量」的既有口径，并同步受影响的布局、组件与参考图用例。

## Capabilities
- `frontend--field-calendar`：修改「周视图以固定全天区承载连续整日片段」「周视图使用七列日期泳道与二十四小时时间轴」「重叠分段排除端点与全天对象」三条要求中关于全天区容量与 `+N` 的口径。

## Impact
- 代码：`calendar_metrics.dart`（全天区高度与计数行）、`calendar_week_time_layout.dart`（横条行数上限）、`calendar_week_view.dart`（计数行位置与跨天合并）。
- 测试：`calendar_week_time_layout_test.dart`、`calendar_week_grid_test.dart`、`calendar_week_fixture_layout_test.dart`、`calendar_week_reference_visual_test.dart`。
- 无后端、接口或数据模型改动；`+N` 的点击入口仍进入该日日视图完整列表。
