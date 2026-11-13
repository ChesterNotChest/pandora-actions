# Plan Review

## Review Record

- Change: improve-tag-color-picker
- Reviewer: 独立归档复核（2026-11-07；原 spec-driven，用户随后要求转换为 anvil）
- Access: read-only; this file is the only write
- Reviewed plan: `proposal.md`、`specs/**/spec.md`、`design.md`、`test-plan.md`、`archive-review.md`、`tasks.md`、`verification.md`
- Invalidation scope: 任何 Requirement/Scenario/design/test-plan 映射/定位/Assertion scope/Coverage note 的语义修改都会使本复核失效。
- Scope limit: 归档材料与 test-plan 映射；实现、任务完成、测试执行与归档完成不在本复核范围。

> 转换说明：本文件产生于 spec-driven 阶段；2026-11-07 用户要求将 change 转换为 anvil。以下独立复核内容与 findings 保留原文，不冒充转换后的新 anvil 计划审查，也不冒充实现验证。

## 归档准备独立复核（2026-11-07）

- **范围**：`archive-review.md`、当前主规格、2 个 delta、`test-plan.md`、`tasks.md`、`verification.md`。只读核对；唯一写入为本 `review.md`；未运行 Flutter/Dart 测试，未归档、未提交、未推送。
- **本会话实际执行**：`git fetch --all --prune` 成功；`06b625e` 是当前 HEAD；转换前 `openspec validate improve-tag-color-picker --strict --json` 通过（0 failed、0 issue），当时 `schemaName` 为 `spec-driven`。转换为 anvil 后尚未重跑 validate，不得把转换前结果当作 anvil 校验通过。

### schema 边界与转换

本复核产生时 `.openspec.yaml` 为 `spec-driven`。用户随后明确要求转换为 `anvil`；`.openspec.yaml` 已改为 `anvil`，并保留本 review 与 test-plan。此次转换不改变本复核的 findings；本文件仍只审查归档材料与测试映射，不冒充对 anvil 计划的重新审查，也不冒充实现验证。转换后应重新运行 `openspec validate improve-tag-color-picker --strict`。

## Findings

### 替代关系核实：标签旧 delta 已被固定十二色取代

结论成立，且必须 `--skip-specs`。

- 当前主规格 `frontend--field-tag-management/spec.md:14-25` 要求四列三行固定十二色，并明确 `SHALL NOT` 自动随机配色、读取全部标签避色、连续调色盘和 HEX 输入。
- `tag_palette.dart:1-15` 只有十二个固定色；`tag_management_page.dart:353` 使用 `tag-fixed-palette`。
- 本 change 的 `frontend--field-tag-management` delta 仍要求随机默认色、独立调色盘、HEX 和推荐色，与当前主规格相反。若 sync，会把旧随机/调色盘要求重新写入主规格，属于回退；只能以 `--skip-specs` 归档。
- `frontend--field-home-expanded` delta 的 16/16/12 留白与信息分层仍有效；主规格 `:49-63` 的正文已包含这些约束，但主规格没有同名“四格密度保持”Scenario，而是用“不改变顶部摘要预览密度”覆盖。该 delta 已同步，不需要重写。

### test-plan：未发现虚构，但有一个明确的未覆盖场景

- 本 change 原无 test-plan；新增文件只映射仍有效的 `frontend--field-home-expanded` 3 个 Scenario，明确不把淘汰的标签 delta 映射到旧随机/调色盘测试。这个口径正确。
- 已核对的两个勾选定位真实存在：
  - `pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层`：`home_expansion_test.dart:101` 起，断言 `ListView.padding == 16`、`HomeTaskTile.contentPadding == 16`、相邻卡片约 12、状态/截止日期分层且不伪造关联人。
  - `pandora_actions/test/field/home/home_expanded_navigation_test.dart::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表`：`:68` 的参数化测试真实存在。
