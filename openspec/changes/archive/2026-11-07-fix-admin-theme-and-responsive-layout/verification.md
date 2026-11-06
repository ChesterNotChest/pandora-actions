# 管理端主题与响应式布局复核（1.2 / 2.1 / 2.2 / 2.3 / 3.1）

> 转换说明（2026-11-06）：本文件保留转换前 `review.md` 的验证报告原文。`review.md` 已留作独立 plan review，作者未签名。原文中“tasks.md 保持原样”是当时记录；当前 tasks 状态以 `tasks.md` 为准。

> 本文件是本轮验证结论与可复核证据索引，不等同于任务勾选。按父代理要求，
> `tasks.md` 保持原样，未归档、未提交、未推送。

## 结论摘要

- **1.2 主题对比**：通过。浅色外壳保持参考图取色；深色导航、选中态、账户区、
  工作区渐变均改由深色主题角色推导。`admin_shell_theme_test.dart` 6 项通过；
  显式深浅色与跟随系统 `prefers-color-scheme` 的 1600×900 截图均通过。
- **2.1 系统日志布局**：通过。1600×900 浅/深色七字段同一行；1366×768 两行重排且
  “每页条数”不再被截断（本轮修复）；1024×768、1.3 字号与 200% 缩放均有滚动路径。
- **2.2 人员 / 组织 / 目标布局**：通过。修复了组织详情动作区与内容各占一半高度、
  导致成员/团队被压缩的问题（部门与团队详情同源；团队详情新增回归）；1600×900
  三条成员与两条团队直接可见，1024×768 可滚动到达。
  200% 缩放下组织页改为树面板随内容展开、外层页面统一滚动，详情与动作已可在真实
  浏览器中滚到（本轮新增回归与浏览器断言）。目标页 1600×900 十条配置 + 底部保存、
  目标池十行 + 末尾标识可见；1366/1024 可滚动。
- **2.3 真实浏览器基线**：**通过（布局/可达性维度）**。已在真实 Chrome 100%、
  1600×900、深浅色下对照六页；1366×768、1024×768、1.3 字号、200% 缩放
  （800×450@2x 输出 1600×900）均有截图。200% 组织页滚轮路径已修复并用真实浏览器
  断言验证。真实 API 数据未接线是独立环境限制，见“限制与未决”，不影响本次
  布局/可达性结论。
- **3.1 整体验证**：通过。`flutter test --no-pub test/admin` **772 项全部通过**；
  `openspec validate --strict` 通过；改动文件 `dart analyze` 无问题；
  六个 generated 文件与开工前 SHA-256 完全一致。

## 本轮实际修复

### 1. 组织详情动作区与内容争抢高度

文件：`pandora_actions/lib/admin/features/organization/widgets/organization_detail_panel.dart`

- 修复前：部门详情的动作区被 `Flexible(flex: 1)` 包住，与 `Expanded` 滚动区按 flex
  各分剩余高度的一半。1600×900 下动作按钮悬在卡片中部，成员/团队列表被压到半张卡片；
  1024×768 下详情首屏只剩蓝色标题与动作按钮，成员列表不可见。
- 修复：动作区改为按内容高度参与布局（`mainAxisSize: MainAxisSize.min`，不再使用
  `Flexible`），滚动区取得余下全部高度，动作区固定在卡片底部。
- 回归：`test/admin/organization/admin_organization_responsive_test.dart` 新增
  1600×900 动作区贴近底部/成员直接可见断言，以及 1024×768 成员滚动可达断言。
  团队详情存在同一 `Flexible` 模式，一并改为内容高度动作区，并新增团队详情回归
  （2 名成员直接可见、动作贴底）；真实浏览器浅/深色团队详情截图同步补入。

### 2. 1366 宽系统日志“每页条数”被截断

文件：`pandora_actions/lib/admin/features/audit/widgets/audit_filter_bar.dart`

