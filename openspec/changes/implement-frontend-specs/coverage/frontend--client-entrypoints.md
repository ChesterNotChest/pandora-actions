# Coverage — frontend--client-entrypoints

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

- Owner：client-entrypoints DSH（18 个独立 DSH 之一）
- 主规格：`openspec/specs/frontend--client-entrypoints/spec.md`
- 契约：`.cache/frontend-implementation/contracts/frontend--client-entrypoints.md`（已发布）
- 相关标准：`standard--frontend-visual-style`、`standard--self-contained-build`、
  `standard--backend-admin-web-hosting`
- 说明：本文件只记录**本 owner 文件范围内**的实现与证据。证据分级：
  （a）静态/单元/控件测试（本 owner 已写，父执行）；
  （b）构建与产物校验（父执行 `flutter build` + `tool/` 脚本）；
  （c）浏览器冷/暖验收（父在最终镜像上执行 `tool/browser_load_acceptance.dart`）；
  （d）真实业务接口联调（**本轮不做**：业务 API 后置，见 Pending decisions）。

---

## Requirement: 双入口结构

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 入口与共享目录存在 | `lib/main_field.dart`、`lib/main_admin.dart`、`lib/core/**` | `test/entrypoints_test.dart`「两个入口文件与共享目录都存在」；`tool/check_entrypoint_isolation.dart`（闭包报告） | 代码+测试就绪，父执行 |
| 两个入口均可独立启动 | `main_field.main()` / `main_admin.main()` → `startFieldRuntime/startAdminRuntime` → `RuntimeScope(handle, child: FieldApp/AdminApp)` | `test/entrypoints_test.dart`「员工端入口 main() 可启动并渲染员工端界面」「管理端入口 main() 可启动并渲染管理端界面」（真实调用 `main()` + `runApp`）；`test/core/runtime/client_bootstrap_test.dart` | 代码+测试就绪，父执行 |

补充实现要点：入口只做「绑定 → 路径路由 → 运行时信息 → 会话控制器 → runApp」，
启动只读取本机会话（不预取业务数据），恢复不阻塞首帧。

## Requirement: 两套产物独立构建

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 员工端构建 | 入口闭包不含 `lib/admin/**`；`README.md` 构建命令 | `tool/check_entrypoint_isolation.dart`（员工端闭包静态校验，违规即退出码 1）；`test/entrypoints_test.dart`「入口只包含本端代码」 | 静态证据就绪；`flutter build apk -t lib/main_field.dart` 由父执行 |
| 管理端构建（`/admins` 基础路径） | `web/index.html`（`$FLUTTER_BASE_HREF`）、`web/flutter_bootstrap.js`、README 构建命令 | `test/entrypoints_test.dart`「入口页面使用基础路径占位符」；`tool/check_web_release.dart`（校验 base href 与资源引用，产物必须由父构建） | 静态+工具就绪；产物校验待父执行 |

## Requirement: 共享代码的边界

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 共享目录不含业务代码 | `lib/core/**` 仅：错误类型、运行时上下文、会话/登录、通用路由工具、主题（他人）、契约生成物 | `tool/check_entrypoint_isolation.dart`（`lib/core` 不得 import `lib/field|lib/admin`）；`test/entrypoints_test.dart`「共享目录不依赖任何一端（core 边界）」；`test/entrypoints_test.dart`「业务页面不直接消费生成 client」 | 代码+测试就绪 |
| 契约生成物可完全重新生成 | `lib/core/api/generated/**` 为 `build_runner` 派生物；适配隔离在 `lib/core/api/adapters/auth_repository_adapter.dart`，不含手写业务规则 | 该文件仅一个工厂函数 + 未连接实现，无端点、无 DTO；`test/core/runtime/runtime_info_test.dart`「当前没有已审核的业务契约」 | 就绪 |

## Requirement: 共用界面元素的单一实现

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 登录界面复用 | `lib/core/auth/login/shared_login_page.dart`（唯一 `SharedLoginPage`，两端共用；员工端 `LoginVariant.field`，管理端 `LoginVariant.admin`；控件全部来自 `core/ui/paper_ui.dart`） | `test/entrypoints_test.dart`「登录界面全工程只有一份实现」；`tool/check_entrypoint_isolation.dart` 第 3 项；`test/core/auth/shared_login_page_test.dart` 全部用例 | 代码+测试就绪 |
| 未登录不得绕过（会话门） | `lib/core/auth/session_gate.dart`（`SessionGate` / `SessionGate.wrapper`）：恢复中不放行工作区、未登录或管理端准入不足渲染共用登录界面、缺少上下文或错用管理端开关显示接线错误 | `test/core/auth/session_gate_test.dart` 9 个用例（未登录、恢复中、已登录、登录后自动切换、准入不足、降级后退出工作区、自定义登录页、缺少上下文、`wrapper` 与员工端 `sessionGate` 槽位签名一致） | 代码+测试就绪 |

