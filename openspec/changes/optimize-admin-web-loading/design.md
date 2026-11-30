# Design

## Context

基线为已合入#103的dev。在线dev字体主包3,570,056字节、422个字体文件合计38,569,608字节，主程序gzip约1.12 MB；引擎gzip按选型约1.4–2.91 MB。这些是资源大小，不是浏览器首屏时长。当前SDK为Flutter3.47.5，initializeEngine等待FontManifest所有字体；现有primary_codepoints扫描整个lib源码，含注释及field。首屏脚本异步并不解除字体依赖。管理端路由及适配器普通import所有页面，字体缓存已有内容版本，而引擎仍稳定地址重校验。

## Goals / Non-Goals

**Goals:** 按用户确认的四类资源策略减少首屏下载与等待；登录可用后一次性后台准备完整管理端静态资源；后端准入与资源就绪共同决定业务页能否渲染，保持完整字形及原业务交互。

**Non-Goals:** 不实现负责人交接，不改变APK样式、权限、管理员准入、业务API、数据预加载范围；不加入CDN、Service Worker、Flutter引擎补丁或为此升级SDK；不删字形、字重或已有测试，不修改CI通用部署策略。

## Decisions

### 1. 登录小字库与完整字库后台注册

扩展scripts/prepare_web_fonts.py及既有字体清单。取消全lib字符收集。初始文案来源限定lib/core/auth/login/shared_login_page.dart、lib/core/auth/auth_session_controller.dart、lib/core/errors/app_failure.dart、lib/admin/shell/admin_login_gate.dart、lib/admin/shell/admin_session.dart及本次新增lib/admin/loading/admin_workspace_preparation_gate.dart；按Dart字符串词法提取可显示固定文案、排除注释/键名/诊断字符串，不递归普通import。SharedLoginPage仅管理端可见/共用分支参与，明确排除LoginVariant.field专属分支（包括“让工作轻松一点”）；测试在该员工专属分支新增独有字符时初始字集保持。为登录/准备的全部状态建立明确可见文案集合，构建逐字核对初始字集包含此集合及必要拉丁/标点，漏文案报错；新页面/注释不改变允许列表。FontManifest仅声明小初始字体及必需基础字体，所有首屏字体族在identity及各实际发布压缩编码下分别累计不超过512 KiB。维持NotoSansSC源字形及100–900轴，APK的pubspec字体不动。缩小初始包、完整分片去重和压缩是独立优化，不因采用全量关口而取消。

登录可用后，唯一的工作区准备任务下载全部去重字形分片并分批注册到引擎。扩展现有web-fonts.json为v2：明确`primaryFamily`、`shardFamilies`（每个规范分片唯一family，按规范分片顺序声明）、完整cmap的`shardRanges`、摘要、字重轴、`candidateMap`及预算实测；`shardFamilies`的声明顺序就是后续注册与fallback顺序，不排序、不按SDK候选URL重排。校验当前SDK映射不能表达的源字符也已被完整注册且实际可显示。将源cmap扣除初始字集后按互不重叠的字符集合生成规范分片，保留原hinting参考字以维持笔画；仅这些必要参考字允许在分片中重复。SDK候选URL通过构建映射归并到规范资源，不逐候选重新包含重叠字形；缺少SDK候选的源字符同样纳入规范分片。禁止既下载全部分片又额外下载原17.8 MB TTF，或继续将422份重叠候选作为全量清单。使用Web字体注册器协调一次性下载、注册与完成状态；移除按每个Text/RichText/Editable首次显示才ensureGlyphs的设计，不逐处改造约317个文字构造点，也不要求打开某个弹窗或输入某字才能注册该字。

采用`loadFontFromList`，不能仅凭字节入缓存即标记ready。2026-11-29以当前Flutter 3.47.5 release/CanvasKit实测：同一family连续注册多个分片时，引擎只使用第一个typeface，字形不能联合查找。因此同family多分片不是备选路径，精确机制固定为：

