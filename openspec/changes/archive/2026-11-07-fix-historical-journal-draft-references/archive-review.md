# 归档核验 — fix-historical-journal-draft-references

- 日期：2026-11-06
- 基线：`06b625e`（`fix/home-notification-header`）
- Schema：`spec-driven`（未改成 anvil；本核验按用户指定的 Anvil 快速归档口径补 test-plan 与替代说明，不伪造 anvil `review.md`/`verify.md`）
- 主规格同步结论：**不执行 sync，归档使用 `--skip-specs`**。delta 的需求标题与正文已被后续的 24 小时编辑窗口模型取代。

## Delta 逐块核对

| Delta | 当前主规格 | 结论 |
|---|---|---|
| `frontend--field-journal` MODIFIED「近三天已有日志修改」 | 主规格已无该需求；`2026-11-05-journal-edit-within-24h` 把它改为「补写与当天编辑的跨日规则」「补写确认与建后编辑窗口」「月历首页与按日编辑分区」等按创建时刻计算的规则 | **淘汰，不写入主规格** |

仍然有效的意图是历史日志重开时保留未保存正文、但把引用固定为服务端基线；该意图已落在现行编辑器的草稿/基线规则中，不另立旧「近三天」需求。代码位置：`pandora_actions/lib/field/features/journal/state/journal_editor_controller.dart::_restoreHistoricalReferences`（载入与提交前校正）。

## 任务、测试与证据

- `tasks.md`：4/4 已勾选。
- 1.4 的 Git 证据：`75f6a690`（2026-10-23）在 `openspec/specs/frontend--field-journal/test-plan.md` 增加「2026-10-23 PR #38 历史引用草稿修复」台账，记录 187 项测试、58 项 `openspec validate --all`、`flutter analyze` 通过及范围限制；同提交在 `journal_backfill_test.dart` 增加两个具名用例。
- 该段后在 `ad8d5cc5`（2026-10-25）重写 sidecar 时被移除，未发现迁移到其他文件；当前 change 目录仍无 `verification.md`。187/58/analyze 为作者自报，未找到原始日志或 CI 产物，不能视为独立验证。
- 任务结论保持原样：4/4 已勾选；本节只补充 1.4 的 Git 证据与“自报、无原日志”的限制。
- `test-plan.md`：本次新建；独立审查已 APPROVE（`review.md`），本会话未按非阻断建议改写。三个 delta 场景均给出映射，其中「历史日志恢复当天未保存的引用草稿」的直接载入校正测试未找到，标为 `[ ]` 并写明缺口；取消/刷新路径的引用基线恢复有具名用例，但不冒充载入路径。
- 独立审查：已出 APPROVE（`review.md`），非阻断建议保留为后续小项；本文件不是审查结论。

## 执行状态

本会话 shell 在启动前被 Windows 文件权限阻塞（`SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`），无法运行 `openspec validate`/`openspec archive`，因此本 change 仍在活动目录。具备 shell 后的收口命令：

```powershell
openspec validate fix-historical-journal-draft-references --strict
openspec archive fix-historical-journal-draft-references --skip-specs --yes
```