## Requirement: 员工端登录表单下移并预留上方品牌区域

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 常规竖屏上方留白 | `SharedLoginPage` + `LoginLayoutSpec.field`（`brandSpaceFactor 0.35`，上限 320）与 `LoginKeys.brandWhitespace` | `test/core/auth/shared_login_page_test.dart`「卡片整体下移，上方为连续留白且无占位素材或文字」：卡片 top ≥ 28% 高度、中心在中线以下、留白高度 > 150 且留白内无 `Text`/`Image`、全页无「logo」文字；`test/core/auth/shared_login_page_test.dart`「管理端变体不套用员工端下移位置」 | 代码+测试就绪 |
| 键盘与小屏适配 | `_buildBody`：`compact`（键盘/矮屏/文字放大）时留白收缩为 24，`SingleChildScrollView` + 底部 inset padding，字段与按钮始终可达 | 「软键盘展开时留白收缩且表单可滚动，字段与提交始终可达」（maxScrollExtent > 0、`ensureVisible` 后输入并提交、无溢出异常）；「文字放大到 2 倍时不溢出且操作可达」 | 代码+测试就绪 |

补充：留白内不绘制占位框/品牌图/「Logo」文字，后续加入品牌标识不改变账号、
密码与登录动作语义（`_buildCard` 与品牌留白完全解耦）。

## Requirement: 管理端以发布构建加载当前页面所需资源

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 登录页首次进入 | `web/flutter_bootstrap.js` 固定 `renderer: "canvaskit"`、不注册 Service Worker；入口启动只读本机会话 | 静态：`test/entrypoints_test.dart`「管理端引导脚本使用产物内置渲染引擎」「入口页面不引用外部域名」；行为：`test/core/runtime/client_bootstrap_test.dart`「启动不发起任何后端请求，只读取本机会话」、`test/core/auth/shared_login_page_test.dart`「渲染与输入期间不发起任何后端请求」；产物/网络：`tool/check_web_release.dart` + `tool/browser_load_acceptance.dart` | 代码+测试就绪；release 产物的引擎/字体请求级验证待父执行 |

说明：未安装未选用引擎的依据是 (1) 引导脚本显式固定 canvaskit（flutter.js 会据此
跳过其它渲染器产物），(2) 构建命令不含 `--wasm`。两项都不需要网络抓包即可复核，
但最终以父执行的浏览器瀑布为准。

## Requirement: 管理端首屏静态资源传输具有明确预算

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 冷加载传输预算 | `tool/check_web_release.dart`（16 MiB = 16777216 字节，含重传与预取，API 正文单独统计）；`tool/browser_load_acceptance.dart`（真实浏览器冷加载） | 工具内置预算常量与逐文件编码后字节表（主程序/引擎/字体分列）；浏览器工具按 `Network.loadingFinished.encodedDataLength` 累计，超预算即退出码 1 | 工具就绪；**数值待父在最终镜像上执行** |
| 同版本暖加载 | 服务端 no-cache + ETag 重校验（`standard--backend-admin-web-hosting`，非本 owner）；客户端不注册 Service Worker | `tool/browser_load_acceptance.dart` 暖加载分组：任何静态响应正文 > 0 即判违规（要求 304 或缓存复用） | 工具就绪；**数值待父执行** |

## Requirement: 浏览器加载验收区分冷暖缓存并记录真实可用时间

| Scenario | 实现位置 | 验证证据 | 状态 |
|---|---|---|---|
| 登录和业务页面分别测量 | `tool/browser_load_acceptance.dart`：`--login-url` 与 `--page-url` 均为必填，各冷/暖 ≥5 次，输出 JSON + Markdown（条件表、逐次运行、资源清单、p50 与最慢、API 正文与等待单独列出） | 缺少 `--page-url` 直接退出码 2；报告含镜像版本/浏览器版本/机器/视口/网络/CPU/缓存条件 | 工具就绪；**报告待父在最终镜像上生成并归档** |
| 调试工具禁用了缓存 | 同上：`--diagnostic-runs` 使用 `Network.setCacheDisabled(true)`，单独分组并标注「不代表暖加载失效」 | 报告 `cacheConditions` 与 diagnostic 分组；判定只看冷预算与暖复用 | 工具就绪，待父执行 |

