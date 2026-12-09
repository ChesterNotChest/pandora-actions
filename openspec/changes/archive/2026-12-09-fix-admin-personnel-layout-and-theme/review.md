# Plan Review

## Review Record

- Change: fix-admin-personnel-layout-and-theme
- Reviewer: 独立全新上下文审查者（DeepSeek Harness / deepseek-flash），未参与本计划作者工作；按当前工作区实际内容独立复审，未以作者说明替代阅读。
- Access: read-only; this file is the only write.
- Reviewed plan: proposal.md, specs/backend--employee-contract/spec.md, specs/frontend--admin-personnel/spec.md, specs/frontend--admin-home/spec.md, specs/frontend--admin-shell/spec.md, design.md, test-plan.md。
- Read-only context: `PaperButton`/`PaperTextField`/`PaperDateField`/`PaperDropdownField`/`PaperIconButton` 的实际尺寸与可访问性 API；`PaperDensityScope` 计划位置；`AdminHomeView`、`JournalWallCard`、`JournalWallGrid`、`AdminHomeController`、`AdminHomePage`；`AdminNavRail`/`AdminSessionFooter`；主规格 `frontend--admin-home`/`frontend--admin-shell`。只核对可行性，不判断实现完成度。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope. Adjacent `fix-admin-task-history-response` is not reviewed; new home test mappings are checked for feasibility only and not executed.
- Re-check of prior findings: B1 全 Web 范围、B2 `PaperIconButton` 视觉/命中分离、B3 只禁纵向 `Expanded` 与登出 `expand: true`、B4 日格/标签行高、N1 `AsyncRegion` 最小高度均已按实际内容核对闭环。
- Content check: 合同提醒 5 个场景与人员/合同布局既有场景保留；home 旧“首页绿墙内容填充卡片”已由 `REMOVED Requirements` 替换，旧放大尺寸由紧凑要求替换；八个月窗口、删除统计范围和范围校验保留一致。
- Cross-change check: A（eda68f3b）已提交且未改；C 不修改 `standard--frontend-visual-style`，home/shell/人员/合同 delta 与 A 不冲突。`PaperDensityScope` 位于 `core/ui`，不要求 core 反向 import admin。

## Findings

### Blocking

None.

### Non-blocking

None.

## Verdict

VERDICT: APPROVE

## PR #127 实施走审（2026-12-07）

- 审查者：Codex 主代理。前面的 APPROVE 是原计划审查结论，本节为实现审查。
- 实现基线：最新 `c6a4120e`，包括撤回附件上传专项要求及恢复共用错误提示。对照 dev `736b89a8`，审查共享控件与明暗外壳、首页八个月窗口、人员及合同、组织入口、审计快照和任务历史。
- 历史整理：原 64 个独有提交归为 5 类，产品文件树与原 `ffb887e5` 一致；后续 `c6a4120e` 纳入相应分类。保留 moyi 的作者、提交者、原时间和源提交说明，不添加其他作者标签。旧 `moyi-fix-C-Web` 已删除，保留 PR #127 及 `codex/admin-layout-review`。

### [P2] 人员状态列仍会在放大文字时溢出

- 输入：真实管理外壳与人员页，1366×768、1.3 倍字号。最新附件调整同步后，定向重跑仍出现 `A RenderFlex overflowed by 4.3 pixels on the right`。
- 关联实现：`personnel_list_view.dart:491` 的状态列和 `:497` 新增合同提醒列共同分配行宽；状态标签内 `personnel_status_chip.dart:39` 的图标与完整文字 Row 仅获 71 逻辑像素，内容超出右边界。
- 规格依据：`responsive-admin-web/design.md` 要求常见窗口及放大文字下保留可读内容；该 change 的任务 2.2 要核对主要页面溢出。按 `frontend--admin-shell` 的“缩放与短窗口”和人员页窄屏要求，使用列宽分配、可换行状态标签或局部滚动解决；保留状态图标、完整文字和语义，不靠缩字、裁切或移除布局异常断言通过。
- 复现定位：`test/admin/ui_audit/web_final_audit_render_test.dart`，`人员页 1366x768-scale-1.3：工具行对齐、标签与值不粘连`。日志：`.cache/pr127-latest-personnel-recheck.log`；仅在隔离测试副本增加错误输出后定位到上述 Row，日志 `.cache/pr127-overflow-renderer.log`，产品源码未改。

