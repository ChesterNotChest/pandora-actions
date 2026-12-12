# Plan Review

## Review Record

- Change: redesign-admin-industrial-editorial
- Reviewer: 独立子代理 /root/review_last
- Access: read-only; this file is the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- test-plan.md: 截图与具名回归用例均为待实施映射，实际实现时需按所列断言和人工检查执行，不能将当前未勾选映射当作通过证据。
- 当前 dev 落后 origin/dev 四个提交；实施前需继续检查最新远端与本规划的关系。

## Verdict

VERDICT: APPROVE

---

# 独立复审（fresh-context，本轮）

> 上方原 review 作为历史记录保留；其 APPROVE 是既往结论，不是本轮结论。参考图视觉已由用户确认，本轮不讨论审美，也不要求重新审批图片；Web 新视觉本身是预期变化，员工端仍保持原规则。

## Review Record

- Change: redesign-admin-industrial-editorial
- Reviewer: 独立 fresh-context Anvil 计划审查者（DSH）；非计划作者，未启动子代理；前一位 429 审查代理没有交付
- Access: read-only；本轮仅写入本 review.md
- Reviewed plan: proposal.md、specs/frontend--admin-reference-appearance/spec.md、specs/standard--frontend-visual-style/spec.md、design.md、test-plan.md
- Context checked（上一轮基线）: AGENTS.md；`git -c http.proxy= fetch --all --prune` 成功；工作树 HEAD `fa66adc4ae67b8c55dd4f58e40262ddb534a6fcb`，origin/dev `b4f32bfe16c639248119e7a26e531647734e10c5`；已阅读相关主规格、Flutter 管理端源码（`AdminApp`、`AdminShell`、`SharedLoginPage`、`AppColors`）及 PR133 的 `move-customer-excel-import-to-web` 计划作为背景。未运行测试或截图，未修改代码、计划正文或 tasks。原 review 中“当前 dev 落后 origin/dev 四个提交”的历史说明已过时，以上述 fetch 后 HEAD 为准。
- Baseline follow-up（本轮）: 当前 HEAD `0c84fb5ead6bf273fb5d835237691494d0e28c5c`，origin/dev `03737f5caafb7126c0e087cfc0d0c7e779f4b601`（merge PR #133）；自上一轮基线 `fa66adc4` 起本 change 的 proposal/specs/design/test-plan 无变化，`frontend--admin-shell` 与 `frontend--client-entrypoints` 主规格也未被该合并改动。PR133 的 `move-customer-excel-import-to-web` 计划工件现已在本仓库，其 tasks 仍未勾选，页面实现仍为 future。原 Review Record 的 `fa66adc4`/`b4f32bfe` 作为上一轮记录保留。此次基线核对未发现 PR133 带来的新的直接规格冲突；三个 Blocking 继续成立。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

1. **管理端浅色主题与未修改的 `frontend--admin-shell` 主规格直接冲突，且本 change 没有声明该 capability**

   - 依据：`design.md:13` 明确写“管理端局部主题与组件承载配色、排版、线条、表格、弹窗”；`proposal.md:19-20` 的 Modified Capabilities 只有 `frontend--admin-reference-appearance` 和 `standard--frontend-visual-style`。但 `openspec/specs/frontend--admin-shell/spec.md:192` 规定明暗切换“沿用现有 `adminLight` 与深色主题”“不引入新主题或第二套局部主题”，`:204` 的场景进一步要求“管理端固定使用现有浅色/深色 Web 视觉”，`:208` 也禁止第二套局部主题。现有侧车还明确断言旧颜色/导航保持：`openspec/specs/frontend--admin-shell/test-plan.md:289-296`。
   - 原因：本计划要改变管理端浅色外观并以“局部主题”承载，却没有把 `frontend--admin-shell` 加入 Modified Capabilities，也没有修改上述要求与场景。这不是要求保留旧蓝色外观；问题是新外观与仍生效的主规格、侧车断言不一致，实施时必然违反或需要改测试。`standard--frontend-visual-style` 新增的管理端例外只覆盖公共视觉标准，不能自动覆盖另一个 capability 的“固定使用现有视觉/不引入新主题”条款。
   - 修正：把 `frontend--admin-shell` 加入 Modified Capabilities，增加 delta 并改写上述要求/场景，明确工业编辑浅色是管理端唯一的浅色主题源：建议原地重设 `adminLight` 的语义色值，仍复用同一 `VisualBrightnessController`，不增加明暗切换、风格开关或第二套局部主题；同步更新 `frontend--admin-shell/test-plan.md:289-296` 及其旧断言。如果确实要新增独立局部主题，则必须修改“不引入新主题或第二套局部主题”的文本和对应测试，而不是只在 design 中称“局部主题”。