说明：可用时间 = 页面首帧标记（`window.__pandoraEntryReady`，由引导脚本在
`runApp()` 完成后双 rAF 置位）+ Flutter 视图已渲染且可命中的探针；
明确不使用 curl TTFB/HEAD/Range 或解码后大小替代。

---

## 本 owner 实际执行证据（danger-full-access shell 已可用，不再"父待跑"）

命令与结果（工作目录 `E:\AI\pandora-actions`，2026-10-16）：

| 命令 | 退出码 | 结果 | 日志 |
|---|---|---|---|
| `python .cache/frontend-implementation/self_check.py frontend--client-entrypoints` | **0** | 两个检查均通过 | `.cache/frontend-implementation/self-check/frontend--client-entrypoints/result.json` |
| └ `flutter analyze --no-pub`（11 个目标：core/auth、core/runtime、core/errors、core/api/adapters、core/router、main_field.dart、main_admin.dart、test/core/auth、test/core/runtime、test/entrypoints_test.dart、tool） | **0** | `No issues found! (ran in 6.0s)` | `.../self-check/frontend--client-entrypoints/analyze.log` |
| └ `flutter test --no-pub --concurrency=1 --timeout=30s test/core/auth test/core/runtime test/entrypoints_test.dart` | **0** | `+138: All tests passed!`（含新增 19 例发布校验工具用例与字体回退守卫；均在每套件 180s 硬超时内） | `.../self-check/frontend--client-entrypoints/test.log` |
| `dart run tool/check_entrypoint_isolation.dart` | **0** | `结果：通过（无违规）`；闭包证据：员工端 143 文件 / 管理端 131 文件 / 共享 41 文件（全部位于 `lib/core/**`） | 运行 stdout |
| `dart run tool/check_web_release.dart --build-dir build/web --base-href /admins/ --json ../.cache/frontend-implementation/web-release-audit.json` | **0** | `结果：pass`；上界 16,667,359 / 下界 15,154,764 / 预算 16,777,216 字节；problems=0 warnings=0 | `.cache/frontend-implementation/web-release-audit.json` |

`result.json` 的 `source_hashes_before` 与 `source_hashes_after` 完全一致：
本次验证期间本 owner 文件未被并发改写。

本轮为通过测试实际修的代码/接线（不删场景、不删断言、不放宽要求、不延长超时）：

1. `lib/main_field.dart`、`lib/main_admin.dart`：`startFieldRuntime`/`startAdminRuntime`
   增加**附加可选参数** `bool isWeb = kIsWeb` 并直通 `ClientBootstrap.start`，
   使管理端 Web 默认基础路径 `/admins/` 可被真实断言（原测试在原生 VM 上只能得到
   `null`，属测试接线缺口）。
2. `test/entrypoints_test.dart`：管理端启动用例传 `isWeb: true`；
   「登录界面全工程只有一份实现」改为只统计**公开**类
   （`_SharedLoginPageState` 属同一实现的私有 State），并把路径统一为 `/`
   （Windows 反斜杠会让断言依赖平台）。
3. `tool/check_entrypoint_isolation.dart`：同一正则收紧为公开类，避免私有 State 误判。
4. `test/core/auth/session_store_test.dart`：导入顺序整理；测试替身
   `in_memory_session_store.dart` 已由父从生产 `lib/` 移到测试目录，生产
   `session_store.dart` 现在只有 `SessionStore` 端口与安全存储实现，
   符合"测试替身只能测试"。

阻塞与协作记录（**未修改他人文件**）：本轮首次运行时 `test/entrypoints_test.dart`
因他人文件在编而无法编译——`lib/field/navigation/field_shell.dart`
（`FieldNavigationTarget` 未定义、`_everSyncedFace` 重复声明、缺 `face`）与
`lib/field/field_app.dart`（缺 `location`）、`lib/admin/pages/admin_personnel_page.dart`
（`_openingDetail` 未定义）。等待其完成编辑后自行恢复；本 owner 未触碰这些文件，
也未因此删除任何断言。

## 发布校验工具验收修正（父第三轮反馈）

父执行 `dart run tool/check_web_release.dart --build-dir build/web --base-href /admins/`
时工具报 11 违规、预算 28 MB，均为**工具误报**，已按 SDK 实际 loader 语义修正
（未删除任何校验，改为在正确的位置判定）：