- **主family与分片family**：FontManifest只声明`NotoSansSC`主字体（`primaryFamily`）并覆盖登录/准备固定文案；每个规范全量分片按manifest `shardFamilies`注册为唯一family（当前构建为`NotoSansSC-web-01..16`）。同一family只对应一个分片；注册顺序和fallback顺序严格取`shardFamilies`声明顺序，不排序、不合并、不按SDK候选URL重排。
- **唯一主题接入（现有文件落点）**：`pandora_actions/lib/admin/admin_app.dart` 的 `_AdminAppState` 在 `initState`/首个登录帧前调用 `loadAdminWebFontManifest()` 建立 `AdminWebFontManifest`；manifest 未就绪时只显示最小加载/失败重试（稳定key `admin-font-manifest-loading`/`admin-font-manifest-retry`），不构建 `MaterialApp.router` 或业务内容。就绪后 `_AdminAppState.build` 的 `MaterialApp.router` 使用 `AppTheme.of(Brightness.light, palette: AppColors.adminLight, fontFamilyFallback: manifest.fallbackFamilies)` 及对应深色主题。`pandora_actions/lib/core/theme/app_theme.dart` 的 `AppTheme.of` 将 `fontFamilyFallback` 传入 `AppTextStyles.of`；后者在 `pageTitle/section/body/dense/nav/iconLabel` 的每个 `TextStyle`、`applyTo` 后的 `textTheme`，以及 appBar/tooltip/dialog/input/button 等派生样式中显式写入 `fontFamilyFallback: fallbackFamilies`，不能只依赖 `ThemeData.fontFamilyFallback`。`AdminWebFontManifest.applyTo` 只由该管理端主题构建器调用；员工端 `AppTheme.fieldLight()` 不传 fallback。后续分片注册不替换 theme，页面不得逐处设置 fallback、逐字 ensureGlyphs 或替换文字控件。`web-fonts.json`因此是管理端启动读取的运行时清单；后续内容版本/全量清单任务须将其计入运行时资源，不再按“仅构建期文件”排除。真实 AdminApp/theme 测试落点为 `pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::adminThemeAppliesManifestFallbackToEveryTextStyle`、`::fourWeightAxisUsesManifestFallback`、`::employeeThemeDoesNotInjectAdminFallback`、`::firstLoginFrameWaitsForManifestBeforeAdminRoutes`。
- **ready与同实例重排**：下载字节不算ready；全部规范分片注册成功才ready。每次成功注册后`loadFontFromList`触发Flutter fontsChange，注册器同时通知监听者；已显示的同一Text/TextField实例原位重新排版，不替换控件、不重建页面，保留controller值、selection、焦点和IME composing。首次业务弹窗只在该ready后显示，不再按字下载或注册。
- **失败**：下载或注册失败显式失败并允许重试，成功分片不重复下载/注册；不得删字、改字形、转公网或回退到同family多分片。后台按小批次注册并让出事件循环，避免登录输入和鉴权被CPU长任务阻塞。

业务组件实际使用的 `AppTheme.text(context)` 从当前 `Theme.of(context).textTheme.bodyMedium.fontFamilyFallback` 读取已生效的有序 fallback，再传入 `AppTextStyles.of`，不能在取字级时丢弃主题配置。`admin_app_font_theme_test.dart::businessWidgetsKeepManifestFallbackThroughAppThemeText` 在真实人员页、行内按钮及打开后的详情浮层检查通过该入口取得的样式，并检查员工端同一入口仍无管理端 fallback。

字体变化沿用Flutter字体变化通知及文字重新排版机制，核对标准文字、富文本、SelectableText、Tooltip、自绘文字和现有文字缓存。仅对实际遗漏通知或缓存失效的显示点做必要修复，不为本次方案全面替换文字控件。登录期间发生字体变化和错误文案变化时也应自动更新；业务区首次弹窗、人员搜索、审计长文本及中文IME输入均无需关闭重开，输入值、焦点和光标保持。通过字体探针分别记录下载、注册和原位置重排，区分首次缺字究竟在哪一步。

### 2. 页面拆包及工作区准备关口