2. **登录页改版与未修改的 `frontend--client-entrypoints` 主规格冲突，且实施路径没有说明仍复用唯一共享登录实现**

   - 依据：`proposal.md:7` 要更新登录视觉；`specs/frontend--admin-reference-appearance/spec.md:11-12` 要求“登录页呈现品牌与表单双栏”；`specs/standard--frontend-visual-style/spec.md:126-135` 要求管理端浅色登录使用工业编辑外观。但 `openspec/specs/frontend--client-entrypoints/spec.md:73` 规定“仍由唯一共用登录实现按员工端参数适配，管理端位置、外观和逻辑不变”，`:87` 进一步要求“管理端不显示新装饰且保留原外观”；`:64-69` 还要求登录界面只有一份实现。现有侧车 `openspec/specs/frontend--client-entrypoints/test-plan.md:112-134` 已固定“管理端变体不套用员工端下移位置/品牌区域保持紧凑位置”。源码也确认管理端当前复用 `pandora_actions/lib/core/auth/login/shared_login_page.dart:69-77` 的唯一实现，入口位于 `pandora_actions/lib/admin/admin_app.dart:43-45,269-275`。
   - 原因：计划要在管理端登录页实现全新的品牌+表单双栏视觉，却没有修改 `frontend--client-entrypoints` 的要求/场景；同时 `design.md:13` 只说复用控制器、路由、仓储和权限，没有写明登录页应扩展 `SharedLoginPage(variant: admin)` 还是另建页面。后者会违反单一登录实现要求，前者也需要更新该 capability 的测试断言。
   - 修正：把 `frontend--client-entrypoints` 加入 Modified Capabilities，增加 delta 改写 `:71-87`：允许管理端在浅色工业编辑外观下使用品牌+表单双栏，但仍只有一个 `SharedLoginPage`/一套表单逻辑，员工端 classic、cheerful 的布局和装饰不变，管理端不继承员工端品牌留白。design 和 tasks 要明确复用 `SharedLoginPage` 的 admin variant；test-plan 增加共享登录页的管理端双栏、员工端隔离及窄屏/大字用例，并同步 `frontend--client-entrypoints/test-plan.md:112-134`。

3. **Test plan 在多个场景只声明了静态视觉/部分业务断言，THEN 中的可用操作与统计缺口没有写入 Coverage note**

   - 依据：`test-plan.md:27-28` 对“人员及合同”只断言搜索、选择、详情跟随和合同视图的一部分数据，没有对 `specs/frontend--admin-reference-appearance/spec.md:14-16` 的“筛选及允许的操作保持可用”给出可执行断言；`test-plan.md:34-35` 对“组织及部门归档”只覆盖展开部门、打开归档弹窗和单个无权限动作，没有对 `specs/frontend--admin-reference-appearance/spec.md:18-20` 的“既有操作与权限保持可用”给出可执行断言；`test-plan.md:48-49` 对“系统日志及任务历史”只覆盖日志日期筛选和版本选择，没有对 `specs/frontend--admin-reference-appearance/spec.md:26-28` 的日志统计值/口径及任务历史恢复等可用操作给出可执行断言。尤其 `openspec/specs/frontend--admin-task-history/spec.md:26` 的恢复确认/取消/失败恢复是现有业务动作，`tasks.md:23` 的改造任务也未提到它。上述 Coverage note 仅说“静态布局和视觉相似度由十画面截图及用户审核补充”，没有明确哪些业务 THEN 未覆盖。
   - 原因：Anvil 规则要求组合行与 Assertion scope 对 THEN 负责，剩余缺失或部分覆盖必须明确写入 Coverage note；不能用截图或“待建立”掩盖业务操作缺口。这不是说 `[ ]` 映射必须已实现，而是即使按当前计划实现所列测试，人员编辑/离职/重置密码、组织既有操作、系统日志统计值/口径和任务历史恢复等行为仍没有可执行断言，计划也没有披露。
   - 修正：在 `test-plan.md:27-28,34-35,48-49` 增加具体现有或新具名测试行，至少覆盖：人员筛选及代表性允许操作（编辑/离职/重置密码中的适用项）、组织既有操作、系统日志统计区域、任务历史恢复确认/取消/失败（引用 `frontend--admin-task-history` 的恢复要求）。若本轮不覆盖，逐条在对应 Coverage note 写“未覆盖：<操作>；由哪些现有测试承接或仍为缺口”，不能只写截图补充。不要把这些新增行标为已通过，继续使用 `[ ]`。