- 修复前：七字段同行的最小宽度把页大小字段压到 65；1366×768 实际浏览器中标签显示为
  “每页…”且下拉箭头被切。1600×900 下正常，属于中间窗口档位缺陷。
- 修复：页大小最小宽度提高到 96。1600×900 仍保持七字段同一行；1366×768 自动换行为
  5+2 行，“每页条数”完整显示，不再裁切。
- 回归：`test/admin/audit/admin_audit_responsive_layout_test.dart` 新增
  `1366ReferenceWidthKeepsPageSizeLabelReadable`，断言字段宽度 >= 90 且标签存在。

### 3. 200% 缩放下组织树吞掉滚轮、详情不可达

文件：
- `pandora_actions/lib/admin/features/organization/widgets/organization_tree_panel.dart`
- `pandora_actions/lib/admin/features/organization/widgets/organization_workspace.dart`

- 修复前：800×450@2x（200% 缩放）下组织页进入固矮堆叠模式，树面板固定 300 高且内部
  `ListView` 可滚动。滚轮落在树上只滚树，外层 `SingleChildScrollView` 收不到事件，
  详情区（动作与成员）无法通过滚轮到达。
- 修复：固矮堆叠模式给树面板传 `internallyScrollable: false`，树列表改用普通
  `Column` 随内容展开，不再创建内层 Scrollable；外层页面统一接管滚轮，详情保留
  原有固定高度、区内滚动与底部动作。并排/1:1 等其它布局仍保留树内滚动，设计不变。
- 回归：`admin_organization_responsive_test.dart` 新增
  `800×600、100%：在组织树列表上滚动会带动整页到详情`，断言拖动起点落在树列表上、
  外层滚动 offset > 0、详情动作可见，并用 `ensureVisible` 证明成员行可达。
- 真实浏览器：`evidence/org-scroll-verification.json` 断言同一页面在 200% 缩放下
  滚轮落在树区域后，`删除部门` 从 y=1012 移到 y=712（详情进入视口），继续在详情区
  滚动后移到 y=337；`添加部门成员` 最终移到 y=300，两者均在 800×450 视口内；截图见
  [tree-scrolled](evidence/light-organization-zoom200-800x450-tree-scrolled.png)
  与 [detail-scrolled](evidence/light-organization-zoom200-800x450-detail-scrolled.png)。
  成员行由 widget 回归 `ensureVisible` 覆盖；浏览器语义树中同名成员文本同时出现在
  组织树和详情，不能用同名文本单独冒充详情成员证据。

## 可复核证据

全部证据在本目录 `evidence/`：

- `browser-report.json`：45 个 case 的原始 viewport、dpr、截图路径、AX 摘要。
- `browser-summary.json`：自动核对结果（全部 case 的 viewport 匹配、PNG 像素匹配、
  语义开启、无页面错误）。
- [org-scroll-verification.json](evidence/org-scroll-verification.json)：200% 组织页
  真实滚轮断言（修复后 `pass: true`）。
- `browser-console.log`：45 条 Flutter debug 注入日志，无 error/warn。
- `browser-errors.log`：空（仅换行），无 pageerror。
- 45 张 PNG：Chrome 实渲染，命名即场景。

### 1600×900、100%、浅色（基线）

| 页面 | 证据 | 复核点 |
|---|---|---|
| 首页 | [light-home](evidence/light-home-1600x900.png) | 四指标卡、绿墙、账户区、重新读取 |
| 人员管理 | [light-personnel](evidence/light-personnel-1600x900.png) | 宽屏表格、五条记录、状态与查看 |
| 组织架构 | [light-organization](evidence/light-organization-1600x900.png) | 并排主从、3 成员 + 2 团队直接可见、动作在底部 |
| 组织团队详情 | [light-organization-team](evidence/light-organization-team-1600x900.png) | 团队成员 2 人直接可见、动作贴底 |
| 目标管理 | [light-goals](evidence/light-goals-1600x900.png) | 十条配置 + 撤销/保存同屏、目标池十行 + 末尾标识 |
| 已归档目标 | [light-archive](evidence/light-archive-1600x900.png) | 四行、创建者/时间列、刷新入口 |
| 系统日志 | [light-audit](evidence/light-audit-1600x900.png) | 七个筛选字段同一行、列表与详情入口 |