在admin_page_bindings.dart按现有七条业务路径设置deferred边界；login、准备关口及最小路由骨架留在初始包，业务外壳和页面依赖进入工作区准备范围。页面模型/窄端口共享可达，审查admin_backend_dependencies.dart的普通import和生产适配器，防止拉回全部实现。保持共享BackendApi及原生命周期。deferred仅用于拆包，登录可用后通过同一准备任务逐批loadLibrary全部业务分块，下载并使代码可用；不以首次点击页面作为触发条件，不创建隐藏业务页、控制器、数据订阅或读取其数据。

精确落点：`pandora_actions/lib/admin/admin_app.dart` 的 `_AdminAppState` 创建唯一 `AdminWorkspacePreparationController`（`pandora_actions/lib/admin/loading/admin_workspace_preparation_controller.dart`）并持有 `AdminWebFontRegistry`；在登录页首个可用帧后调用唯一 `ensurePrepared()` 启动后台静态准备，不等待提交登录或准入。`AdminAccessGuard` 变为 admitted 后将剩余资源标记为必需，启动或复用同一 `ensurePrepared()` Future，不能重建准备任务；已登录刷新或深链直接在准入后进入该必需准备。`AdminApp` 增加可注入的 `fontManifestLoader`（默认 `loadAdminWebFontManifest`）和可选 `preparation`，供真实 AdminApp 测试使用固定 manifest/受控 controller；生产不伪造。`pandora_actions/lib/admin/shell/admin_routes.dart` 的 `AdminRoutes.router` 增加 `AdminWorkspacePreparationGate` 参数；每个业务 `GoRoute.builder` 返回gate，ready 前不得执行 `bindings.build`。loading 由 `AdminWorkspacePreparationGate`（`pandora_actions/lib/admin/loading/admin_workspace_preparation_gate.dart`）显示小幅循环动画和“正在准备工作区”（稳定key `admin-workspace-preparing`）；失败显示明确错误和 retry（稳定key `admin-workspace-preparation-error`/`admin-workspace-preparation-retry`），重试走 `controller.retry()`。不得用 redirect 或路由 builder 隐藏业务页来替代 gate，也不得在 loading 时创建业务页、控制器、订阅或读取业务数据。两项条件都成功后 gate 才调用原业务 builder；已经 ready 则直接进入，不增加固定播放时长或伪百分比。

`pandora_actions/lib/main_admin.dart` 的 `main()`/`startAdminRuntime()` 只做最小 bootstrap：初始化 runtime/session，不下载全量静态资源，不创建业务页；`adminAppRoot` 只装配 `AdminApp`。首个登录帧前由 `AdminApp` 读取本版本 manifest；`AdminRoutes` 的初始 `/login` 先显示 `AdminLoginGate`（有 runtime 时为 `SharedLoginPage(variant: admin)`），其首个可用帧后才启动后台准备。已登录刷新/深链在 `AdminRoutes.router` 复用同一 gate：准入成功后启动/复用 controller，ready 前只显示 preparation view，ready 后进入原目标，不误跳首页。所有运行时清单及其相对资源地址以文档的实际 `base href` 为基准，不能以当前路由URL的最后目录解析；`/admins/goals/archive` 刷新时仍请求 `/admins/web-fonts.json`、`/admins/admin-web-runtime.json` 及各清单的同源资源。每个浏览器文档同一资源版本共用一个 controller/Future 及逐项成功状态；登录失败再试、登出再登录复用静态准备，业务会话仍按原规则清除。刷新后的新文档可复用 HTTP 字节缓存，但仍需本次代码加载和字体注册，不能持久化 ready 标记跳过这些动作。gate 暴露只读验收标记 `window.__adminWorkspaceReady` 与 `window.__adminPreparationState`（idle/preparing/ready/failed），不改变产品路由语义。测试落点：`pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::admissionStartsPreparationOnce`、`::businessBuilderNotCalledBeforeReady`、`::preparingShowsSpinnerAndText`、`::failureShowsRetryAndResumes`、`::readyEntersWithoutFixedDelay`、`::deniedOrExpiredNeverEnters`、`::deepLinkKeepsTargetAfterReady`；首个登录帧顺序由 `admin_app_font_theme_test.dart::firstLoginFrameWaitsForManifestBeforeAdminRoutes` 覆盖。

### 3. 全量静态清单与非阻塞调度