### [P2] 新规格变更尚未对齐已有回归测试

- 审计页面、脱敏及响应式测试仍查找 `数据迁移（SYSTEM）`、`目标：人员 #42`、含数据库 ID 的关联标签；当前审计规格要求中文职位、目标/关联类型不展示数据库标识。按 `frontend--admin-operation-audit` 的“系统日志列表显示结果并提供安全详情”更新期望，并保留目标类型、关联类型、详情打开及脱敏断言。
- `test/admin/shell/admin_shell_layout_test.dart:73` 仍要求窄窗口常驻 `AdminNavRail`，与新 `frontend--admin-shell` 的“窄窗口导航”冲突。改为验证抽屉可展开、文字导航完整、选择后关闭，以及退出和明暗切换可达。
- `web_final_audit_render_test.dart:186` 仍把人员搜索框固定在旧工作区左边距 `contentLeft + 4`，而新人员规格明确搜索位于左侧统一卡片内。按卡片内边距和表头/内容对齐检查，保留独立的溢出与可达性断言。
- 上述旧断言涉及 13 个失败用例；它们与上一项真实溢出分开处理。最新合同附件修正沿用共用错误提示，不恢复已撤回的专项要求。

### 验证记录及结论

- 完整管理端、共享控件、登录及合同 API 定向运行：1194 项通过、15 项失败。其中 1 项是执行副本最初未带后端动作枚举源码；补齐同一提交源码后，合同工作区及审计分页共 20 项重跑通过。余下为上述 13 项旧期望和 1 项真实布局溢出。
- 最新人员尺寸组合定向重跑：4 项通过、1 项失败，失败即上述状态标签溢出。未改产品代码、未取消失败检查。
- 后端合同分类及日期测试：6 项中 5 项通过、1 项 MySQL 条件测试跳过，无失败；未为本轮开启 SQL 或 Jenkins。日志：`.cache/pr127-contract-unit-tests.log`。
- 当前实现审查结论为 REQUEST_CHANGES。修正以上两项并重跑对应回归后复审，再决定 LGTM 和合入 dev。

### 逆归档与修正约束（2026-12-09）

- 原审查意见及其验证记录完整保留，结论保持 `CHANGES_REQUESTED`。原记录对应其中注明的审查提交；最新分支提交的修正效果仍须复审，本次未重跑测试或认定问题已修复。
- 将 `fix-admin-personnel-layout-and-theme` 与 `responsive-admin-web` 从 archive 恢复为 active，保留已有实现和已同步的主规格，不回滚产品代码。
- 按原审查意见恢复未勾选：`fix-admin-personnel-layout-and-theme/tasks.md` 的 1.3；`responsive-admin-web/tasks.md` 的 1.1、2.2、3.1、3.3。其余已完成项保持。
- 后续按原意见核对人员状态列放大溢出，以及审计、窄窗口导航和人员搜索布局的旧回归断言，修正后运行对应回归，再复审是否 LGTM。保留完整内容、可达性、脱敏和布局异常断言，不以缩字、裁切、删除断言通过检查。
- **LGTM前不要归档SPEC；修正过程禁止过度工程，防御性工程且spec未要求则视为未达要求。**
- 本补充直接编辑原 review，不另开审查或评论；仓库中的完整审查记录位于 `openspec/changes/fix-admin-personnel-layout-and-theme/review.md`。

## 修正记录（2026-12-09）