### Non-blocking

1. **响应式宽度和字号边界尚未落成可执行矩阵**

   - 依据：`test-plan.md:3` 只写“窄屏、放大字体和深色检查内容可读与操作可达”，没有给出宽度档位或字号倍率；`tasks.md:6` 只要求测量 1600×1000 并核对 1600×900。现有主规格和侧车还有 `frontend--admin-home` 的 1284/960/800 宽、`frontend--admin-shell/spec.md:227` 的 1600/800 宽及大字、`frontend--admin-reference-appearance/test-plan.md:55-73` 的 1600×900/800×600 响应式用例。
   - 修正建议：在 test plan 和 tasks 1.2/5.1 明确一套矩阵，例如 1600×1000、1600×900、1366×768、1024×768、960 窄栏、800×600，字号 1.0/1.3/1.5，浅色和深色；把既有 1600×900、800×600 响应式测试列为需重跑的现有检查，并说明新增登录双栏、侧栏收窄和表格在这些边界下的预期。

2. **PR133 的 `/customer-import` 重叠与新导入区域样式策略没有进入前置核对**

   - 依据：`design.md:19` 只列“组织 API 修复及 Web 加载优化”，`tasks.md:5` 的前置核对也只提这两项，没有提 PR133。PR133 已合入最新 dev（merge `03737f5c`），其计划工件现位于本仓库 `openspec/changes/move-customer-excel-import-to-web/`：`proposal.md:9` 与 `design.md:26,28,32` 规划 `/customer-import` 导航、工作区页面和依赖，`specs/frontend--admin-shell/spec.md:5-12` 增加导航入口，`specs/frontend--admin-customer-import/spec.md:68` 固定 4 logical px、字号 14、固定表头和匹配行浅绿。PR133 的页面实现仍为 future；但本计划仍未把它纳入重叠与样式继承核对。
   - 修正建议：把 PR133（已合入最新 dev、实现 future）和未来 `/customer-import` 页面加入 design 风险与 tasks 1.1 的重叠检查；明确新导入页作为管理端工作区页面只消费本 change 的同一工业浅色主题、共享按钮/字段/表格组件，不复制页面级色板或另建主题，同时保留 PR133 已定的 4px/14、固定表头、匹配行语义色。现在不要求实施该页面，也不要求把它加入十张截图；在 PR136 实施前置/合入后做一次样式继承和组件边界核对，并以上述本地 PR133 工件作为核对依据。

3. **现有 28 控件高度和对比度约束没有在新视觉的验收断言中明确保留**

   - 依据：`frontend--admin-shell/spec.md:216` 要求全 Web 操作控件常规视觉高度不超过约 29.3（实施目标 28），图标按钮命中 44/48；`standard--frontend-visual-style/spec.md:326` 要求正文/说明至少 4.5:1、操作图形与焦点至少 3:1。新测试计划 `test-plan.md:203-206` 对“管理端浅色外观”只写“控件状态和文字可辨认”，没有高度或数值对比度断言；design 的“矩形主按钮/局部主题”也未说明与这两条既有约束的关系。
   - 修正建议：在 design/test plan 明确工业编辑外观仍受上述既有约束，主按钮矩形外形不等于放大控件；在 `管理端浅色外观` 的 Assertion scope 增加 28/44–48 或映射现有 `admin_shell_layout_test`/`app_theme_test` 的对比度检查，避免新配色或矩形按钮引入回归。

4. **`管理端参考图视觉` 新要求未说明面包屑是否保留，原主规格明确包含面包屑**

   - 依据：`openspec/specs/frontend--admin-reference-appearance/spec.md:9` 原有要求包含“面包屑与页面标题”；本 change 的 `specs/frontend--admin-reference-appearance/spec.md:4` 用新要求整体替换时只保留暖白、黑色标题、细分隔线、灰绿/锈红、紧凑表格和品牌侧栏，没有提面包屑；design、tasks 和 test plan 也没有面包屑的保留或移除说明。
   - 修正建议：若面包屑属于要保留的现有导航行为，在 design/tasks 明确保留并加入对应场景/截图检查；若有意移除，必须在 delta 中把它作为明确的行为变更说明，并说明替代的层级导航方式，不能静默删除原主规格已有的导航元素。这里不是要求保留旧蓝色外观。

## Verdict

VERDICT: REVISE