### 1600×900、100%、深色

[首页](evidence/dark-home-1600x900.png) ·
[人员](evidence/dark-personnel-1600x900.png) ·
[组织](evidence/dark-organization-1600x900.png) ·
[组织团队详情](evidence/dark-organization-team-1600x900.png) ·
[目标](evidence/dark-goals-1600x900.png) ·
[归档](evidence/dark-archive-1600x900.png) ·
[系统日志](evidence/dark-audit-1600x900.png)

### 跟随系统主题（不传 `theme` 参数）

| 系统偏好 | 证据 | 结论 |
|---|---|---|
| `prefers-color-scheme: light` | [system-light-home](evidence/system-light-home-1600x900.png) | 与显式浅色截图逐像素一致 |
| `prefers-color-scheme: dark` | [system-dark-home](evidence/system-dark-home-1600x900.png) | 与显式深色截图逐像素一致 |

### 常用窗口、缩放与滚动

| 场景 | 证据 | 结论 |
|---|---|---|
| 系统日志 1366×768 | [light-audit-1366](evidence/light-audit-1366x768.png)、[滚动后](evidence/light-audit-1366x768-scrolled.png) | 七字段重排 5+2，“每页条数”完整；列表可继续滚动 |
| 系统日志 1024×768 深色 | [dark-audit-1024](evidence/dark-audit-1024x768.png) | 三列筛选、堆叠记录与详情入口 |
| 人员 1024×768 | [light-personnel-1024](evidence/light-personnel-1024x768.png)、[滚动后](evidence/light-personnel-1024x768-scrolled.png) | 卡片列表，页内滚动可读后续人员 |
| 组织 1024×768 | [light-organization-1024](evidence/light-organization-1024x768.png)、[详情区滚动](evidence/light-organization-1024x768-scrolled.png) | 上下主从；详细成员/团队需在详情区滚动到达 |
| 组织 1024×768 树滚动 | [tree-scrolled](evidence/light-organization-1024x768-tree-scrolled.png) | 树内滚动可见更多节点 |
| 目标 1366×768 | [light-goals-1366](evidence/light-goals-1366x768.png)、[左列滚动](evidence/light-goals-1366x768-scrolled.png)、[目标池滚动](evidence/light-goals-1366x768-pool-scrolled.png) | 配置 3–10 行/保存可达；目标池 8–10 行与末尾标识可达 |
| 目标 1024×768 深色 | [dark-goals-1024](evidence/dark-goals-1024x768.png) | 双列卡片、保存按钮可见 |
| 系统日志 200% 缩放 | [顶部](evidence/light-audit-zoom200-800x450.png)、[滚动后](evidence/light-audit-zoom200-800x450-scrolled.png) | 800×450@2x 输出 1600×900；筛选/列表通过滚动可达 |
| 人员 200% 缩放 | [顶部](evidence/light-personnel-zoom200-800x450.png)、[滚动后](evidence/light-personnel-zoom200-800x450-scrolled.png)、[侧栏滚动](evidence/light-personnel-zoom200-800x450-nav-scrolled.png) | 人员卡片与完整侧栏导航均可达 |
| 组织 200% 缩放 | [顶部](evidence/light-organization-zoom200-800x450.png)、[树上滚轮](evidence/light-organization-zoom200-800x450-tree-scrolled.png)、[详情滚动](evidence/light-organization-zoom200-800x450-detail-scrolled.png)、[成员区滚动后](evidence/light-organization-zoom200-800x450-members-scrolled.png)、[整页滚动](evidence/light-organization-zoom200-800x450-scrolled.png)、[边缘滚动](evidence/light-organization-zoom200-800x450-margin-scrolled.png) | 滚轮在树区域带动整页；详情动作可见（浏览器断言）；成员由 widget 回归 `ensureVisible` 覆盖 |
| 目标 200% 缩放 | [顶部](evidence/light-goals-zoom200-800x450-top.png)、[滚动后](evidence/light-goals-zoom200-800x450.png) | 配置行与保存按钮通过页面滚动可达 |
| 人员 800×600 字号 2.0 | [列表](evidence/light-personnel-800x600-text200.png)、[侧栏滚动](evidence/light-personnel-800x600-text200-nav-scrolled.png) | 大字体重排；侧栏导航可滚动到目标管理/系统日志 |
| 系统日志 1024×768 字号 1.3 | [text130](evidence/light-audit-1024x768-text130.png) | 两列筛选、堆叠记录，无布局异常 |
| 1600×900 键盘焦点 | [keyboard-focus](evidence/light-home-1600x900-keyboard-focus.png) | 4 次 Tab 后焦点落在“组织架构”，可见焦点底色 |

