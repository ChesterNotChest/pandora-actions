# Coverage — frontend--admin-system

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner: `frontend--admin-system` DSH（官方 provider=deepseek-official / model=deepseek-flash）
Spec: `openspec/specs/frontend--admin-system/spec.md`
Tasks: `openspec/changes/implement-frontend-specs/tasks.md` §7（7.1 / 7.2）
Contract: `.cache/frontend-implementation/contracts/frontend--admin-system.md`

页面主类：`pandora_actions/lib/admin/pages/admin_system_page.dart`
（`const AdminSystemPage({super.key, this.factsSource, this.onBack})`）
页内实现：`pandora_actions/lib/admin/features/system/`
测试：`pandora_actions/test/admin/system/`

> **第 1 轮（父验收第 1 批修正）**：删除远端运行信息、远端 repository/card、复制完整信息等
> 无规格依据扩展及其专属测试/类型；修正 import 路径与缺失 import；清理 unused 与
> Web JS interop 类型判断；页眉不再把路由字符串当上下文；不制造「未接 API」失败区域。
> **第 2 轮**：父静态验收 6 条（日志 `system-analyze-02.log`）逐文件修复。
> **第 3 轮**：权限放开后本 owner 真实执行 `self_check.py`，analyze `No issues found!`、
> test `+29: All tests passed!`（真实日志路径见 §5）。

---

## 1. 逐 Requirement / Scenario 覆盖

### Requirement: 展示既有运行时信息

> 系统信息页 SHALL 展示运行平台、构建模式和渲染器信息。

| # | Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|---|
| 1.1 | 查看系统信息：进入页面 → 列出运行平台、构建模式和渲染器信息 | `runtime_facts_source_io.dart`（`dart:io Platform.operatingSystem` + 编译期模式常量）、`runtime_facts_source_web.dart`（`@JS('navigator.userAgent')` + `kIsWasm`）、`runtime_facts_source.dart`（端口 + 条件导入）、`system_models.dart`（事实模型 + `RuntimeFactLabels`）、`system_view_model.dart#rows/platformValue/buildModeValue/rendererValue`、`admin_system_page.dart`（`PaperCard` + `_FactRow`） | `admin_system_page_test.dart` ›「列出运行平台、构建模式与渲染器信息」（三个标签 + 三个取值 + 只读一次）；`runtime_facts_source_test.dart` ›「返回真实平台标识…」「构建模式与当前编译期模式一致…」；`system_view_model_test.dart` ›「逐行给出…顺序固定」 | **本 owner 自检通过**（真实日志见 §5 第 3 轮） |
| 1.2 | 同上（渲染器事实的真实性） | 非 Web 置 `null`，页面按 `RuntimeFactLabels.notReported` 呈现；Web 由编译期 `kIsWasm` 判定 | `admin_system_page_test.dart` ›「渲染器未由运行环境报告时如实说明，不写猜测值」；`system_view_model_test.dart` ›「未报告的渲染器如实说明，不写猜测值」「渲染器名称为空白时同样按未报告处理」；`runtime_facts_source_test.dart` ›「非 Web 不报告渲染器时置空，不编造渲染器名称」 | **本 owner 自检通过**（真实日志见 §5 第 3 轮） |

补充的可核对行为：

- 运行平台取值同时给出族名与**原始标识**（`Windows（windows）`），未知标识落到「未知平台」
  但保留原串：`system_view_model_test.dart` ›「运行平台取值同时给出族名与原始标识」
  「无法识别的平台保留原始标识，不伪装成已知平台」；`admin_system_page_test.dart` ›
  「未知平台保留原始标识，不伪装成已知平台」；`runtime_facts_source_test.dart` ›
  「未知标识落到 other，并保留原始字符串供核对」。
- 三个构建模式的真实字面量与说明：`system_view_model_test.dart` ›
  「三个构建模式都如实显示，不统一写成固定值」；`runtime_facts_source_test.dart` ›
  「三个模式各有真实字面量与说明」。
- 真实读数一致性：`runtime_facts_source_test.dart` ›「同一环境重复读取得到一致事实」。

