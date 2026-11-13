# 归档核验 — fix-calendar-overlap-and-navigation

- 日期：2026-11-07
- 基线：`06b625e`（`fix/home-notification-header`；独立归档复核会话 HEAD）
- Schema：`anvil`
- 主规格同步结论：**不执行 sync，归档使用 `--skip-specs`**。日期标记与展开页返回已经进入主规格；重叠布局、两行全天区、首页待审核铃铛与旧四状态筛选均已被后续 change 改写；总表只保留旧审核上下文兼容预选。再次同步会用旧的全宽 `+2`/两行全天区/四状态/待审核铃铛覆盖当前三列/单行横条加计数/五状态/通知中心合同。

## Delta 逐块核对

下表的主规格行号均指该行 delta 对应的 `specs/<capability>/spec.md`。

| Delta | 当前主规格 / 代码事实 | 结论 |
|---|---|---|
| `frontend--field-calendar` MODIFIED「周视图使用七列日期泳道与二十四小时时间轴」 | `specs/frontend--field-calendar/spec.md:366-370` 当前为 36dp、全天区一行横条加一行 `+N`；`calendar_metrics.dart:145-147` 为 36。delta 的 36dp 与当前一致，但「全天区固定两行」的旧容量已被 `2026-10-30-compact-week-all-day-band` 改写；`tasks.md` 4.2 的 72dp 只是当时记录 | 部分淘汰，禁止整块覆盖 |
| `frontend--field-calendar` MODIFIED「周视图任务按业务时刻定位」「名称换行」「跨天切分」 | 主规格 `:496`、`:538`、`:566` 已改为按连通组固定列宽、4 条以上第三列 `+n`；delta 仍写普通块全宽和任意 `+n` | 旧条款，禁止覆盖 |
| `frontend--field-calendar` REMOVED/ADDED「短任务」「同日重叠」「重叠计数」「重叠分段排除端点与全天对象」「连续适配」 | 主规格 `:609-676`、`:962-1052` 当前为最多三列、1/2/3 条直显、4 条起第三列总数 `+n`；由 `refine-week-three-lane-overlap` 同步并随后续调整 | 旧 `+2`/全宽聚合淘汰，禁止写入 |
| `frontend--field-calendar` ADDED「浮窗锚定」「浮窗清单」「浮窗交互」 | 主规格 `:678-748` 保留浮窗，但名单必须包含全部活动任务、条数等于 `+n`、整行标签底色；delta 仍按 `+2/+3` 且没有整行底色 | 部分淘汰，按当前主规格 |
| `frontend--field-calendar` ADDED「周/月日期标记不以黑色轮廓表示选中」 | 主规格 `:750-782` 同名要求与场景已存在 | 已同步，保留 |
| `frontend--field-home` MODIFIED「首页独立待审核入口」 | 主规格已无此要求；`specs/frontend--field-home/spec.md:49-78` 为「首页固定通知入口与未读徽标」，由 `2026-11-03-add-task-notification-center` 取代 | **淘汰，不写入主规格** |
| `frontend--field-home-expanded` MODIFIED「展开页允许滚动并遵循三级返回」 | 主规格 `:9-31` 保留同一意图，措辞已改为「顶部公司摘要」；当前导航测试仍存在 | 语义已同步，不重写旧措辞 |
| `frontend--field-task-overview` ADDED「待审核入口复用任务总表并预选状态」+ MODIFIED「状态标签并集筛选」 | 主规格 `:24`、`:70-114` 已改为五状态、详情返回复核和旧审核上下文兼容；首页铃铛不再直达总表。后续 `align-task-list-fields-with-feishu`、`fix-task-list-scope-and-status-recheck` 已写入 | 旧四状态/首页直达语义淘汰，禁止覆盖 |

## 任务、测试与证据

- `tasks.md`：30/30 已勾选；本清单保留当时实施记录，不回改勾选。
  - 组 2/3 的首页待审核铃铛已被 2026-11-03 通知中心归档取代；总表只保留旧审核上下文兼容预选。当前 `field_home_page.dart:266-274` 使用 `NotificationBell`，`home_review_entry_test.dart:112` 断言铃铛打开通知列表而非任务总表；`:154` 只保留旧审核上下文兼容预选。
  - 组 4 的 72dp：当前为 36dp（`calendar_metrics.dart:145-147`；`calendar_week_overlap_markers_test.dart:610` 的测试名已是「小时跨度 36」）。
  - 组 5-8 的 `+2`/全宽聚合：当前为最多三列、4 条起第三列 `+n`（`calendar_week_time_layout.dart:754` 的 `min(3, peak)`，`WeekOverlapBlock` 见 `:208`；`calendar_week_view.dart:783` 按 `columnCount` 分宽）。
  - 组 10 的 2479 项、源码 `2d664e9`、APK 与格式结果：均为当时结果，本会话没有重跑，不代表当前树。
- `verify.md`：历史结论 `PASS_WITH_WARNINGS`；其中 2479/0/0、analyze、format、APK 记录保持原样，本次不追加通过声明。
- `test-plan.md`：73 行历史映射加 2 条当前补充；表内 32 个旧定位已统一标为历史，当前补充只确认定位存在、未执行，不把旧行当作当前测试存在性证明。
- 当前文件级证据（只确认存在与断言，不代表执行）：`calendar_week_grid_test.dart`、`calendar_week_time_layout_test.dart`、`calendar_week_overlap_markers_test.dart`、`calendar_week_overlap_layout_test.dart`、`home_expanded_navigation_test.dart`、`home_review_entry_test.dart`。
- 独立审查：`review.md` 的 `APPROVE_WITH_CHANGES` 是计划/实现审查，不代替本次归档核验；本会话未出具新的 review。

## 执行状态

独立归档复核会话（2026-11-07）实际执行：`git fetch --all --prune` 成功；HEAD 为 `06b625e`；`openspec validate fix-calendar-overlap-and-navigation --strict --json` 通过（0 failed），同时返回 3 条 `Archive would refuse this delta` INFO；因此 `openspec archive ... --skip-specs --yes` 是保留当前主规格的可行收口方式。本次文档修正会话未重跑 Flutter/Dart 测试，也不把当时 2479 项写成当前通过。

```powershell
openspec validate fix-calendar-overlap-and-navigation --strict
openspec archive fix-calendar-overlap-and-navigation --skip-specs --yes
```

归档前不修改主规格；归档后按 `anvil-test-plan` 规则决定 sidecar 是否恢复更新。本 change 不新增未来映射。

本次只改本 change 目录：未修改代码、主规格或主 sidecar；未提交、未归档、未推送。