- 实现基线：dev `817c9575` 之上，「- FIX 修复人员状态标签放大字号溢出并对齐搜索与表头断言」「- TEST 对齐系统日志与窄窗口导航断言到现行规格」两个提交。
- 人员状态列放大溢出：`PersonnelStatusChip` 的图标与文字改为可伸缩文字，列宽被大字压到放不下「已离职」时换行，保留状态图标、完整文字与语义，不缩字、不裁切。复现用例 `web_final_audit_render_test.dart`「人员页 1366x768-scale-1.3」由 `A RenderFlex overflowed by 4.3 pixels on the right` 转为通过，1024/1366 × 1.0/1.3 四组均通过。
- 人员搜索位置：原断言把搜索框固定在旧工作区边距 `contentLeft + 4`；改为断言搜索位于左侧统一卡片的内边距之内，且与表头内容列同一起点（实测 `header.left + 4`），并保留右侧不越界断言。窄屏原来的「姓名/电话号码」精确查找改为在表头内断言姓名列、电话列与 `AdminOverflowText` 完整原文，不依赖已改动的标题文字。
- 系统日志旧期望：操作者按「姓名（系统）」显示而非内部码 `SYSTEM`；目标与关联只显示中文类型名并去掉 `#id`，同时新增「不得出现内部类型码或数据库标识」的负向断言；失败详情只显示安全失败原因，不再出现 `VALIDATION_FAILED`。触发标记列用例改用目标类型（人员 / 客户关联人员）制造长度差异，保留列对齐与不溢出断言。
- 窄窗口导航：按 `frontend--admin-shell`「窄窗口导航」改成展开式完整导航，覆盖 720、800、1024、1440 宽度与 1.3/1.6 字级，检查文字标签齐全、登出与明暗切换可达、选择页面后窄窗口收起导航且工作区宽度释放；对应 test-plan 映射与断言范围已同步。
- 回归执行：`flutter test test/admin` 926 项通过；`test/core test/shared test/api_admin` 594 项通过；审计与外壳、合同提醒/人员/登录（97 项）、响应式页面（39 项）、任务历史与字号基准（34 项）定向用例均通过。未删除、跳过或改写断言来达成通过。
- 按原意见恢复的未勾选项（`fix-admin-personnel-layout-and-theme` 1.3，`responsive-admin-web` 1.1/2.2/3.1/3.3）已据上述执行结果重新勾选；弹窗圆角属视觉项，按 3.5 的用户手测口径不新增 spec 未要求的防御性断言。
- 仍未归档 SPEC，结论仍待复审；复审通过后再决定 LGTM 与合入 dev。


## PR #128 实施复审（2026-12-09）

- 审查者：Codex 主代理。审查提交 `b39098738dd7ad43bdfd72b18862f379cd8eba19`，对应 `codex/admin-layout-review` 与 PR #128 的同一实现；保留上文原审查与修正记录。
- 原问题一已修正：人员状态标签将文字放入 `Flexible`，在受限列宽内自然换行；列表仍保留图标、完整状态文字、原字号与最小行高，没有以裁切或隐藏内容消除溢出。
- 原问题二已修正：审计按现行主规格显示中文操作者职位、目标及关联类型，详情保留安全失败原因；对应断言保留详情、脱敏与布局检查，并增加内部码及数据库标识不外露的检查。窄窗口导航改为检查展开完整导航、登出及明暗切换可达、选择后收起；人员搜索按左侧卡片及表头列对齐，不再要求旧工作区边距。
- 对照最新四个修正提交逐项检查产品及回归断言变动，未发现新增阻塞问题。主线同步保留单管理员准入、密码重试与首页不显示 ID 的既有行为；新回归断言没有恢复旧行为。
- 既有定向执行记录：审计页面、审计脱敏、审计响应布局、管理外壳及真实页面渲染共 68 项通过，日志 `.cache/pr128-review-targeted.log`。本次继续处理树与 PR 恢复时没有再发起测试。
- 结论：**LGTM / VERDICT: APPROVE**。用户随后明确授权 LGTM 后归档并合入 dev；按该授权收尾。

### 主线对接与归档收尾

- 将本 change 旧“非管理员也可见”场景及其任务、映射对齐主线已确认的“已准入用户可见并可用”，主题用例改用在职管理员夹具；保留原有明暗切换、导航、草稿及布局断言，不改变产品准入逻辑。
- 两份 change 的主规格已同步；本次归档保留当前主规格和 CodeArts 原内容，修正一项主题场景映射，归档后通过 PR #128 合入 dev。