| 误报 | 根因 | 修正 |
|---|---|---|
| 内联 loader 中指向 `www.gstatic.com` 的字符串被当成外部请求 | 字符串出现 ≠ 会请求 | 只按真实请求位置判定：`index.html`/`manifest.json` 的 `src`/`href`、`_flutter.buildConfig.useLocalCanvasKit`、引导脚本 `canvasKitBaseUrl`；惰性兜底字符串只作说明 |
| engine 14.6 MB（canvaskit+skwasm+wimp+webparagraph 相加） | 互斥引擎被相加 | 按固定 renderer = canvaskit 只取该族；族内按变体分组，取**上界**（最大变体）与**下界**（最小变体）；`skwasm`/`wimp` 记为「不会被选用」 |
| 合计 28 MB 超预算 → fail | 上界被当成实际传输 | 上界即通过 → `pass`；连下界都超 → `fail`；只有上界超 → `inconclusive`，16 MiB 硬门禁交 `tool/browser_load_acceptance.dart` 按浏览器实际选用计数 |
| 警告 PNG/NOTICES/symbols 必须压缩 | 压缩要求被套用到不获益/不请求的产物 | 只对 **≥16 KiB 且可压缩** 的 JS/Wasm/字体/文本要求 gzip 变体；PNG 等已压缩图片不算缺陷；`*.symbols`、`NOTICES*`、`version.json`、未注册 SW 不参与预算与压缩要求 |

修正后对真实产物 `build/web` 的实际执行结果（2026-10-16，本 owner 自跑）：

```
dart run tool/check_web_release.dart --build-dir build/web --base-href /admins/ \
  --json ../.cache/frontend-implementation/web-release-audit.json
退出码 0，结果：pass
渲染器 canvaskit；计入首屏 25 个文件，排除 18 个非请求产物
静态正文上界 16,667,359 字节 / 下界 15,154,764 字节 / 预算 16,777,216 字节
未被选用的引擎族：skwasm、wimp
problems=0 warnings=0
```
报告：`.cache/frontend-implementation/web-release-audit.json`。

真实外部依赖仍然会被拒绝（保持校验强度）：`useLocalCanvasKit != true`、
`index.html`/`manifest.json` 指向外部地址、引导脚本 `canvasKitBaseUrl` 指向外部、
缺内嵌中文字体、占位符未替换、base href 不一致、source map/deps 元数据 —— 都有
对应失败用例（见新增 `test/core/runtime/web_release_tool_test.dart`，19 例）。

**真实浏览器首轮出现的 3 个公网中文字体请求**属真实缺陷（父已定位并修
`AppTextStyles` 未映射 `headlineMedium`），本 owner 已加**回归守卫**：
`test/entrypoints_test.dart`「文字层级全部映射内嵌中文字体」遍历
`ThemeData.textTheme` 全部 15 个层级与 `AppTextStyles` 五个层级，
任一非空层级字体族不是 `NotoSansSC` 即失败，防止字体回退再次触发公网请求。

预压缩工具由父提供（`scripts/precompress_admin_web.py` 接入 `build-admin-web.sh`，
42 原始/15 gzip、源码与解码摘要校验、9 测试通过），本 owner **未另造一套**，
工具的缺变体提示直接指向该脚本。API 仍为暂定：工具与测试都不连接 HTTP、不使用 Mock。

## 浏览器验收工具与预算门禁的严谨性修正（父第四轮反馈）

`tool/browser_load_acceptance.dart` 原先只看 `__pandoraEntryReady` + 渲染，
受保护页被守卫重定向到 `/login` 时仍会"看起来通过"。已补齐真实证据链：

| 风险 | 现在的做法 |
|---|---|
| 代表页被重定向到登录页仍冒充通过 | 每次运行记录**最终地址** `location.href`；代表页（非登录路由）若落在登录页即判失败；最终地址与目标路径不一致同样失败。登录路由识别兼容部署基础路径（`/admins/login`） |
| 只看根首帧就当页面可用 | 除根首帧 + 视图渲染 + 中心可命中外，代表页必须提供 `--page-marker <js>`（该页面自身就绪的表达式）。缺少它直接失败；确实只能看根首帧时须显式加 `--allow-root-only-readiness`，结论降级为 **inconclusive**（退出码 3，不算通过） |
| 没有真实 API/凭据却造出"已登录" | 代表页必须提供 `--login-script`（在登录页执行的**真实登录**脚本）。没有它直接失败，消息写明"不得造登录或把登录页当代表页"；登录准备失败（仍停留在登录页）单独记一条失败。本轮无凭据故不跑镜像，行为由纯判定测试锁定 |
| 冷清存储后登录条件可能残留 | 冷/诊断分组先 `Network.clearBrowserCache` + `Storage.clearDataForOrigin(all)`，随后用 `DOMStorage.getDOMStorageItems` **核对**该源 localStorage 条目数：>0 即判失败（登录条件残留），读不到则记为未核对 |
| 暖加载结果不可解释 | 暖加载必须以一次成功的冷加载为前置（含真实登录准备后的会话），否则失败 |
| 禁缓存诊断干扰结论 | 诊断分组的异常只进 warnings，不改变结论 |
| 结论被误读成通过 | 退出码：0 pass / 1 fail / **3 inconclusive（未验证）** / 2 用法错误 |