### Requirement: 返回管理端首页

> 系统信息页 SHALL 提供返回管理端首页的入口。

| # | Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|---|
| 2.1 | 返回首页：点击返回按钮 → 返回管理端首页 | 页眉返回动作 `PageHeader(showBack: true, onBack: …)`；正文 `PaperButton(label: '返回首页')`；`_goHome()` 依次走 `onBack` → `GoRouter.maybeOf(context)` 时 `context.go('/')` → `Navigator.maybePop()` | `admin_system_page_test.dart` ›「正文返回入口触发返回动作」「页眉返回动作触发同一个返回动作」「未注入返回动作时回退到外层导航栈，不抛异常」 | **本 owner 自检通过**（真实日志见 §5 第 3 轮） |

`_goHome` 的默认目标是管理端首页 `/`（`context.go('/')`）。页面不自建路由表 —— `/system`
与首页归 `frontend--admin-shell` owner（AGENT-INSTRUCTIONS 第 10 条：应用内路径不手工重复
`/admins` 前缀）。

---

## 2. 适用状态 / 边界 / 实际交互覆盖

本规格只有两条 Requirement，本页是**本机可判定事实的静态呈现 + 一个返回动作**，因此下列
状态**不适用**（不是省略实现，而是没有对应数据源）：

| 状态 / 边界 | 是否适用 | 说明与证据 |
|---|---|---|
| 正常 | 适用 | 三项事实由本地同步读数直接得到，进入即可用：「列出运行平台、构建模式与渲染器信息」 |
| 空 | 不适用 | 本机三项事实不存在空结果；未知取值有明确兜底（未知平台保留原串、渲染器未报告如实说明），不显示空占位 |
| 失败 | 不适用 | 无 IO、无网络：`dart:io Platform` / `navigator.userAgent` / 编译期常量不会产生可恢复的读取失败；不为不可能发生的失败虚构错误态 |
| 加载中 | 不适用 | 同步读数，没有可呈现的加载过程，也不虚构骨架屏（「不虚构无请求的加载过程」） |
| 未连接 / 权限 | 不适用 | 本页不读服务端、无按权限区分的内容；管理端准入归 `frontend--admin-shell`。**不制造未接 API 失败区域** |
| 超时 / 过期响应 / 取消 | 不适用 | 无异步轮次，控制器已删除 |
| 分页 | 不适用 | 无列表，规格无分页要求 |
| 提交 / 保存 | 不适用 | 无写操作，不存在重复提交与草稿 |
| 刷新 | 不适用（且明确不虚构） | 纯本地静态读数，无可重新读取的数据源；不接入 `PullToRefresh`。断言：「不显示页面类型标题，也不提供刷新或远端入口」（`PageHeader.exposesRefreshAction == false`、无 `PullToRefresh`、无「刷新」语义标签） |
| 长文本 | 适用 | 值列 `ReadOnlyText`（不截断、可选中），标签列固定宽度不被长值挤动；窄屏与 1.6 倍文字缩放用例：「窄屏不溢出，长文本完整可读」「文字放大 1.6 倍仍能读全且返回入口可用」 |
| 两主题 | 适用 | 颜色全部经 `AppTheme.colors/text`：「浅色主题…」「深色主题…」 |
| 键盘可达 | 适用 | 页眉返回动作与正文返回按钮均可 Tab 到达并回车触发：「页眉返回动作可通过 Tab 获得焦点并用回车触发」「正文返回按钮可通过 Tab 获得焦点并用回车触发」 |
| 假数据 / 假成功 | 已排除 | 页面无演示值，无第二套生产回退；唯一替身 `FakeRuntimeFactsSource` 位于 `test/admin/system/system_widget_test_support.dart`。断言：「默认读数是真实运行环境，不出现演示或占位数据」（排除「演示」「示例」「mock」「TODO」「维护中」「部署渠道」） |

---

## 3. 与相邻 owner 的对接