浏览器环境接入固定在`lib/admin/loading/admin_preparation_environment.dart`的条件导出及其`_web.dart`/`_stub.dart`实现：Web通过`dart:js_interop`读取真实`document.baseURI`，VM测试注入文档base；同一适配提供准备状态及阶段时间的只读浏览器标记。`loadAdminWebFontManifest`和`loadAdminRuntimeAssetManifest`默认从该文档base解析稳定清单URL；解析后的manifest以其实际URL解析相对资源，不能从路由目录猜测部署根。`admin_resource_queue_test.dart::nestedDeepLinkUsesDocumentBase`固定嵌套归档输入；`deepLinkRetry`再核对真实网络请求。

`_AdminAppState`在登录builder的首个可用帧后启动唯一后台Future，不能在manifest bootstrap帧或登录Widget首次构建前提前启动。确定性Widget测试`admin_loading_flow_test.dart::backgroundStartsAfterLoginReadyBeforeAdmission`检查首帧前零调用、首帧后准入前一次启动；`loginEntryLoadsOnlyRequiredResources`只限制首屏前的资源，首屏后须允许完整后台准备。`admin_workspace_gate_test.dart::admissionStartsPreparationOnce`改为检查准入将剩余资源标为必需并复用该Future；不再断言准入前零准备。Web适配记录`__adminLoginReadyAt`、`__adminPreparationStartedAt`和已有准备状态/ready标记，浏览器用同一文档的时钟区分首屏前后。

协调器分阶段完成字体分片下载注册、静态图片等资源下载、业务代码加载，阶段之间不重叠；每批字体与静态请求均最多2。`admin_page_bindings.dart::loadAllBusinessCode`按既有七条路径逐批调用loadLibrary并让出事件循环；`web/flutter_bootstrap.js`的既有deferred loader增加最多2个在途script的待执行队列，依赖part也经同一上限，保留在途去重、CSP nonce和现有SDK重试参数，不叠加自动重试。`browser_load_acceptance.dart::preparationDownloadConcurrency`对实际release记录三阶段全部资源请求的开始/结束，验证合计峰值最多2，不能用七个loadLibrary的调用数推断实际part并发。

新增`pandora_actions/lib/admin/loading/`内的准备协调器、静态资源队列及Web适配：`admin_workspace_preparation_controller.dart`（状态机/同版本Future/retry）、`admin_static_resource_queue.dart`（并发2、分批、成功项复用）及`admin_workspace_preparation_gate.dart`（loading/error/ready视图）。构建生成确定的全量运行时清单：本次选择引擎及配套资源、全部管理端代码、完整去重字库、管理端运行时全部静态图片/图标和其他资产；不包括备用引擎、原生入口、source map/诊断产物、压缩副本的重复下载、私有头像或业务数据。清单引用、摘要及内容版本与实际release产物闭合。登录首屏已成功的资源计为完成，不重复处理；所有清单必需项完成后才ready，不能漏掉非当前页面资源。

登录真实可用后自动启动全量准备，后台网络最多并发2，支持时用低优先级提示，注册和代码执行分批让出。下载缓存、代码加载及字体注册分别记状态，URL/资源身份和在途Future去重，不能仅靠unawaited称为非阻塞。鉴权请求和登录输入始终可运行，必要登录文字资源优先；未登录时页面hidden、省流或断网可暂停后台项。准入成功后全量剩余项成为必需项，页面可见时继续，不能因saveData无限等待；隐藏页可暂停，返回前台继续。失败后仅通过明确恢复或用户重试续做未完成项，不定时忙重试，不重下载或注册已完成项。资源失败与鉴权失败独立呈现。

本方案明确不再以“当前页先就绪、其他页访问时再补齐”作为业务区进入路径。关口完成后全部页面代码、完整字体及静态资产已准备；只保留各页原有业务数据读取、授权、局部加载与失败展示，不合并成启动时全量业务预取。

### 4. 引擎内容版本和缓存