合法的登录准备机制（写进工具 `--help` 与报告 `conditions.loginPreparation`）：
`--login-script` 在清空存储之后、测量之前驱动真实登录并通过"地址离开登录路由"验证；
不提供脚本时工具**如实失败**，不注入 token、不伪造会话、不跳过代表页。
当前会话存于本机安全存储（Web 为加密 localStorage）且含随机密钥，
因此"抓取一次真实会话再回灌 storage"的路径不可用，工具不提供该选项。

静态审计 `tool/check_web_release.dart` 的 `inconclusive`（静态上界超预算、
但按浏览器实际选用可能通过）原先返回 0，易被 CI 误读为预算通过；现在：

- 输出显式打印 `预算判定：**未通过**（… CI 必须把退出码 3 视为未验证…）`；
- 退出码由公开函数 `auditExitCode(result)` 决定：`pass→0`、`fail→1`、`inconclusive→3`。

本轮实测（本 owner 自跑）：

| 命令 | 退出码 | 结果 |
|---|---|---|
| `dart run tool/check_web_release.dart --build-dir build/web --base-href /admins/ --json ../.cache/frontend-implementation/web-release-audit.json` | **0** | `结果：pass`、`预算判定：已通过（静态上界不超过 16 MiB）`；上界 16,667,359 / 下界 15,154,764 / 预算 16,777,216 |
| `dart run tool/browser_load_acceptance.dart --help` | **0** | 用法（含新参数与退出码说明） |
| `… --chrome <缺失路径> …` | **2** | 用法错误（必填/文件校验） |
| `… --login-script missing.js …` | **2** | 用法错误（登录脚本文件不存在，不静默降级） |
| `python .cache/frontend-implementation/self_check.py frontend--client-entrypoints` | **0** | analyze exit 0（No issues found!）+ `+158: All tests passed!` |

新增工具级测试（纯判定/聚合，不需要浏览器或镜像）：
- `test/core/runtime/browser_acceptance_policy_test.dart`（12 例）：登录路由识别
  （含 `/admins/login` 与子路径）、最终地址不符、重定向到登录页、无真实登录准备、
  缺页面级标记、未渲染/不可命中/根首帧缺失、冷清存储残留、暖加载缺冷前置、
  仅根首帧→未验证、汇总 pass/fail/inconclusive、诊断分组仅警告。
- `test/core/runtime/web_release_tool_test.dart`：新增 `auditExitCode` 断言
  （pass→0、inconclusive→3、fail→1），确保未判定通过不能与 pass 同为 0。

未改动已确认的 16 MiB 预算与主规格；API 仍为暂定，工具不连接 HTTP、不使用 Mock。

## 静态托管实现（父第五轮扩展所有权：仅 AdminWebConfig 及其 HTTP 测试）

授权范围：`pandora_server/src/com/pandora/server/controller/AdminWebConfig.java`
与 `src/com/pandora/server/tests/AdminWebConfigTest.java`；未改任何业务 API/实体/权限/
数据库/pom 依赖。原实现只有"所有缺失都回 index"，缺压缩协商与缓存，已按
`standard--backend-admin-web-hosting` + `standard--self-contained-build` 落实：

