# Verification — refine-week-three-lane-overlap

验证时间：2026-10-29 23:04 +08:00
分支：`fix-task-tags`（基于 `origin/dev`，HEAD `6b7562c`）
本轮未 commit、未 push、未操作远程。

## 1. 算法与实现结果

- 每个日期先按真实正时长区间求相交连通组；下一段开始严格早于当前组最大结束时间才并入，端点相接独立成组。
- 组内用半开区间 `[start, end)` 扫描峰值并发；`columnCount = min(3, peak)`，组内所有直显片段使用同一列宽档位。
- 组内当前活动 1/2/3 条全部直显；4 条起前两列直显、第三列显示 `+n`；`n` 是该区间活动总数（4→`+4`，8→`+8`）。
- 活动数回落到 1/2 条时保留原列和组宽度，不扩宽、不居中、不换列填空；完全独立单条组仍整列宽。
- 同任务、同列、同宽度的相邻直显区间合并为一个连续矩形；只有该任务自己进入聚合或列位/宽度不可避免变化时切断。
- 第三列聚合块中性底，标签色改贴底横排细色标；浮窗列出该区间全部活动任务（包含前两列已直显任务），每条任务整行使用该任务标签低饱和底色。
- 主周视图和人员详情紧凑周复用同一 `CalendarWeekView` / `CalendarWeekTimeLayout` / `CalendarMetrics` 路径；未改人员资料卡或资料 UI。
- `dayV3Tasks()` 视觉夹具日期改为 UTC 业务墙钟，修复 local/UTC 混用导致零长度正片段、连通组峰值为 0、列选择空列表的问题；新增输入回归测试。

## 2. 规格

已执行 `git fetch --all --prune` 成功，未改动 Q2/Q4 未提交文件。

- `openspec validate refine-week-three-lane-overlap --strict --json` → **1/1 通过，0 issues，exit 0**
- 已将两个 delta 智能同步到主规格：
  - `frontend--field-calendar`：MODIFIED 7、REMOVED 2、ADDED 5
  - `frontend--field-person-calendar`：MODIFIED 1
- `openspec validate --specs --strict --json` → **58/58 通过，0 issues，exit 0**
- `openspec status --change refine-week-three-lane-overlap --json` → `isComplete: true`；`openspec instructions apply` → **21/21 tasks complete, remaining 0, state all_done**
- 主规格旧「2 条及以上全宽 `+n`」要求及旧 `+2` 场景已被移除；新条款完整管理「连通组峰值列宽、三列、总数聚合、连续矩形、浮窗全量名单、整行标签色」。
- `test-plan.md` 只保留 Requirement/Scenario → 测试文件/测试名映射，未写通过结论；运行证据在本文件。

## 3. 定向 Flutter 测试

命令：

```text
flutter test --no-pub \
  test/field/calendar/calendar_week_time_layout_test.dart \
  test/field/calendar/calendar_week_overlap_layout_test.dart \
  test/field/calendar/calendar_week_overlap_markers_test.dart \
  test/field/calendar/calendar_week_grid_test.dart \
  test/field/calendar/calendar_week_reference_visual_test.dart \
  test/field/calendar/calendar_visual_test.dart \
  test/field/calendar/calendar_layout_test.dart \
  test/field/calendar/field_calendar_page_test.dart \
  test/field/calendar/calendar_week_fixture_layout_test.dart \
  test/field/calendar/calendar_visual_fixture_contract_test.dart \
  test/field/calendar/week_three_lane_screenshot_test.dart \
  test/field/person_calendar/person_calendar_week_test.dart \
  -r expanded
```

结果：**+200 All tests passed，exit 0**。
日志：`.cache/refine-week-three-lane-overlap/targeted-tests-final.log`

关键覆盖：