## 测试与校验结果（原始输出）

| 检查 | 命令 | 结果 |
|---|---|---|
| 管理端全量回归 | `flutter test --no-pub --reporter compact test/admin` | **772 项全部通过**，exit 0 |
| 定向布局测试 | `flutter test --no-pub ...`（audit/organization/personnel/goal/goal_archive/shell/theme/routes） | 全部通过；修复后新增 5 项 |
| OpenSpec 严格校验 | `openspec validate fix-admin-theme-and-responsive-layout --strict` | `Change ... is valid` |
| 静态分析 | `dart analyze`（3 个实现 + 2 个测试 + 2 个浏览器夹具） | `No issues found!` |
| 空白检查 | `git diff --check` | 无错误（仅 CRLF 提示） |
| 真实浏览器构建 | `flutter build web --no-pub -t ... --release --base-href=/ --no-web-resources-cdn` | 构建成功 |
| 浏览器完整性 | `node summarize.mjs` | 45/45 viewport 匹配；45/45 PNG 像素匹配；45/45 语义开启；0 pageerror |
| 200% 组织滚轮 | `node verify-org-scroll.mjs` | `pass: true`；删除部门 1012→712→337、添加部门成员→300，最终均在视口内 |

浏览器 case 的物理像素校验示例：`light-audit-zoom200-800x450` 的逻辑 viewport 为
800×450、dpr=2，截图实际为 1600×900；规则对全部 45 个 case 通过。

> 仓库中没有单独保存的“用户参考图”文件；本轮的 1600×900 基线按
> `frontend--admin-reference-appearance` 的布局约束（七字段同行、十条配置 + 底部操作、
> 两栏/表格层级）核对生产页面实际截图，未做对参考图的像素级 diff。历史
> `.cache/ui-audit/` 截图是此前测试产物，不作为用户基线。

## 并行实现审计（3.1 的一部分）

- `9b969cd1`：管理端深浅主题、外壳、导航、系统页清退与响应式布局的实现提交。
- `8b1882f3`：并行目标页布局提交（十条配置压缩、1024/2x 堆叠、归档页滚动）。
  本轮已用 1600×900 与 1366/1024 截图复核其目标页结果；未发现需要修改的冲突。
- 工作树中出现的 `pandora_actions/test/core/ui/header_visual_audit_test.dart` 修改
  属于并行首页通知工作流，本轮**未改动**；其余预存 dirty 文件（openspec 配置、
  其它变更文档与六个 generated 文件）也未触碰。
- 目标池“没有更多了”在 1366/1024 下由固定 footer 提前显示，但 8–10 行仍可通过
  目标池内滚动到达（见 pool-scrolled 证据）。这是非阻塞 UX 观察，本轮未改。

