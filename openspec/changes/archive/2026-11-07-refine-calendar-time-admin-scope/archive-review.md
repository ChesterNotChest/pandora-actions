# 归档核验 — refine-calendar-time-admin-scope

- 日期：2026-11-07
- 基线：`06b625e`（`fix/home-notification-header`；独立归档复核会话 HEAD）
- Schema：`anvil`（`.openspec.yaml` 另含 `retire_capabilities: true`）
- 主规格同步结论：**不执行 sync，归档必须使用 `--skip-specs`**。本 change 的主规格已在实现期先行同步；其后日历重叠、全天区、小时高度、一般编辑时分与全天任务又被后续 change 改写。再次同步会用 84dp、两行横条、一般编辑仅日期等旧条款覆盖当前 36dp、单行横条加计数、完整时分编辑合同。
- 归档门禁：**当前阻塞，不得归档**。`verify.md` 的 `DECISION: FAIL` 未解决（全仓库零跳过门禁：外部真实模型测试未启用），且未见用户对该门禁的明确豁免。`--skip-specs` 只解决 delta 回退风险，不解除 FAIL；必须先补跑/验收或取得用户明确豁免，再重新审查归档。

## Delta 逐块核对

下表的主规格行号均指该行 delta 对应的 `specs/<capability>/spec.md`。

| Delta | 当前主规格 / 代码事实 | 结论 |
|---|---|---|
| `frontend--field-calendar` 84dp、两行全天区、同日并排、同一任务一天一条连续块 | 主规格 `:366-370` 当前为 36dp、全天区一行横条加一行 `+N`；`:962-1052` 为最多三列、4 条起第三列 `+n`、同任务相邻直显区间可合并。`refine-week-three-lane-overlap`、`compact-week-all-day-band` 等后续 change 已把这些合同写回主规格 | **淘汰，禁止覆盖** |
| `frontend--field-task-detail` 新建整合日期时间弹窗 + 一般编辑/重提仅日期 | 弹窗主体在 `:157-215` 仍有效；但 `:221` 当前允许一般编辑/重提修改完整时分，`:248-276` 另规定全天任务只选日期并保留时间戳。delta 的「一般编辑仅日期、不新增时分入口」已过时 | 部分淘汰，禁止整块覆盖 |
| `frontend--design-language` 日历静态文本、下拉刷新、周重叠并排、月格省略提示 | 静态文本与刷新边界仍在 `:117`、`:187-224`；周视图现为最多三列/4 条起第三列聚合；月格提示当前为 `+n` 而非省略号（`:149-157`） | 部分淘汰，禁止覆盖 |
| `frontend--admin-shell` 移除 Web 任务管理、导航收缩、开放非管理员登录 | 主规格 `:27-41`、`:76-118` 已包含任务退役与登录开放；`admin_nav_test.dart`、`admin_routes_test.dart`、`admin_admission_test.dart` 对应用例存在 | 已同步，不重写 |
| `frontend--admin-task` 全部任务管理要求 REMOVED | 主规格目录已不存在；`retire_capabilities: true` 的退役结果已生效 | 已退役，不重建 |
| `backend--role-permission` 管理端登录不按职位拦截 | 主规格 `:266-294` 同名要求与四个场景存在；`AuthServiceTest.java:169`、`AuthControllerTest.java:81` 对应用例存在 | 已同步，不重写 |
| `backend--user` 不泄露账号存在性、首次登录同一权限来源、移除职位准入名单 | 主规格 `:702-731`、`:790-818` 已包含；旧的职位准入与准入名单要求已不存在 | 已同步，不重写 |

## 任务、测试与证据

- `tasks.md`：28/28 已勾选；保留当时实施记录，不回改勾选。
  - 组 1.2/1.5 的「一般编辑/重提保持既有日期编辑」：当前 `task_detail_page_test.dart:117` 已断言「编辑与重提可修改完整时分」，`:830` 覆盖全天任务只改日期并保留标记。
  - 组 2.7/2.8 与 4.3 的并排/84dp：当前为 36dp、最多三列、4 条起第三列 `+n`（`calendar_metrics.dart:145-147`、`calendar_week_time_layout.dart:754`）。
  - 组 3 的 Web 任务退役、开放登录与统一认证失败：仍与主规格一致；`admin_routes_test.dart:130`、`admin_admission_test.dart:44`、`AuthServiceTest.java:169` 等具名用例存在。
- `verify.md`：保留首轮与最终验收的真实历史结果（2350 Flutter 通过、后端 777 通过 + 1 个外部真实模型跳过，`DECISION: FAIL`）。本会话未重跑，也不把 FAIL 改写成 PASS；归档不改变该严格门禁结论。
- `test-plan.md`：131 行历史映射加 4 条当前补充；当前 delta 共 133 个 Scenario，约 20 个旧定位已标为历史，补充只确认当前定位存在、未执行；不把旧映射当作当前覆盖证明。`verify.md` 的 FAIL 仍未被测试或豁免解决。
- 当前文件级证据（只确认存在与断言，不代表执行）：`calendar_week_overlap_markers_test.dart`、`calendar_week_time_layout_test.dart`、`task_detail_page_test.dart`、`admin_routes_test.dart`、`admin_admission_test.dart`、`AuthServiceTest.java`、`AuthControllerTest.java`。
- 独立审查：`review.md` 的 `APPROVE_WITH_CHANGES` / `CHANGES_APPLIED: yes` 是计划/实现审查；本会话未出具新的 review。

## 执行状态

独立归档复核会话（2026-11-07）实际执行：`git fetch --all --prune` 成功；HEAD 为 `06b625e`；`openspec validate refine-calendar-time-admin-scope --strict --json` 通过（0 failed），同时返回 3 条 `Archive would refuse this delta` INFO。`openspec archive` **未执行，也不应在 FAIL 未豁免时执行**；本次文档修正未重跑 Flutter/Dart 测试。

```powershell
openspec validate refine-calendar-time-admin-scope --strict
# 归档前置：补跑/验收外部真实模型测试，或取得用户对该 FAIL 门禁的明确豁免
# openspec archive refine-calendar-time-admin-scope --skip-specs --yes   # 仅在前置满足后执行
```

归档前不修改主规格；归档后按 `anvil-test-plan` 规则决定 sidecar 是否恢复更新。本 change 不新增未来映射。

本次只改本 change 目录：未修改代码、主规格或主 sidecar；未提交、未归档、未推送。