| 事项 | 归谁 | 本 owner 的处理 |
|---|---|---|
| `/system` 路由、`/admins/system` 深链、左侧导航 + 右工作区外壳 | `frontend--admin-shell` | 不改其文件；`AdminSystemPage` 保持 `const` 可构造、`factsSource`/`onBack` 可选注入 |
| 页眉、卡片、按钮、图标、只读文本、主题 | `frontend--design-language` | 只引用其冻结签名；本 owner **不改 core**（该 owner 仍在写共享 UI） |
| 管理端准入 / 会话 | `frontend--client-entrypoints` | 本页不使用鉴权 API，不自行判断职位 |
| 后端运行信息 | 无 | 本规格不需要；用户已明确 API 暂缓，本页不定义端口、不留「未连接」区域 |

---

## 4. 准确待跑命令（父执行）

```powershell
cd E:\AI\pandora-actions\pandora_actions
flutter analyze lib\admin\pages\admin_system_page.dart lib\admin\features\system test\admin\system
flutter test test\admin\system
flutter test
```

真实构建验证（Web 分支只在 Web 构建里参与编译）：

```powershell
flutter build web -t lib\main_admin.dart --base-href=/admins/ --no-web-resources-cdn
flutter build web -t lib\main_admin.dart --base-href=/admins/ --no-web-resources-cdn --wasm
```

在 `/admins/system` 上核对：`运行平台` 行显示浏览器真实 userAgent；`构建模式` 显示 `release`；
`渲染器` 行在 JS 构建显示 `CanvasKit`、在 `--wasm` 构建显示 `skwasm`。

---

## 5. 本轮修正记录（对照父验收意见）

| 父意见 | 处理 | 位置 |
|---|---|---|
| 读 `.cache/frontend-implementation/admin-system-analyze.log` / `-test.log` | **未能读取**：两个日志是 UTF-16（文件工具报 binary），本机 DSH shell 一次调用即 ACL 失败（`SetNamedSecurityInfoW failed (Win32 5)`），按 AGENT-INSTRUCTIONS 第 15 条不升权、不循环重试 | 见 §6 U1；本轮按父逐条口述意见修正 |
| 缺失 `RuntimeFactsSource` / `entryPointFromEnvironment` import | 两个符号原定义在同一文件、页面与测试引用处均补齐显式导入；`entryPointFromEnvironment` 属无规格依据的入口标识扩展，**已删除** | `admin_system_page.dart`、`runtime_facts_source.dart`、`test/admin/system/admin_system_page_test.dart` |
| `admin/pages` 的 core 引用应为 `../../core`（原 `../../../core` 错误） | 已改为 `../../core/theme/app_theme.dart` 与 `../../core/ui/paper_ui.dart` | `admin_system_page.dart` |
| 清理 unused | 删除 `SystemFactSource`、`RemoteSystemInfo`、`SystemInfoRepository`、`BackendUnavailable`、`UnconfiguredSystemInfoRepository`、`SystemClipboardWriter`、`SystemInfoController`、`RemoteSectionPhase`、`entryPointFromEnvironment`、`rendererDetail`、`entryPointName` 及其测试类型；页面不再持有未用 import | `lib/admin/features/system/**`、`test/admin/system/**` |
| Web JS interop 类型检查 | 改用 `@JS('navigator.userAgent')` 的 `external String?` getter，去掉 `dart:js_interop_unsafe` 与 `is JSString` 判断（extension type 不能用 `is` 判型） | `runtime_facts_source_web.dart` |
| 远端运行信息 / remote repository / card / 复制完整信息等扩展无规格依据，删掉 | 全部删除（含 `AsyncRegion` 远端区、复制动作、完整信息浮层、剪贴板端口、远端控制器与超时/重试/作废逻辑）及专为它们写的测试 | 同上 |
| 不为本来无需后端的页面制造未接 API 失败区域 | 页面不再出现任何「未连接 / 不可用 / 请连接适配器」区域；无 `BackendUnavailable` | `admin_system_page.dart` |
| 不把路由字符串 `/system` 当页眉真实上下文 | `PageHeader` 不再传 `contextLabel`，页眉只有返回动作；信息分组标题留在正文 | `admin_system_page.dart` |
| 管理端页眉禁冗余页面名（视觉规格） | 页眉不显示「系统信息」等页面类型标题；正文「本机可观测信息」是信息分组标题 | `admin_system_page.dart` |
| 本地可读取事实无需发明刷新 / 服务端接口问题 | 不接入 `PullToRefresh`，不定义任何请求端口；断言无刷新入口、无 `PullToRefresh` | `admin_system_page.dart`、`admin_system_page_test.dart` |
| 共享 UI 在写，本 owner 不改 core | 仅引用 `paper_ui.dart` / `app_theme.dart`，未修改 `lib/core/**` | —— |
| 不恢复 `backend-contract-source.json`、无 Mock | 未创建该文件；测试替身只在 `test/admin/system/` 内，生产默认即真实运行环境读数 | —— |

