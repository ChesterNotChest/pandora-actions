# 归档核验 — fix-admin-theme-and-responsive-layout

> 转换后说明（2026-11-06）：本文件是转换前的归档核验记录，保留当时的 spec-driven 核验结论；change 已转 anvil，2.3 的布局/可达性已由并行会话补验。当前以 `verification.md`、`test-plan.md`、`.openspec.yaml` 为准，本文件不再作为归档结论。

- 日期：2026-11-06
- 基线：工作树 `E:\AI\pandora-actions\.cache\d2-home-labels`，分支 `fix/home-notification-header`，tip `06b625e`（读取自 `.git/worktrees/d2-home-labels/HEAD` 与 `.git/refs/heads/fix/home-notification-header`）。工作树根目录的 `.git` 文件缺失，无法执行 git 命令；`review.md` 记录 change 文档未提交，本会话无法用 git 核实。实现提交 `9b969cd1` 与并行目标布局 `8b1882f3` 已在该分支历史中，详见 `.git/logs/refs/heads/fix/home-notification-header`。
- Schema：change 声明 `spec-driven`；`openspec/config.yaml` 默认 `anvil`。本核验不伪造 anvil 的 `review.md`，也不改 schema。
- 范围：只核对该 change 的任务、实现、验证证据与归档前置；未改代码、主规格；未归档、未提交、未推送；独立 plan review 按用户安排另行进行。
- 会话限制：PowerShell 在启动前被 Windows 文件权限阻塞（`SetNamedSecurityInfoW failed (Win32 5): grantWrite(...)`），`git fetch`、`openspec validate`、`flutter test` 均无法执行；本核验的执行结论来自现有文件与 `review.md` 记录，不声称本轮重跑。

## 核验结论

| 维度 | 结论 |
|---|---|
| 任务 | 5/6；1.1、1.2、2.1、2.2、3.1 有代码/测试/记录支撑；2.3 未闭合 |
| 实现 | 系统信息清退、深浅色外壳、系统日志筛选、组织详情动作区均能在代码中找到对应实现；2.3 的组织页 200% 详情可达性未被证据证明 |
| 证据 | 1600×900 基线、1366/1024、深浅色截图可复核；原始 42-case `browser-report.json`/`browser-console.log` 未保留，summary 与当前 PNG 至少有 1 处字节不一致 |
| 主规格 | 4 个 capability 均未同步；`frontend--admin-system` 移除最后两条要求后应退役，不能 `--skip-specs` |
| 独立 plan review | 缺失；现有 `review.md` 是实现验证记录，不是独立 plan review |
| 归档 | 尚不可执行 |

## 任务收口

| 任务 | 勾选 | 核验依据 |
|---|---|---|
| 1.1 删除系统信息页面、导航与路由 | `[x]` | `admin_routes.dart` 无 `/system`；`admin_page_bindings.dart` 无 system 绑定；`admin_nav.dart` 无“系统信息”；`admin_routes_test.dart::系统信息旧地址不再提供页面，系统日志仍保留`；`admin_nav_test.dart::systemGroupContainsOnlySystemLog` |
| 1.2 修复深浅色外壳对比 | `[x]` | `admin_shell_theme_test.dart` 6 项；`admin_nav_rail.dart`/`admin_work_area.dart` 按 `Brightness` 选择语义色；1600×900 浅/深色六页截图；`system-light`/`system-dark` 与显式主题截图像素一致 |
| 2.1 系统日志布局 | `[x]` | `audit_filter_bar.dart` 页大小最小宽度 96；`admin_audit_responsive_layout_test.dart` 的 1600/1366/1024/大字号/极窄用例；1600、1366、1024、1.3 字号与 200% 截图 |
| 2.2 人员/组织/目标布局 | `[x]` | `organization_detail_panel.dart` 动作区改为内容高度；`admin_organization_responsive_test.dart` 新增 1600 部门/团队直接可见、1024 滚动可达断言；人员/目标/归档响应式测试与 1600/1024/2 倍字号截图 |
| 2.3 真实浏览器基线 | `[ ]` | 截图覆盖 1600×900 浅/深色、1366/1024、1.3/2.0 字号与 200% 缩放；但组织页 200% 下详情成员/团队没有已证明的可达路径，且证据使用只读夹具，未连真实 API |
| 3.1 并行审计与整体验证 | `[x]` | `review.md` 记录管理端 771 项回归、`openspec validate --strict`、`dart analyze` 与 `8b1882f3` 并行审计通过；本轮未重跑 |

> 1.2、2.1、2.2、3.1 的勾选依据是 `review.md` 的已执行记录加现有代码/截图，不是本会话重跑结果。2.3 仍为未完成，不把“已检查”等同于“已通过”。

## 实现核对