扩展build-admin-web.sh的构建后处理及precompress_admin_web.py清单：为CanvasKit文件组按相对路径及内容生成稳定哈希目录，bootstrap的canvasKitBaseUrl指向同源目录；组内JS/Wasm等相对引用保持一致。SDK选型仍决定只下载当前引擎，不预取其他渲染器。Dart2JS主程序和每个part分别按各自最终未改写字节计算完整SHA-256，放到code/<自身SHA-256>/<原文件名>，不使用整个代码组哈希：主程序变化不改变未变part地址。bootstrap内嵌本构建原始part文件名到自身哈希URL的精确映射，并把entrypointBaseUrl设为主程序自身哈希目录。self.dartDeferredLibraryLoader(uri,success,failure,loadId,priority)仅接受映射中本构建的part：解析URI、拒绝非同源、fragment、越界或未知文件名；query仅允许当前SDK内建的单一dart2jsRetry=1/2/3，保留该已验证重试参数到目标URL，拒绝其它参数；队列不再叠加自动重试，查映射后用script标签加载相应同源独立哈希URL，load/error分别调用success/failure。无需修改Dart2JS脚本文本；SDK仍核验分块注册hash，错误内容不能仅凭script.onload放行。同一目标URL共享在途script，失败清除在途以供显式重试，保留CSP nonce和优先级支持；所有part间依赖也走此钩子。构建校验原始名称唯一、摘要和引用匹配；bootstrap、主程序及各part映射、全量准备清单、压缩清单逐项闭合，缺失映射或不兼容钩子明确失败。钩子及未来SDK协议变化由实际deferred示例和错误输入测试验证，不能静默放行。不能假定当前SDK具备未来版本的内容哈希开关，不能混用与deferred不兼容的选项。

AdminWebConfig扩展已验证内容版本路径的immutable策略，稳定HTML/bootstrap/清单仍no-cache+ETag。资源缺失包括版本目录必须404，禁止SPA回退。更新/回滚由新入口完整选择资源版本；仍在准备的旧文档找不到已下线旧分块时明确报错并提供普通刷新，不覆盖成新版同名文件、不引入强制整页自动重载丢失输入。无SW，浏览器驱逐缓存不视为永久存储承诺。

### 5. 图片、分阶段测量与验证

登录可见图片优先，登录可用后清单中所有管理端静态图片全部下载缓存，不等滚动或打开页面。关口只要求图片字节成功取得，不要求全部提前解码并永久驻留内存；实际显示继续复用Flutter ImageProvider缓存，维持尺寸、失败替代及布局。头像及业务图片按原授权和数据流程读取，不能为了全量准备枚举人员。本次图片保留稳定逻辑asset key和assetBase及现有ETag/304策略；FontManifest和字体保持独立内容版本路径。图片变化不改字体URL，字体变化不改图片URL；仅引擎组及各代码文件新增哈希路径，不为此重写全部图片资源清单。

复用tool/browser_load_acceptance.dart扩展同条件基线、分阶段流量、真实交互及切换检查。记录登录可用、鉴权完成、全部下载完成、代码加载/字库注册完成、业务页面真实可用各时间点与传输/执行耗时。冷暖各至少5次，登录可用中位数和最慢值均须降低；业务页可用时间单独对照，不能用登录提速冒充。原16 MiB上限保留：从本次启动到工作区可用累计的必需静态响应编码后正文不超过16,777,216字节，不能按登录后后台流量排除。预算超限须继续做字体分片去重、压缩及代码精简，不扩大预算或跳过全量准备条件。

关口资源预算如下（均为实际传输编码后的正文；分类目标可在总量内调配，16 MiB总上限及初始字体512 KiB上限不变）：

| 资源类别 | 规划分配（字节） | 缩减与核对方式 |
| --- | ---: | --- |
| 登录初始全部字体族 | 524,288 | 登录及准备页固定文案；同时核对identity和各发布编码合计。 |
| 其余完整字库规范分片 | 10,485,760 | 源cmap不重叠分区、候选URL归并，仅hinting字重复，WOFF2；不再下载重复完整字体。 |
| 当前选中CanvasKit及配套 | 3,145,728 | 只计本次选择的引擎，保留预压缩。 |
| 全部管理端主程序及part | 2,097,152 | release去未使用代码、拆包和预压缩；全部分块合计。 |
| 静态图片、清单、入口脚本等其他资源 | 524,288 | 清单全覆盖，去重并预压缩；不含业务响应。 |
| 合计 | 16,777,216 | 从本次启动累计至工作区可用，登录和后台准备都计入。 |