- 独立单条组整列；纯 2 条组半宽；纯 3 条组三分之一；4/8 条第三列 `+4/+8`。
- A 09:00–18:00、B/C 10:00–18:00、D 11:00–12:00、E/F 14:00–14:30：A/B 各为一个连续矩形，同 x/同 width；C 在 `+4/+5` 前后多段恢复。
- 长任务多个不连续聚合区间中间恢复直显。
- 端点相接、全天、零时长、最小矩形不增加计数。
- 点击第三列显示浮窗，名单包含 A/B/C/D 全量任务；每条任务整行标签色。
- 人员紧凑周 358×396 内复用同一列宽、连续矩形和 `+4/+5` 浮窗。
- 父代理新增的视觉夹具状态契约测试通过；日历截图夹具仅含进行中/已关闭。

## 4. 格式化与分析

```text
dart format --output=none --set-exit-if-changed <13 owned files>
Formatted 13 files (0 changed)
exit 0
```

定向分析：

```text
flutter analyze --no-pub <owned implementation/test files>
No issues found!
exit 0
```

全项目 `flutter analyze --no-pub` 仍为 **3 issues / exit 1**，全部位于本轮未触碰的并发改动文件：

- `test/field/person_calendar/big_brother_person_detail_screenshot_test.dart` unused import
- `test/field/task_tags/task_tag_surfaces_test.dart` unused import
- `test/shared/people_lookup_avatar_test.dart` unused optional parameter

本变更自己的 9 个文件分析为 0 issue；没有为本轮日历改动新增 analyze 问题。

## 5. 真实 Flutter 截图证据

以下均为真实 Flutter 页面经 `RepaintBoundary` / 根 `OffsetLayer` 渲染的 PNG；不是 SVG 模拟稿，也没有把设计稿当 APP。数据状态仅 `ongoing` / `closed`。

| 截图 | 文件 | SHA-256 |
|---|---|---|
| 主周视图 A/B 连续 + C 多段 + `+4/+5` | [main-week-three-lane-390x844.png](../../../.cache/refine-week-three-lane-overlap/main-week-three-lane-390x844.png) | `16BF8F6E7B13F2C436E0C6EBBE9FA730826E19F8B40329A5D83B1B575428E18C` |
| 主周视图 `+4` 浮窗全量名单 + 整行标签底色 | [main-week-overlap-popover-390x844.png](../../../.cache/refine-week-three-lane-overlap/main-week-overlap-popover-390x844.png) | `BA15A18FA9AC69CE3ADAC31D1249A657097BF906AF8C1A401120B9FB28CA73BD` |
| 人员详情紧凑周（396 高卡内） | [person-detail-week-three-lane-390x844.png](../../../.cache/refine-week-three-lane-overlap/person-detail-week-three-lane-390x844.png) | `423BB08F53A397F981002A6F8F6FDE417588B36DA279154236E5D4048E27038C` |
| 现有 390×844 日卡截图（已刷新） | [day-390x844-light.png](../../../.cache/ui-audit/implementation-v3/calendar/day-390x844-light.png) | `E5DADBDB20639BC0DC577AB6520DB68D33E7C4DD2ED31CC7A49F3BA50495ABD1` |

日卡截图命令：

```text
flutter test --no-pub test/field/calendar/calendar_visual_test.dart \
  --plain-name "390×844 浅色：状态、起止与发起/接收层级完整" -r expanded
```

结果：**+1 All tests passed，exit 0**；截图最后写入时间 `2026-10-29 23:04:18`。

## 6. 自检结论

- A/B 整条矩形连续、同 x/同 width；无全宽→半宽→三分之一台阶。
- C 在聚合段后回到第三列，多段恢复；第三列中性底 + 贴底色标，`+4/+5` 可读。
- 浮窗列全部 4 条活动任务，包含已直显的 A/B；每行整行标签底色，不再只有窄条/chip。
- 人员资料卡与资料 UI 未改；紧凑周复用同一算法，396 高内无溢出。
- 主规格、delta、test-plan、tasks 与本轮真实运行证据已对齐；未提交、未推送、未归档。