| 规格要求 | 实现 |
|---|---|
| 同源 `/admins` 与深链回退 | `SimpleUrlHandlerMapping` 注册 `/admins`、`/admins/**`（排在默认静态处理器前）；无扩展名且不在资源目录的路径回退 `index.html`（同样经受限解析器） |
| 缺失 JS/Wasm/字体 404、不回HTML、不长期缓存 | 有扩展名或位于 `assets/`、`canvaskit/`、`icons/` 的缺失路径返回 404 + `Cache-Control: no-store`；绝不回退 index |
| 路径越界沿 Spring 默认解析器 | 一律用 `PathResourceResolver.resolveResource`（位置限定在产物目录）；不自写 `../` 清洗、不绕过。日志可见越界资源被 PathResourceResolver 拒绝后返回 404 |
| gzip 协商 / identity 回退 / q=0 / MIME / Vary | 按 RFC 9110 解析 `Accept-Encoding`（同权重 Brotli 优先）；命中变体设 `Content-Encoding`、原资源 MIME、`Vary: Accept-Encoding`；`q=0` 排除；全部不可接受返回 406（含 Vary）；`.gz` 正文即编码后正文 |
| 解压后逐字节一致 | HTTP 测试对 JS 与字体分别 gunzip 后与源文件 `assertArrayEquals` |
| 不变资源 304、内容变即换 ETag | 按表示内容（identity/gzip 各自）计算 SHA-256 强 ETag；`If-None-Match`（含 `W/`、`*`、列表）命中 → 304 无正文；内容变化即使时间戳不变也返回新 ETag |
| 可变资源不设永久 immutable | 全部 `/admins/*` 为 `Cache-Control: no-cache`（产物 URL 无内容哈希），测试断言不含 `immutable`；304 同样保留 no-cache 与 ETag |
| base-href 成对约定 | 类注释标明 `/admins/` 必须与客户端 `--base-href=/admins/`、`main_admin.dart`、`web/index.html` 成对修改 |

真实命令与结果（工作目录 `E:\AI\pandora-actions\pandora_server`，UTF-8 控制台）：

| 命令 | 退出码 | 结果 |
|---|---|---|
| `.\mvnw.cmd -q "-Dfile.encoding=UTF-8" "-Dtest=AdminWebConfigTest" test` | **0** | `Tests run: 19, Failures: 0, Errors: 0, Skipped: 0`（surefire 报告 `target/surefire-reports/com.pandora.server.tests.AdminWebConfigTest.txt`） |
| `.\mvnw.cmd -q "-Dfile.encoding=UTF-8" "-Dtest=GlobalExceptionHandlerTest,ApiResponseTest" test` | **0** | 既有 Web 层测试未受影响 |

第六轮父审查后的定点修正（只改两个 Java 文件，未动 Dart/脚本）：

1. **Accept-Encoding 质量排序**：`acceptedEncodings` 原先按固定 br→gzip→identity 添加，
   与 RFC 声明不符。现按有效 q **降序**排序，仅同 q 时 br 先于 gzip，identity 兜底；
   q 缺失/非法按 1.0，区间外收敛到 [0,1]，`q=0` 排除；未列出的 identity 按 RFC 默认可接受
   （q=1，故 `gzip;q=.5, br;q=.5` 的实际次序是 identity→br→gzip，测试写明该语义）。
   新增回归：`identity;q=1, gzip;q=0.2` 取 identity、`gzip;q=0.9, identity;q=0.1` 取 gzip，
   以及解析函数的排序/非法/越界/q=0/空头断言。
2. **URI path 解码**：改用 Spring `UriUtils.decode(_, UTF_8)`（`URLDecoder` 是 form 解码，
   会把 `+` 变空格）；非法 `%` 编码捕获 `IllegalArgumentException` 返回 **400**（非 500）。
   新增回归：`assets/plus+name.js` 按真实字节读取成功；非法 `%zz` 用原始 `requestURI`
   直接驱动处理器断言 400（MockMvc 的 URI 构建器会先拒绝非法编码，故该用例绕过构建器、
   不绕过处理器）。
3. **HTTP 方法**：只接受 GET/HEAD，其它方法 **405 + `Allow: GET, HEAD`**；HEAD 在
   200/304/400/404 各状态下均不返回正文。新增 POST 405 与 HEAD（200 有 ETag 无正文、
   404 无正文）回归。
4. 保留 `PathResourceResolver` 的目录边界与缺资源 404，未新增路径旁路；未改用
   `ResourceHttpRequestHandler`/`EncodedResourceResolver`——现有实现已覆盖已确认语义
   （304 无正文、q 协商、per-representation ETag），本轮只修根因不做大改。


测试覆盖的 12 个场景（真实 HTTP 语义，`@WebMvcTest` + 临时产物目录，**无业务服务/数据库**）：
深链回退（缓存头/ETag/非 immutable）、`/admins` 与 `/admins/`、缺失 `.map`/`assets/*.js`/
`canvaskit/*.wasm`/`assets/fonts/*.ttf` 均 404 且正文不含 index、gzip 协商（头与解压一致）、
字体 gzip 一致、identity 回退、`gzip;q=0` 排除、全部排除 406、ETag 304 无正文、
内容变化旧 ETag 不换 304、回退响应同样协商压缩、越界路径被拒绝且读不到外部文件。