2026-11-28本机只读体积探查：17,773,244字节源TTF保持全cmap和变量轴直接WOFF2编码为7,783,292字节；现有本机构建main.dart.js gzip为1,123,187字节，默认CanvasKit JS+Wasm gzip合计2,938,605字节，chromium组合为2,086,406字节（实际只取所选一组），5张静态图片identity合计41,053字节。完整WOFF2仅作为压缩参考在内存生成，不作为新增发布文件；这些不是尚未实现的新分片产物验收值。它说明旧422份重叠候选合计38,569,608字节不应直接作为新方案字库体积。实施第一步必须实测新规范分片及完整release清单各编码正文之和，验证分片开销仍落在表内并保持字形/字重；超限先调整分片分区、去重和压缩，再继续集成，不以风险记录代替预算通过。

新增计划内--baseline读取旧结果，--scenario-case选择下表动作，--version-switch-script执行明确配置的隔离候选环境切换，严禁默认修改线上。统一命令模板（在pandora_actions目录）：dart run tool/browser_load_acceptance.dart --login-url "$WEB_ORIGIN/admins/login" --page-url "$WEB_ORIGIN/admins/org" --chrome "$CHROME" --image-version "$IMAGE_VERSION" --login-script "$LOGIN_SCRIPT" --page-marker "$PAGE_READY_EXPRESSION" --runs 5 --down-kbps 20000 --up-kbps 10000 --latency-ms 40 --cpu-throttle 1 --scenario-case <case> --out build/perf/<case>。这些环境输入缺少即报用法错误；page-marker检查实际页面数据及字体完成，不使用根首帧代替。下列具名函数待实施，不能宣称现有工具已支持。

| case / 具名函数 | 具体动作和可观察断言 |
| --- | --- |
| login_entry / loginEntryResources | 从冷缓存登录首屏持续观察到全量准备完成：首屏只取登录必需资源，随后完整静态准备；全程只请求选定的一套引擎，无隐藏页业务API或重复字体。 |
| starts_after_ready / backgroundStartsAfterReady | 延迟准备响应，确认登录可用前无全量下载、之后无需点击自动下载全部清单项、加载代码及注册字库；输入、提交正常。 |
| preparation_concurrency / preparationDownloadConcurrency | 按CDP请求起止统计字体、静态资源、代码三阶段；上一阶段结束不晚于下一阶段开始，合计在途峰值不超过2，三类均有真实请求。按统一模板传 `--scenario-case preparation_concurrency`。 |
| preparation_reuse / preparationReusesInFlight | 分别延迟资源和鉴权，测试快登录、慢登录、登录失败再试及暖缓存，鉴权独立开始，同版本只一份任务，成功项不重传、不重复注册，无隐藏页创建。 |
| failure_save_data / preparationFailureAndResume | 对必需资源注入失败和断网，再模拟hidden/saveData；登录保持可用，失败有重试；准入成功后省流不无限暂停，前台恢复只续做未完成项，不进入业务区或忙重试。 |
| workspace_gate / workspacePreparationGate | 人为分别延迟代码、字体注册和静态图片，准入成功后均停在小幅循环动画及“正在准备工作区”，无业务Widget/API；全部完成才进入，预先ready无固定等待，准入拒绝/会话失效不进入。 |
| font_business_coverage / `pandora_actions/tool/browser_load_acceptance.dart::adminFontBusinessCoverage` | 真实AdminApp浏览器（非字体探针）：用实际登录表单提交并等待`window.__adminWorkspaceReady`；依次打开人员详情（验收数据含U+3400罕见字）、组织查找输入、审计长文本、Tooltip及共享人员页。断言罕见字正确显示、页面实际字重角色（pageTitle 700/section 600/body 400/dense 400）使用manifest fallback、同一TextField在打开/关闭详情与Tooltip期间保留值/selection/焦点、IME composing/commit后值保持且不新增字体下载/注册；以同一AdminApp完整字体参考构建的同路由/账号/视口截图裁剪对照。不得用`scripts/check_web_fonts_browser.py`探针结果替代本业务断言。 |
| deferred_login / deferredLoginResources | 真实release首屏无全部业务part；登录可用后无需访问便loadLibrary全部业务分块，不创建隐藏页控制器或订阅。 |
| deep_link_retry / deepLinkRetry | 自动恢复会话后分别刷新org及goals/archive；准备失败可重试，未完成不渲染业务页；完成进入原目标，未准入仍原拒绝流程，返回及页面操作保持。 |
| static_images / allStaticImagesPrepared | 隐藏业务区域图片不等滚动即全部下载缓存，准备完成后首次显示复用缓存、原尺寸和失败替代；无需全部解码驻留。 |
| private_images / privateImageAuthorization | 未登录及后端拒绝时无隐藏业务枚举，无私有头像进入清单或公共immutable。 |
| compare_baseline / compareBaseline | 同条件旧新版本冷暖各5次，单列登录、鉴权、全量准备、业务可用及各阶段字节；登录中位和最慢降低，16 MiB包含全部关口资源，快慢登录及会话恢复均有数据。 |
| warm_cache / warmContentCache | 正常缓存刷新，版本引擎/字体/part正文直接复用，入口重校验；新文档仍完成本次代码加载及字库注册才进入，不凭旧ready标记放行。 |
| versions / versionSwitchAndRollback | 在v1尚有未下载part的准备阶段保留登录输入，通过明确配置切v2，使旧part404；确认明确失败、保留原输入且不自动重载，不展示半准备业务页；普通刷新选v2完整链，再切回v1复核。正常完成关口的业务页不人为制造未加载业务part。 |
| private_missing / privateAndMissingCache | 私有及不存在版本资源保持原授权/缓存，404无长期缓存。 |