- 系统信息清退：`lib/admin/shell/admin_routes.dart` 的 `businessPaths` 只剩首页、人员、组织、目标、归档目标、系统日志；`AdminPageBindings.production` 没有 system 构建器；旧 `/system` 未匹配路由，在已准入时进入工作区内的 `NotFoundPage`，系统日志 `/audit` 保留。
- 主题：`admin_shell.dart` 使用 `scheme.surface`；`admin_nav_rail.dart` 在深色下使用 `surfaceContainerLowest`/`primaryContainer`/`onSurfaceVariant`；`admin_work_area.dart` 的深色渐变由深色纸面推导，不再复用浅色三段色。浅色仍保留参考图取色。
- 系统日志：`audit_filter_bar.dart` 将页大小最小宽度从旧值提高到 96；1600 宽七字段同一行，1366 宽重排为 5+2，“每页条数”完整显示；1024/1.3 字号/200% 均有滚动或重排测试。
- 组织详情：`organization_detail_panel.dart` 的部门与团队详情都把动作区改为 `MainAxisSize.min`，滚动区使用 `Expanded`，解决动作区与内容各占一半高度的问题；测试覆盖 1600 直接可见与 1024 滚动可达。
- 未在本会话修改任何实现或测试文件。

## 场景覆盖抽查

| Delta 场景 | 证据 | 备注 |
|---|---|---|
| 管理端导航 / 目标管理入口可达 | `admin_nav_test.dart`、目标页截图 | 通过 |
| 管理端导航 / 不保留任务管理导航 | `admin_nav_test.dart`、`admin_routes_test.dart` | 通过 |
| 管理端导航 / 不扩大操作权限 | 既有 `backend--goal` 与职位权限测试 | 本 change 未改权限；未在本轮重验 |
| 管理端清退系统信息 / 访问旧地址 | `admin_routes_test.dart` 的 `/system` 用例 | 通过 |
| 参考图视觉 / 浏览管理端 | 六页 1600×900 浅/深色截图 | 使用只读夹具，未连真实 API |
| 参考图视觉 / 展开日志 | `admin_audit_detail_test.dart` | 宽屏并排、窄屏堆叠已有测试；未在浏览器证据中单独截图 |
| 参考图视觉 / 查看运行环境 | `admin_routes_test.dart` | 旧地址显示未找到 |
| 主题和尺寸 / 参考桌面尺寸 | `light-goals-1600x900.png`、`light-audit-1600x900.png`、响应式测试 | 十条配置+保存、七字段同行可复核 |
| 主题和尺寸 / 主题或可用空间变化 | `admin_shell_theme_test.dart`、深浅色截图 | 200% 组织详情缺口未闭合 |
| 系统日志入口 / 管理员打开 | `light-audit-1600x900.png`、审计页面测试 | 通过 |
| 系统日志入口 / 非管理员被拒绝 | `admin_audit_page_test.dart` 无权限用例 | 未在本轮重跑 |
| 系统日志入口 / 页面只读 | `admin_audit_page_test.dart` 只读断言 | 未在本轮重跑 |
| 系统日志入口 / 仅 Web 管理端入口 | `admin_nav_test.dart` | 通过 |
| `frontend--admin-system` 两条 REMOVED | 路由、导航、页面绑定与测试 | 实现已移除；主规格待归档同步 |

## 证据包核对

- 目录内有 **44 张 PNG**；`browser-summary.json` 只列 **42 个 case**，多出的两张是 `light-organization-zoom200-800x450-tree-scrolled.png` 与 `...-detail-scrolled.png`。
- `browser-report.json` 只有 **1 个 case**（`light-organization-zoom200-800x450-detail-scrolled`，capturedAt 15:52），不是 `review.md`/`test-plan.md` 所称的 42 个 case；`browser-console.log` 只有 **1 行** debug，不是 42 条注入日志。42-case 的原始 report/console 没有被保留。
- `browser-summary.json` 中 `light-organization-zoom200-800x450-scrolled` 的 `screenshotBytes` 为 `267765`，与未滚动截图相同；当前 PNG 实际为 `261138`。因此 summary 的“42/42 PNG 像素匹配”无法从当前文件复现，至少这一条是陈旧或重复的。
- `browser-report.json` 的单 case 截图 `light-organization-zoom200-800x450-detail-scrolled.png` 为 `272251` 字节，`scrollY=2600`、`scrollAtX=600`、`scrollAtY=360`；截图只显示到组织详情的动作区，未显示成员/团队。它不能作为 200% 缩放详情可达的证明，也不能支持“外层页面滚动完全未触发”的绝对表述。
- `browser-errors.log` 为空白，未发现 pageerror；`browser-console.log` 当前仅有 1 条 debug。视觉抽查（1600×900 首页/系统日志/目标、1366 系统日志、1024、深浅色）与 `review.md` 的描述一致。
- 测试数量（771 项）、主题 6 项、`openspec validate --strict` 与 `dart analyze` 结果均来自 `review.md`，没有保存原始输出；本会话无法重跑。

