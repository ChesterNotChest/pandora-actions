# 归档核验 — fix-task-create-tags

- 日期：2026-11-06
- 基线：`06b625e`（`fix/home-notification-header`）
- Schema：`spec-driven`（未改成 anvil；本核验按用户指定的 Anvil 快速归档口径补 test-plan 与替代说明，不伪造 anvil `review.md`/`verify.md`）
- 主规格同步结论：**不执行 sync，归档使用 `--skip-specs`**。本 change 的 delta 已在实现期间进入主规格，且其中两块又被后续 change 改写；再次同步会回退主规格。

## Delta 逐块核对

| Delta | 当前主规格 | 结论 |
|---|---|---|
| `backend--task` ADDED「创建任务可原子写入初始标签」 | `specs/backend--task/spec.md:679` 同名需求与六个场景逐字存在 | 已同步，不重写 |
| `backend--tag-target` MODIFIED「标记写入遵循目标的完整编辑资格」 | `specs/backend--tag-target/spec.md:16` 同名需求存在；后续又补了标签重判、锁内状态等场景 | 已同步，不重写 |
| `frontend--field-task-detail` MODIFIED「任务详情支持多标签且独立保存标记」 | `specs/frontend--field-task-detail/spec.md:33` 已存在，并新增「任务标签实际增删后，任务状态以服务端返回为准」及对应场景 | delta 较旧，禁止覆盖 |
| `frontend--field-task-detail` ADDED「新建任务表单提供初始标签选择」 | `specs/frontend--field-task-detail/spec.md:315` 同名需求与六个场景逐字存在 | 已同步，不重写 |

## 任务、测试与证据

- `tasks.md`：17/17 已勾选，无未完成任务。
- 验证记录：后端 9 个测试类 93 项通过；前端 6 个文件 59 项通过；`flutter analyze` 无问题；契约导出与两份快照一致。真实 MySQL 的 3 项按环境跳过，`verification.md` 未宣称 MySQL 行锁通过；SQLite 真实事务回滚已覆盖。
- `test-plan.md`：已按独立 review 的 REVISE 阻断点重写为 Anvil 结构（capability → requirement → scenario、逐 locator 复选框、Assertion scope、Coverage note）；补齐 `backend--tag-target` 十二场景、首标签颜色、前端颜色/重开/失败草稿断言；移除当前工作树不存在的 `AuditDetailPolicyTest` / `initialTagCount` 行。两个真实缺口（跨业务日旧规则、标签锁前并发）保留 `[ ]`，未写成通过。
- 独立审查：已出 REVISE（`review.md`）；test-plan 已按阻断点修正，等待审查员重审。本文件不是审查结论。

## 执行状态

本会话 shell 在启动前被 Windows 文件权限阻塞（`SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`），无法运行 `openspec validate`/`openspec archive`，因此本 change 仍在活动目录。具备 shell 后的收口命令：

```powershell
openspec validate fix-task-create-tags --strict
openspec archive fix-task-create-tags --skip-specs --yes
```

归档前不应修改主规格；归档后再按 `anvil-test-plan` 规则决定 sidecar 是否需要恢复更新。