字体探针扩展font_full_preparation：核对初始小字库、后台全量下载、全部注册三个阶段及关口状态；使用fontGlyphCoverageAndWeights对照完整源cmap、zh-CN/en-US、浅深和100–900字重。font_first_dialog_and_repaint仅运行`scripts/check_web_fonts_browser.py`生成的`.dart_tool/web_font_probe`，通过`window.setFontProbeField`操作探针自己的TextField，并通过`window.showFontProbeDialog`打开探针自己的对话框；它只检查探针输入框/对话框的罕见字显示、同一Text/TextField实例在注册后的原位重排及值/selection/焦点保持，不打开真实人员详情、组织查找、审计长文本、Tooltip或共享人员页。上述三个探针只是底层字体机制证据，不能单独满足真实业务场景；真实人员详情、组织查找、审计长文本、Tooltip、共享人员页及同一TextField/IME只由真实AdminApp的`pandora_actions/tool/browser_load_acceptance.dart::adminFontBusinessCoverage`断言：实际登录、等待关口ready后打开上述真实页面/输入框，并检查罕见字、实际业务字重角色、同一TextField的value/selection/focus/IME和完整字体参考构建对照。真实AdminApp自定义textTheme的100/400/700/900四档轴及每个TextStyle的primary+fallback由`admin_app_font_theme_test.dart::fourWeightAxisUsesManifestFallback`等真实主题测试断言；业务浏览器不伪造不存在的100/900业务控件，探针的100–900像素结果只作机制证据。测试先区分下载、注册、通知和文字缓存问题，再验证整体准备，避免用提前下载掩盖重绘缺陷。不新增SPEC文本检查器或额外CI流程。

## Risks / Trade-offs

- 全量就绪关口会把快速登录、自动恢复会话或慢网的剩余准备时间集中到业务页之前；记录实际等待，不将登录快解释为所有路径更快。
- 全量字库及代码可能挑战16 MiB传输预算和字体内存；实施前先做release字体注册/分片去重与完整包测量，保留全部字形、字重、预算和验证能力，发现无法同时满足时明确报告实际数据。
- 后台字体注册及JS执行可能形成CPU长任务；小批次调度并实测登录输入/鉴权延迟，图片不全量解码驻留。
- 省流、隐藏、断网及失败需区分后台暂停与准入后必需准备，避免无限等待和重试风暴。
- 旧文档准备期间可能跨版本遇到404；保留输入、明确错误及普通刷新，不新增多版本部署框架。