### 第 2 轮（父静态验收 6 条，日志 `.cache/frontend-implementation/system-analyze-02.log`）

父日志 `6 issues found`，逐条修复（**逐文件核对，不是只改被点名行**）：

| 日志条目 | 处理 | 位置 |
|---|---|---|
| `warning - Unused import: 'package:flutter/foundation.dart'` | 删除该 import（io 实现只用 `dart:io` 的 `Platform` 与本地 `currentRuntimeBuildMode()`，不需要 foundation 常量） | `runtime_facts_source_io.dart` |
| `error - Undefined name 'RuntimeFactLabels'`（第 50/57/61/65 行） | **根因修复**：`RuntimeFactLabels` 从 `runtime_facts_source.dart` 移到 `system_models.dart`（事实词汇与事实模型同处一文件）。`system_view_model.dart` 已 import `system_models.dart`，四处引用随之解析；同时避免「展示模型反向依赖读取端口」 | `system_models.dart`、`runtime_facts_source.dart`、`system_view_model.dart` |
| `warning - Unused import: 'package:pandora_actions/core/theme/app_theme.dart'` | 删除该 import（主题由 `system_widget_test_support.dart` 的外壳提供，本文件未直接引用 `AppTheme`） | `admin_system_page_test.dart` |

逐文件复核结果（6 个实现文件 + 4 个测试文件）：

| 文件 | import 核对 | 未定义名核对 |
|---|---|---|
| `admin_system_page.dart` | `material`（Widget/Scaffold/…）、`go_router`（`GoRouter`）、`app_theme`（`AppColors`/`AppTextStyles`/`AppSpace`）、`paper_ui`（`PageHeader`/`PaperCard`/`PaperButton`/`PaperGlyph`/`ReadOnlyText`）、`runtime_facts_source`（`RuntimeFactsSource`）、`system_view_model`（`SystemInfoViewModel`/`SystemFact`）全部在用 | 无 |
| `system_models.dart` | `package:flutter/foundation.dart` 用于 `@immutable` | 无 |
| `runtime_facts_source.dart` | `foundation` 用于 `kReleaseMode/kProfileMode/kDebugMode`；`platform` 用于工厂；`system_models` 用于 `RuntimeBuildMode` | 无 |
| `runtime_facts_source_io.dart` | `dart:io`（`Platform`）、`runtime_facts_source`（`RuntimeFactsSource`/`currentRuntimeBuildMode`）、`system_models`（`RuntimeFacts`/`RuntimePlatformFamily`）全部在用，**无 foundation** | 无 |
| `runtime_facts_source_web.dart` | `dart:js_interop`（`@JS`）、`foundation`（`kIsWasm`）、`runtime_facts_source`、`system_models` 全部在用 | 无（无 `is JSString` 判型） |
| `runtime_facts_source_stub.dart` | 两个 import 均用于 `RuntimeFactsSource`/`RuntimeFacts`/`RuntimePlatformFamily`/`currentRuntimeBuildMode` | 无 |
| `system_view_model.dart` | `foundation`（`@immutable`）、`system_models`（`RuntimeFacts`/`RuntimeFactLabels`） | 无（`RuntimeFactLabels` 现由 `system_models.dart` 提供） |
| `admin_system_page_test.dart` | `material`、`services`（`LogicalKeyboardKey`）、`flutter_test`、`runtime_facts_source`、`system_models`、`paper_ui` 全部在用，**无 `app_theme`**；`system_widget_test_support` 提供 `FakeRuntimeFactsSource` 与外壳 | 无 |
| `runtime_facts_source_test.dart` | `foundation`（`kIsWeb`/`kDebugMode`）、`flutter_test`、`runtime_facts_source`、`system_models` 全部在用 | 无 |
| `system_view_model_test.dart` | `flutter_test`、`runtime_facts_source`、`system_models`、`system_view_model` 全部在用 | 无 |
| `system_widget_test_support.dart` | `material`、`runtime_facts_source`、`system_models`、`admin_system_page`、`app_theme`（`AppTheme.of`）全部在用 | 无 |