## 限制与未决（不隐藏）

1. **没有真实 API 数据**：本机 Docker 守护进程未运行，MySQL/Redis 未启动，后端认证
   模块也未接线；浏览器证据使用 `test/admin/ui_audit/browser_visual_fixtures.dart`
   的只读夹具。生产 Widget、路由、外壳与中文字体均为真实实现，但“真实数据与授权”
   仍需在后端环境补验。
2. **Web AX 树未暴露左侧导航**：真实 Chrome 的 AX 树包含页面内容与操作按钮，但
   `管理端导航`/`人员管理`/`系统日志` 等导航语义未出现在浏览器 AX 树中；Flutter
   widget 测试 `admin_nav_test.dart` 已覆盖导航语义名称与说明，键盘焦点遍历也可见
   （keyboard-focus 截图）。本轮不把 Web AX 导航缺失当作已修复项，也不宣称完整的
   读屏器合规。
3. **非阻塞观察**：目标池“没有更多了”固定 footer 在 1366/1024 未滚到底时已经可见；
   数据行并未丢失，滚动可到末尾。若后续要求“末尾标识只在末尾出现”，需另开设计/任务。

> 200% 组织页滚轮问题已修复，并保留 `org-scroll-verification.json` 与多张滚动截图；
> 不再作为未决限制。

## 生成文件与边界核对

开工与收尾 SHA-256 一致（六个文件均未被 `pub get` 覆盖）：

| 文件 | SHA-256 |
|---|---|
| linux generated_plugin_registrant.cc | `2D820FF616E2228F699316FA2329D173DDBE6B98BBD7FACA780DAF329E4EFACB` |
| linux generated_plugin_registrant.h | `00F93BB5B1FAEFDEDE8F6065DF327522900FB0B8EFEE86BACF424FD947ED14BB` |
| linux generated_plugins.cmake | `9B0A3121CEAB17166A6BDD0BF114DC7478C95B0C99E50C19D3257F89F36BAFDB` |
| windows generated_plugin_registrant.cc | `384B2836E0F01867036CC70A4C622775FAD3DDA23CF6C9093EB5C9FDF793CC09` |
| windows generated_plugin_registrant.h | `DBC11635D7B1BA1887ADF40DF5B83D634E9C3AB0BEE34510C71528BB4D73602A` |
| windows generated_plugins.cmake | `01CB8FE76E1560C04F199B09893EDF70F89D65D5C29784DDC00796142806627A` |

- 没有执行 `flutter pub get`；`flutter test` 与 `flutter build web` 均带 `--no-pub`。
- 没有归档、提交、推送。
- 本轮未修改 `tasks.md`。交付时工作树中的 `tasks.md` 与 `archive-review.md` 已由并行
  审核会话写入（1.1/1.2/2.1/2.2/3.1 勾选、2.3 未勾选）；其中 2.3 的“未闭合/
  详情只到动作区”判断早于本轮 200% 修复，最新证据以本文件、
  `evidence/org-scroll-verification.json` 与 45-case 报告为准，交由父代理重新审核。

## 复现

```powershell
# 1) Flutter 回归（不触发 pub get）
cd pandora_actions
flutter test --no-pub --reporter compact test/admin

# 2) 构建仅测试用的真实浏览器入口
flutter build web --no-pub -t test/admin/ui_audit/browser_visual_harness.dart `
  --release --base-href=/ --no-web-resources-cdn --output=build/admin_visual

# 3) 用本地静态服务器 + Chrome 打开，例如：
#    http://127.0.0.1:8099/?route=%2Faudit&theme=dark
#    本地截图脚本与报告在会话 .cache/admin-visual/（非仓库交付物），
#    45 个 case 的原始指标已固化在 evidence/browser-report.json。
#    200% 组织滚轮断言在 evidence/org-scroll-verification.json。
```
