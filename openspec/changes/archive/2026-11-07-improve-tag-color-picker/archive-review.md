# 归档核验 — improve-tag-color-picker

- 日期：2026-11-07
- 基线：`06b625e`（`fix/home-notification-header`；独立归档复核会话 HEAD）
- Schema：`anvil`（2026-11-07 按用户要求从 `spec-driven` 转换；`review.md` 保留原独立归档复核的范围说明，不冒充实现验收或新的 anvil 计划审查）
- 主规格同步结论：**不执行 sync，归档使用 `--skip-specs`**。主规格的标签表单已由 `2026-10-25-journal-month-calendar-and-fixed-tag-palette` 改为固定十二色，并明确 SHALL NOT 随机配色、调色盘或 HEX；本 change 的标签 delta 与其相反。再次同步会回退当前固定色板。首页展开留白 delta 与主规格一致，但不足以单独同步整包。

## Delta 逐块核对

下表的主规格行号均指该行 delta 对应的 `specs/<capability>/spec.md`。

| Delta | 当前主规格 / 代码事实 | 结论 |
|---|---|---|
| `frontend--field-tag-management` ADDED「新建标签自动选择易区分的随机颜色」「创建和编辑通过独立调色盘自选颜色」 | `specs/frontend--field-tag-management/spec.md:14-25` 当前要求四列三行固定十二色，明确 SHALL NOT 自动随机配色、读取全部标签避色、连续调色盘或 HEX 输入。`tag_palette.dart` 只含十二个固定色；`tag_management_page.dart:353` 使用 `tag-fixed-palette` | **淘汰，不写入主规格** |
| `frontend--field-home-expanded` ADDED「展开列表保留页面与条目留白」 | `specs/frontend--field-home-expanded/spec.md:49-63` 当前要求 16 页面留白、16 框内边距、至少 12 条目间距及首行/状态/截止日期分层；`home_expanded_page.dart:137,146` 与 `home_expansion_test.dart:101` 对应 | 已同步，不重写 |

## 任务、测试与证据

- `tasks.md`：9/9 已勾选；保留当时实施记录，不回改勾选。
  - 组 1、2 与 4.1/4.3 的随机默认色、调色盘、HEX、推荐色卡：已被固定十二色取代。`tag_management_test.dart:218` 当前断言「创建表单不读取全部颜色，十二色按四列三行直接展示」，`:122` 覆盖十二色创建/编辑，`:274` 覆盖允许同色；`tag_colors.dart::TagColors.suggest` 仍存在但生产表单不再调用，只由 `tag_colors_test.dart` 直接测试。
  - 组 4.2 的展开列表留白与信息分层：仍与主规格一致；`home_expansion_test.dart:101` 断言 `ListView.padding == 16`、每个任务卡 `contentPadding == 16`、相邻卡片间距约 12、状态/截止日期分层且无关联人伪造。
- `verification.md`：37 项专项、2388 项全量、2393 项早期全量与 89.28% 覆盖率均为旧随机配色/调色盘实现的记录；本会话未重跑，不代表当前固定十二色实现。
- `test-plan.md`：已按 anvil 结构重建；映射仍有效的 `frontend--field-home-expanded` 3 个 Scenario，其中「四格密度保持」标 `[ ]` 并注明测试待创建；7 个已淘汰/未映射的标签场景列在「未映射 / 已过期场景」表，明确不作为当前通过证据。
- 当前文件级证据（只确认存在与断言，不代表执行）：`tag_palette.dart`、`tag_management_page.dart`、`tag_management_test.dart`、`home_expanded_page.dart`、`home_expansion_test.dart`。
- 独立审查：`review.md` 是独立归档复核；它产生于 spec-driven 阶段，转换为 anvil 后保留为 review artifact，审查范围仍限于归档材料与 test-plan 映射，不冒充实现验收。转换后未重新派发独立的 anvil 计划审查。

## 执行状态

独立归档复核会话（2026-11-07）实际执行：`git fetch --all --prune` 成功；HEAD 为 `06b625e`；转换前 `openspec validate improve-tag-color-picker --strict --json` 通过（0 failed、0 issue，schema 为 `spec-driven`）。转换为 anvil 后**尚未重跑 validate/archive**，不能把转换前结果当作 anvil 校验通过，也不能声称归档已完成。

```powershell
openspec validate improve-tag-color-picker --strict   # 转换 anvil 后必须先重跑
openspec archive improve-tag-color-picker --skip-specs --yes
```

归档前不修改主规格；归档后如需更新 sidecar，按当前主规格另作核对，本 change 不生成未来映射。

本次只改本 change 目录：未修改代码、主规格或主 sidecar；未提交、未归档、未推送。