### 第 3 轮（本 owner 真实执行自检 —— 有日志，非口述）

用户授权后权限改为 `danger-full-access`，之前的「shell ACL 失败不再尝试」限制撤销。**真实执行记录**：

| 步骤 | 命令 | 结果（真实输出） |
|---|---|---|
| 1. shell 可用性 | `Get-Location; python --version` | `E:\AI\pandora-actions`；`Python 3.13.13` → 命令可执行（原 `SetNamedSecurityInfoW failed (Win32 5)` 已不再出现） |
| 2. owner 自检 helper | `python .cache/frontend-implementation/self_check.py frontend--admin-system` | helper 退出码 `0`；`analyze exit=0`；`test exit=0` |

helper 实际执行的两条命令与日志（helper 写入 UTF-8 日志与 `result.json`）：

- `flutter analyze --no-pub lib/admin/features/system lib/admin/pages/admin_system_page.dart test/admin/system`
  → 日志 `.cache/frontend-implementation/self-check/frontend--admin-system/analyze.log`：
  `Analyzing 3 items...` / `No issues found! (ran in 4.0s)`，**exit_code = 0**
- `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/system`
  → 日志 `.cache/frontend-implementation/self-check/frontend--admin-system/test.log`：
  `00:03 +29: All tests passed!`，**exit_code = 0**
- `result.json`：`source_hashes_before` 与 `source_hashes_after` 对 11 个文件（6 实现 + 1 页面 + 4 测试）**逐一相同**，
  说明本次结论对应当前文件内容，期间没有源码变动；`started_at` 18:20:07Z → `finished_at` 18:20:25Z。

29 例分布（与上方逐 Requirement 表一一对应）：

| 测试文件 | 用例数 | 覆盖 |
|---|---|---|
| `admin_system_page_test.dart` | 14 | 展示既有运行时信息（4）、返回管理端首页（3）、页眉职责/不虚构刷新与远端（1）、两主题/窄屏/文字缩放（4）、键盘可达（2） |
| `runtime_facts_source_test.dart` | 8 | 真实读数（4）、平台族解析（3）、构建模式显示（1） |
| `system_view_model_test.dart` | 7 | 展示模型与边界（7） |

> 用户已修正的输入本 owner **未改写**：`admin_system_page_test.dart` 的 `loadCount: <int>[]`（父修，
> 使 `expect(source.loadCount, hasLength(1))` 有真实输入）与 `runtime_facts_source_io.dart` /
> `admin_system_page_test.dart` 的 unused import 清理，均按「已通过逻辑不重写」保持原样。

---

## 6. 未完成 / 外部依赖（不得计为完成）