## Delta 与主规格同步核对

| Capability | Delta 内容 | 主规格当前状态 | 归档同步动作 |
|---|---|---|---|
| `frontend--admin-system` | REMOVED 两条（展示运行时信息、返回首页） | 两条都仍在 `openspec/specs/frontend--admin-system/spec.md` | 同步移除最后两条要求；该 capability 应退役/删除主规格，不能 `--skip-specs` 留下旧页面要求 |
| `frontend--admin-reference-appearance` | MODIFIED「管理端参考图视觉」；ADDED「主题和尺寸变化保持可用」 | 仍是“独立浅色主题/八张参考图”和“查看系统信息”旧场景 | 同步修改并追加新要求；保留未触及的「日志日期筛选保持完整可读」 |
| `frontend--admin-shell` | MODIFIED「管理端导航提供目标管理入口」；ADDED「管理端清退系统信息页面」 | 导航要求缺“系统信息清退不受限制”一句，且没有清退要求 | 同步修改并追加；保留登录、长文本、任务清退等未触及要求 |
| `frontend--admin-operation-audit` | MODIFIED「管理端提供只读系统日志入口」 | 仍写“与‘系统信息’并列” | 同步删除该并列表述；保留热力图、状态、筛选分页等未触及要求 |

- 逐块比对未发现 delta 会覆盖主规格中较新的未触及要求；但主规格尚未写入，归档时必须由具备主规格写权限的会话执行 sync，不能 `--skip-specs`。
- `openspec validate fix-admin-theme-and-responsive-layout --strict` 本会话未能执行；按 delta 结构人工检查，ADDED/MODIFIED/REMOVED 标题与 requirement/scenario 形式完整，仍应以 CLI 结果为准。

## 独立 plan review 状态

- 现有 `review.md` 开头是“管理端主题与响应式布局复核（1.2 / 2.1 / 2.2 / 2.3 / 3.1）”，内容是任务验证结论与证据索引，没有 `Review Record`、Reviewer、Reviewed plan、`VERDICT`，不是独立 plan review。
- 按用户要求，独立 plan review 须另行进行；本文件不冒充该审查，也不据此声称计划已批准。归档前应由 fresh-context reviewer 覆盖 proposal、4 份 delta、design、test-plan、tasks，并给出明确 VERDICT。
- change 声明 `spec-driven`，项目默认 `anvil`；独立 reviewer 应先裁定 schema 口径，不要为凑 anvil 流程伪造 `review.md`。

## 归档前置（未满足）

1. **2.3 未闭合**：组织页 200% 缩放下详情成员/团队缺少已证明的可达路径；真实浏览器证据使用只读夹具，未连真实 API。需要单独的布局修复/验证，不在本会话改代码。
2. **独立 plan review 缺失**：按用户安排另行派发；本会话不出具。
3. **主规格未同步**：归档必须 sync，`frontend--admin-system` 需退役；不要 `--skip-specs`。
4. **用户截图审核未记录**：`AGENTS.md` 要求用户截图审核通过后再提交/归档；change 中没有审核通过的证据。
5. **证据包待修正**：补回 42-case 原始 report/console，或在 `review.md`/`test-plan.md`/summary 中把 42-case 声明改为可复现的范围；修正 `light-organization-zoom200-800x450-scrolled` 的字节不一致；明确 44 张 PNG 中 `tree-scrolled`/`detail-scrolled` 的归属。
6. **CLI 未执行**：`git fetch`、`openspec validate`、`flutter test` 均因 shell 阻塞未运行；恢复 shell 后先执行这些命令。

## 具备 shell 后的收口命令

```powershell
# 工作树当前缺少根目录 .git 文件；先从主仓库恢复/进入可用的 worktree
git fetch --all --prune
git status --short --branch

cd pandora_actions
flutter test --no-pub --reporter compact test/admin
cd ..

openspec validate fix-admin-theme-and-responsive-layout --strict
openspec validate --all --strict

# 以下命令须在 2.3、独立 plan review、用户截图审核、证据修正都完成后执行
# 不要加 --skip-specs：本 change 的主规格尚未同步
openspec archive fix-admin-theme-and-responsive-layout
```

## 执行状态

- 本会话只新增本文件并更新 `tasks.md` 的勾选；未改代码、未改主规格。
- `review.md`/`test-plan.md` 里“`tasks.md` 保持原样”是上一轮实施记录；本轮归档准备已按核验结果更新勾选，2.3 仍保留 `[ ]`。
- 未归档、未提交、未推送；change 仍在活动目录。
- `tasks.md` 现为 5/6 完成，2.3 保留 `[ ]` 与未闭合说明。