仍有限制：最终镜像上的冷暖浏览器验收与真实登录后的业务页可用性依赖用户后置 API，
本 owner 不造登录、不伪造通过；上述结论只针对静态托管语义。gzip/Brotli 变体由父既有
`precompress_admin_web.py` 生成（本轮未新增压缩工具）；临时产物目录由测试自建清理。

## 与父/其他 owner 的接口

- `AppFailure`：统一失败类型。`fromHttpStatus` **保留原始状态码**
  （401 → `unauthorized` + `statusCode: 401`，403 → `forbidden`）；
  `userMessage` 只给用户看的普通文案（不出现契约/适配器/`RuntimeScope` 等实现细节），
  开发原因走 `developerDetail`（仅 `diagnostic`/日志）。页面展示 `userMessage`，
  按 `isRetryable` 决定重试入口；401/准入拒绝交给 `session.handleFailure`。
- `RuntimeScope`（入口已包在应用根之上）：`RuntimeScope.of(context)` /
  `sessionOf` / `infoOf`；外壳接 `AuthRouteGuard` + `refreshListenable: session`。
- `SessionGate`（`lib/core/auth/session_gate.dart`）：现成的会话门。
  员工端 `FieldApp(sessionGate: SessionGate.wrapper())`（签名与
  `FieldSessionGate = Widget Function(BuildContext, Widget)` 一致）；
  管理端 `SessionGate(requiresAdminAdmission: true, child: workspace)`，
  登录页经 `AdminLoginPageBuilder` 注入
  `(context) => const SharedLoginPage(variant: LoginVariant.admin)`。
  接线问题（缺 `RuntimeScope`、把管理端开关用到员工端）在界面上只显示
  「暂时无法确认登录状态，请稍后重试。」，原因只进 `kDebugMode` 的 `debugPrint`。
- 已修父第一轮验收指出的静态/测试问题：`SharedLoginPage` 的 `final outcome`
  重复赋值（改为 `_requestLogin` 单一赋值路径）、`AuthSessionController`
  补 `canEnterAdminWorkspace` getter、测试补 `auth_repository` 导入并把
  helper 的 `store` 参数放宽为 `SessionStore`、`FakeAuthRepository` 去掉
  `prefer_initializing_formals`、工具去掉 `use_null_aware_elements` 与
  多余插值花括号；401 分类保留 `statusCode`（leaf 测试 1 项失败已修）。
- 已修全量测试暴露的行为失败（run snapshot `full-test-01`）：
  1. `client_bootstrap_test`「未注入适配器时…」仍断言旧文案 → 改为断言
     「登录暂时不可用，请稍后重试。」+ `code: AUTH_UNAVAILABLE` +
     `developerDetail`（行为不变，测试接线跟随收敛后的文案）；
  2. `client_bootstrap_test`「管理端启动带默认 /admins/ 基础路径」在原生测试
     VM 上取不到 Web 基础路径 → `ClientBootstrap.start` 增加可注入的
     `isWeb`（默认 `kIsWeb`，附加可选参数，不破坏已公布契约），并补一条
     「原生启动不带 Web 基础路径」用例；Web 部署属性因此可被真实断言，
     而不是放宽断言；
  3. `shared_login_page_test`「密码默认遮蔽且不回显明文」用 `find.text('secret')`
     判定遮蔽是错误接线（`find.text` 也会匹配输入框自身的 `EditableText`）→
     改为断言 `EditableText.obscureText` 为 true、无普通 `Text` 渲染明文，
     并新增「切换后才显示明文」的可见性开关行为断言（不降低要求）。
- 测试并发/收敛口径：输入的字段会持续闪烁光标（ticker 不停），
  `pumpAndSettle` 可能永不收敛；`shared_login_page_test` 统一改用有限 `pump`
  的 `settleForm`（8×50ms），断言仍是明确的可见/提交/存储状态，
  未延长等待、未屏蔽异常（与 design-language 的同类结论一致）。
- Q-97：登录校验只做账号/密码必填的结构检查，不自行增加长度或口令强度限制，
  服务端字段拒绝经 `AppFailure.userMessage`/`fieldName` 如实呈现。
- `SharedLoginPage`：唯一登录界面；路由只需挂载并传 `onAuthenticated`。
- `RuntimeInfo.displayRows`：管理端 `/system` 可直接展示（含构建模式、渲染器、
  基础路径、后端地址未配置提示）。
- 契约 §8 给出 `AdminSessionPort` → `AuthSessionController` 的逐项对应关系
  （外壳侧实现适配器；`core/` 不 import `lib/admin/**`）。