- “四格密度保持”现映射到计划定位 `[ ] pandora_actions/test/field/home/home_expansion_test.dart::四格预览保持紧凑内边距（待创建）`，并给出 Coverage note，明确该测试尚未创建、不宣称完整覆盖。这是诚实的缺口，不是编造；主规格也没有该 Scenario，归档时应保留该缺口说明，不能把它写成已覆盖。
- 未发现凭空生成的测试名或“已通过”声明；`verification.md` 的 37/2388/2393 与截图被标为旧随机/调色盘实现记录，未重跑，符合实际。

### tasks：9/9 计数真实，历史任务不得当当前证据

- `openspec list` 为 9/9；顶部 `tasks.md:1` 已说明随机默认色、调色盘/HEX 已被 2026-10-25 归档 change 取代，组 4.2 的展开列表留白仍与主规格一致。
- 组 1、2、4.1/4.3 的旧实现任务仍保留勾选，是历史记录；不应当作当前固定十二色实现的证明。未发现伪造的完成勾选或测试结果。

### archive-review 的执行状态

原复核指出的虚假执行状态已在本轮修正：`archive-review.md` 现记录独立复核会话的 `git fetch`、HEAD `06b625e` 与转换前 strict validate 结果，不再声称无 `.git` 或 shell 阻塞。该项不改变标签 delta 的替代关系。

## Verdict

VERDICT: APPROVE_WITH_CHANGES

范围说明：本结论的审查对象是归档材料与 test-plan 映射；它产生于 spec-driven 阶段，按用户指示转换为 anvil 后保留为 review artifact，不冒充实现验收或新的 anvil 计划审查。

标签旧 delta 确已被固定十二色取代，主规格无须回落；`frontend--field-home-expanded` 的有效部分已在主规格，新增 test-plan 也没有虚构测试。归档前应：① 记录 schema 转换及本 review 的有限范围，不声称转换前 validate 等于 anvil 校验通过；② 保留“四格密度保持无直接测试”的 Coverage note，不把它写成已覆盖；③ 使用 `--skip-specs`，并保留 `verification.md` 的历史非当前声明。转换后须重新运行 `openspec validate improve-tag-color-picker --strict`。

## Anvil 转换后复核（2026-11-07）

- `.openspec.yaml` 现为 `schema: anvil`；`openspec status` 显示 proposal/specs/design/test-plan/review/tasks 均 done。
- 转换后已实际重跑 `openspec validate improve-tag-color-picker --strict --json`：**0 failed、0 issue**。转换前的 spec-driven 校验结果不再是当前 schema 的唯一依据；本轮已补上 anvil 校验。
- `test-plan.md` 已按 anvil 结构重建：仍有效的 `frontend--field-home-expanded` 3 个 Scenario 均已列出；两项已有定位真实存在（`home_expansion_test.dart:101`、`home_expanded_navigation_test.dart:68`）；“四格密度保持”保留 `[ ] ...（待创建）` 与 Coverage note；7 个旧标签 Scenario 列入“未映射/已过期”表并明确不是通过证据。
- `tasks.md` 仍为 9/9，旧随机配色/调色盘任务保留为历史；`verification.md` 的 37/2388/2393 与截图是旧实现记录，本轮没有重跑，不能写成当前通过。
- 范围限制：本文件是**转换后的归档 review**，不是转换前已经完成的 anvil 计划 gate 的追溯证明；它只确认归档材料、替代关系和 test-plan 映射。主规格已由固定十二色取代旧标签 delta，`frontend--field-home-expanded` 已同步，故按“证明过期”的归档路径处理，归档使用 `--skip-specs`。
- 未覆盖项：“四格密度保持”的直接测试仍未创建；这只能作为已知缺口保留，不能写成已覆盖或已通过。

### 最终 Verdict

VERDICT: APPROVE（仅按过期记录归档，`--skip-specs`）

旧标签 delta 已被固定十二色主规格取代，主规格无须回落；转换后的 anvil 严格校验通过，test-plan 未虚构当前测试，已过期场景已明确隔离。归档不得声称验证通过：`verification.md` 的历史结果与“四格密度保持”的待创建测试都应保留为非当前、未覆盖证据。若要求把本 change 当作新的 anvil 计划从零重跑计划门禁，则本转换不具备追溯效力，需另建/重审 change。