| 编号 | 未完成项 | 原因 | 现状 |
|---|---|---|---|
| U1 | ~~父静态验收未通过~~ **本 owner 范围内已通过**：第 1 轮 6 条静态问题已修（§5 第 2 轮），第 3 轮真实执行 helper 得 `analyze exit=0 / No issues found!` 与 `test exit=0 / +29: All tests passed!`（日志路径见 §5 第 3 轮） | —— | 待父复验 helper 日志与全库集成（本 owner 不再自我声明整体完成） |
| U2 | Web 渲染器判定的真实浏览器核对 | Web 分支只在 `flutter build web` 时参与编译，VM 测试无法执行 | 取值来源为编译期 `kIsWasm`（与 flutter_tools `WebRendererMode` 一一对应），未在浏览器实测 |
| U3 | 管理端外壳对本页的实际挂载与深链 | 归 `frontend--admin-shell` | 已核对调用方 `lib/admin/shell/admin_page_bindings.dart:222` 使用 `const AdminSystemPage()`，与本页现行构造签名一致；深链与外壳布局仍由该 owner 验证 |
| U4 | `test/entrypoints_test.dart` 断言进入 `/system` 后可见「系统信息」文案 | 该测试归 `frontend--client-entrypoints` owner；本页按管理端页眉禁冗余页面名的要求不再显示该页面类型标题 | 未修改他人测试；请父与 entrypoints owner 对齐该断言（改断言或由 admin-shell 决定正文分组标题文案） |

---

## 7. Pending decisions（真实歧义，报父，不擅自改需求）

- **D1（未知平台/未报告渲染器的措辞）**：无法识别的平台显示「未知平台（plan9）」，渲染器显示
  「未由运行环境报告」。两者都是如实呈报而非猜测。若需求方要求更具体的措辞（例如要求列出
  内核版本），需要额外的事实来源，页面不自行推断。
- **D2（Web 平台取值粒度）**：`运行平台` 行在 Web 上显示族名「Web / 浏览器」+ 浏览器原始
  `userAgent`。userAgent 是运行环境给出的原始事实，未做解析或美化。若需求方希望只显示
  精简的平台名，需要明确以哪个字段为准。
- **D3（非 Web 渲染器）**：非 Web 平台不由运行环境报告渲染器（`dart:io` 无此信息），故如实显示
  「未由运行环境报告」。若需求方要求显示具体引擎（如 Impeller），需由入口或构建方提供事实来源，
  页面不猜。

---

## 8. 变更文件清单（仅本 owner 权限内）

本轮修正后：

- `pandora_actions/lib/admin/pages/admin_system_page.dart`（重写：只保留三项本机事实 + 返回首页）
- `pandora_actions/lib/admin/features/system/system_models.dart`（收敛为平台族 / 构建模式 / RuntimeFacts）
- `pandora_actions/lib/admin/features/system/runtime_facts_source.dart`（端口 + 条件导入 + 文案 + 编译模式）
- `pandora_actions/lib/admin/features/system/runtime_facts_source_io.dart`（`dart:io` 读数）
- `pandora_actions/lib/admin/features/system/runtime_facts_source_web.dart`（`navigator.userAgent` + `kIsWasm`）
- `pandora_actions/lib/admin/features/system/runtime_facts_source_stub.dart`（无 io/JS 目标时的如实兜底）
- `pandora_actions/lib/admin/features/system/system_view_model.dart`（`SystemFact` + `SystemInfoViewModel`）
- `pandora_actions/test/admin/system/runtime_facts_source_test.dart`（真实读数与解析）
- `pandora_actions/test/admin/system/system_view_model_test.dart`（展示格式化与边界）
- `pandora_actions/test/admin/system/admin_system_page_test.dart`（两条 Requirement + 页眉职责 + 两主题/窄屏/缩放 + 键盘）
- `pandora_actions/test/admin/system/system_widget_test_support.dart`（`FakeRuntimeFactsSource` + 测试外壳）
- `.cache/frontend-implementation/contracts/frontend--admin-system.md`（本版契约）
- `openspec/changes/implement-frontend-specs/coverage/frontend--admin-system.md`（本文件）

原「已零声明化」的 7 个旧文件（`lib/admin/features/system/{system_repository,system_clipboard,system_controller}.dart`
与 `test/admin/system/{system_controller_test,admin_system_page_interaction_test,admin_system_page_theme_test,system_test_doubles}.dart`）
已由父删除，本 owner 未重建：当前页内实现为 6 个文件、测试为 4 个文件。

未修改：其他页面、两端 `*_app.dart`、`core/**`、`pubspec.yaml`、根 `tasks.md`、
`QUESTIONS.md`、`backend-contract-source.json`（未恢复、未创建）、Git。