- 已按 admin-shell 契约第 265–266 行的要求更新 `test/entrypoints_test.dart`：
  移除了与新准入外壳冲突的旧断言（直接渲染首页占位文案、深链按钮），
  改为断言入口结构、`RuntimeScope` 注入、两端隔离与静态边界。

## 尚未完成 / 外部依赖（不得当作已完成）

1. **真实业务接口联调（本轮明确不做）**：业务 API 后置（用户决定，Q-96）。当前
   生产默认是 `UnavailableAuthRepository`（明确失败），页面 port 与真实适配的接入点
   是 `lib/core/api/adapters/`。因此 `tasks.md` 19.2「真实业务契约联调」不因本文件
   通过而清零。
2. **构建与产物证据**：本 owner 已自行跑通本范围 analyze（exit 0）与 118 项测试
   （exit 0，见上「实际执行证据」）。仍需外部执行的是：release 双端构建、
   `tool/check_web_release.dart`（需 `build/web` 产物）、
   `tool/browser_load_acceptance.dart`（需最终镜像与浏览器）、以及全库
   `flutter test`（含其他 owner 的用例）——这些不在单能力自检范围内，
   本 owner 不据此声明全库通过。
3. **服务端托管侧**：静态资源的 gzip/ETag/深链回退属 `standard--backend-admin-web-hosting`
   与父集成；`check_web_release.dart` 只能给出"缺少 gzip 变体"的提示，
   预压缩生成不在本 owner 范围。
4. **`core/theme` 与 `core/ui`**：登录界面已改用共用纸面组件
   （`PaperCard` / `PaperButton` / `PaperTextField` / `PaperIcon` / `PaperIconButton`，
   `import '../../ui/paper_ui.dart'`），只通过 `Theme.of(context)` 语义角色取色，
   未新建配色/字级/图标，也未复制第二套视觉组件；纸面色板后续由
   design-language owner 在 `core/theme` 内统一调整，登录页自动跟随。
5. **外壳接线**：`field_app.dart`（field-navigation 的 `sessionGate` 槽位）与
   `admin_app.dart` / `AdminRoutes.router`（admin-shell 的 `loginBuilder`、工作区门禁）
   属各自 owner。本 owner 已交付 `SharedLoginPage`、`SessionGate`
   （含与 `FieldSessionGate` 同签名的 `wrapper`）、`AuthRouteGuard`、`AppRoutes.login`
   以及契约 §8 的逐项适配表；**在外壳接线前，两端工作区仍会先渲染出来**
   （admin-shell 的 `AdminLoginGate` 会如实报未接入），该缺口必须由对应 owner 关闭，
   不由本 owner 越界修改他人文件。
6. **未审核后端契约**：`.cache/frontend-implementation/backend-source`（pin
   `8b61b5538b7b3a24be6999cb8cf8f1c13feeb877`）与临时导入的
   `pandora_actions/openapi/openapi.json` 仅作参考，**未绑定**；跨分支契约依赖需
   分支对齐后才能进入 CI 整合。
7. **同批全量测试中不属于本 owner 的失败**：`test/admin/task/admin_task_page_test.dart`
   「长任务名：悬停给出完整原文浮层，Escape 关闭」（找不到
   `admin-full-text-overlay`，属 admin-task 的 `AdminOverflowText`/浮层接线）
   与 `test/admin/goal/admin_goal_page_test.dart` 的归档用例。
   本 owner 未修改这些文件；如需跨能力协作请父指派对应 owner。

## Pending decisions（记录并报父，不擅自决定）

- **P-1 业务 API 后置**：用户已明确本轮不做正式绑定（Q-96 更新）。影响：登录/会话的
  "生产可用" 判定推迟，`UnavailableAuthRepository` 是当前的生产默认行为。
- **P-2 管理端准入的契约表达**：未审核后端用 403 `FORBIDDEN` + 文案区分准入拒绝与
  普通无权限；前端**不做**文案/状态码推断（`AppFailure` 无该映射），需契约显式给出
  准入结论字段或稳定错误码后再映射。当前 `AdminAdmission` 语义已就绪，等适配器填充。
- **P-3 Service Worker**：本 owner 选择不注册 SW（避免旧版本入口缓存），交由服务端
  no-cache + ETag 承担更新。若父要求保留 SW，需要重新评估暖加载与回滚证据。
- **P-4 `pubspec.yaml`**：本轮**未新增/未升级任何依赖**（复用现有 flutter / go_router /
  flutter_web_plugins / flutter_secure_storage）。工具脚本只用 `dart:io`/`dart:convert`。
