# Tasks

## 0. 已完成的体积调研

- [x] 0.1 实测现有源TTF保持全部字符与变量轴的完整WOFF2参考体积，以及现有本机构建主程序、两种CanvasKit组合和静态图片大小；结果记录在design第5节预算表之后。此项完成的是现有材料的体积调研；新规范分片、完整运行时清单、CanvasKit注册及真实浏览器可用性按下列实施项验证。

## 1. 登录字库缩减与完整字体准备

- [x] 1.1 按 `standard--self-contained-build / Web 字体按实际字形需求加载 / 首屏与后续动态文字` 和 `字体拆分以入口可见用字为边界 / 非首屏文字不扩大初始字体` 修改prepare_web_fonts.py：只取登录及准备关口实际文案，首屏所有字体族在identity及各发布编码合计分别不超512 KiB；完整cmap、100–900轴、源字符不重叠规范分片（仅hinting参考字可重复）及APK字体不变。先测design第5节资源预算表，超限先调整分片/压缩，不提高预算或放行半准备业务页；实测release字体格式、family匹配和完整字库注册，运行映射中的构建及浏览器检查。
- [x] 1.2 按 `字体拆分以入口可见用字为边界 / 缺字映射和字重保持` 实现同一Web字体准备器：按manifest `shardFamilies`声明顺序把全部分片注册为distinct family、全部分片注册成功才ready。主题唯一接入落点为`pandora_actions/lib/admin/admin_app.dart`的`_AdminAppState`（首个登录帧前读取`web-fonts.json`建立`AdminWebFontManifest`，再构建`MaterialApp.router`）与`pandora_actions/lib/core/theme/app_theme.dart`的`AppTheme.of`/`AppTextStyles.of/applyTo`（每个自定义`TextStyle`显式写入主family+fallback；不能只依赖`ThemeData.fontFamilyFallback`；员工端主题不注入）。已显示文字/输入同一实例在注册后原位重排并保留值、焦点、光标和IME。实现`admin_font_preparation_test.dart`两个具名测试、`admin_app_font_theme_test.dart::adminThemeAppliesManifestFallbackToEveryTextStyle`、`::fourWeightAxisUsesManifestFallback`、`::employeeThemeDoesNotInjectAdminFallback`、`::firstLoginFrameWaitsForManifestBeforeAdminRoutes`；真实AdminApp业务浏览器归5.1，本任务不声明业务浏览器完成。后续以实际断言核对，不在本轮勾选。

- [ ] 1.3 补齐 `AppTheme.text(context)` 的主题 fallback 传递，覆盖真实人员页、行内按钮、打开后的详情浮层和员工端样式；对应 `字体拆分以入口可见用字为边界 / 缺字映射和字重保持`，运行 `admin_app_font_theme_test.dart::businessWidgetsKeepManifestFallbackThroughAppThemeText`，并由5.1验证实际业务字形。

## 2. 全量资源清单、队列及图片


- [x] 2.1 按 `登录可用后一次性准备完整工作区静态资源` 三个Scenario实现`pandora_actions/lib/admin/loading/admin_workspace_preparation_controller.dart`及`admin_static_resource_queue.dart`：由`pandora_actions/lib/admin/admin_app.dart`的`_AdminAppState`在登录页首个可用帧后调用唯一`ensurePrepared()`启动后台准备；`AdminAccessGuard` admitted后仅将剩余资源标记为必需并启动或复用同一Future，不能把准入作为后台启动前提。同文档同版本一份Future、并发2、分批执行、成功项复用、鉴权并行；hidden/省流暂停与准入后必需准备区分，失败明确重试且不忙循环。实现`test/admin/loading/admin_resource_queue_test.dart`列明队列测试及`admin_workspace_gate_test.dart::admissionStartsPreparationOnce`、`::preparationControllerReusesInFlight`、`::failureShowsRetryAndResumes`；未完成前不勾选。 2.1同时负责`admin_preparation_environment.dart`及`_web.dart`/`_stub.dart`条件适配：Web读取`document.baseURI`，字体与运行时清单加载器按此解析实际URL；落实`admin_resource_queue_test.dart::nestedDeepLinkUsesDocumentBase`并核对嵌套归档路由的清单/资源地址。`admin_loading_flow_test.dart::backgroundStartsAfterLoginReadyBeforeAdmission`固定首帧前零准备、首帧后准入前启动一次；`loginEntryLoadsOnlyRequiredResources`不再禁止首屏后的后台请求；`admissionStartsPreparationOnce`检查准入标必需且复用同一Future，不能仍断言准入前零准备。
- [x] 2.2 按 `图片及可见资源渐进下载` 两个Scenario实现完整管理端运行时清单和全部静态图片缓存；协调器/队列落在`pandora_actions/lib/admin/loading/admin_static_resource_queue.dart`并由`admin_workspace_preparation_controller.dart`汇总；私有头像及业务数据不纳入，保留稳定assetBase、ImageProvider及原布局，不要求全量解码驻留。实现`test/admin/loading/admin_image_loading_test.dart`两个具名测试及`allStaticImagesPrepared`、`privateImageAuthorization`，验证不等滚动即可完成全部静态图片；未完成前不勾选。

## 3. 页面拆包与登录后准备界面


- [x] 3.1 按 `管理端页面代码分块并保持路由行为 / 登录不下载全工作区代码` 更新`pandora_actions/lib/admin/shell/admin_page_bindings.dart`与`pandora_actions/lib/admin/shell/admin_routes.dart`的七条业务路径deferred与依赖装配，登录首屏保持最小，登录可用后随后全部loadLibrary；不创建隐藏业务页及控制器或发业务请求。实现`test/admin/loading/admin_deferred_routes_test.dart::loginThenLoadsAllBusinessCodeWithoutCreatingPages`并运行原路由`admin_routes_test.dart`回归；未完成前不勾选。 3.1同时审查`admin_backend_dependencies.dart`普通import及生产适配器，避免把完整页面拉回主包；`loadAllBusinessCode`分批loadLibrary并让出事件循环，`web/flutter_bootstrap.js`的deferred loader对全部依赖part共享最多2个在途script的队列，和协调器的字体/静态阶段不重叠。以`browser_load_acceptance.dart::preparationDownloadConcurrency`核对真实三阶段合计在途峰值，保留映射拒绝、在途去重、CSP nonce和SDK原重试参数。
- [x] 3.2 按 `工作区渲染前通过统一准备关口` 两个Scenario及 `管理端页面代码分块并保持路由行为 / 已登录深链与加载失败` 实现`pandora_actions/lib/admin/loading/admin_workspace_preparation_gate.dart`：`AdminRoutes.router`的业务`GoRoute.builder`调用gate，ready前不执行`AdminPageBindings.build`；`AdminApp`构建的`MaterialApp.router`外壳先显示`AdminLoginGate`，登录首屏可用后由唯一controller后台准备，准入后将剩余资源标记为必需并复用同一准备；loading显示小幅循环动画和“正在准备工作区”，失败显式retry，ready直接进入原目标；不得用redirect/隐藏业务路由替代gate。实现`test/admin/loading/admin_loading_flow_test.dart`对应测试及`admin_workspace_gate_test.dart::businessBuilderNotCalledBeforeReady`、`::preparingShowsSpinnerAndText`、`::readyEntersWithoutFixedDelay`、`::deniedOrExpiredNeverEnters`、`::deepLinkKeepsTargetAfterReady`，覆盖快慢登录、会话恢复、刷新、组织/归档深链、拒绝、失效及返回；未完成前不勾选。 3.2的`deepLinkRetry`须实际刷新`/admins/goals/archive`，断言清单在`/admins/`而不是路由目录下请求，并保持目标与失败重试。

## 4. 引擎、代码内容版本与托管

- [x] 4.1 按 `引擎及代码分块使用实际内容版本` 两个Scenario落实CanvasKit组、Dart2JS主程序及每个part独立SHA-256路径、bootstrap精确映射及全量清单闭合，以当前SDK deferred loader钩子加载同一版本组。实现test-plan列明的四个test_admin_web_versioned_assets.py检查，保留不变引擎复用、图片字体URL独立、缺失混版拒绝、预压缩及JAR入包校验，并按映射运行既有Android插件注册检查及实际APK dex检查。
- [ ] 4.2 按 `内容版本静态资源直接复用浏览器缓存` 三个Scenario扩展AdminWebConfig及其测试，同时执行MODIFIED“稳定资源地址重校验且缓存不阻碍版本更新”四个场景；仅内容哈希资源immutable、入口重校验、缺失404及原私有策略保持。运行warmContentCache、privateAndMissingCache和对应托管回归，暖缓存新文档仍须完成代码加载及字库注册。

## 5. 分阶段浏览器验收与交付

- [ ] 5.1 按design第5节扩展`pandora_actions/tool/browser_load_acceptance.dart`所有具名case、基线和隔离切换参数；真实AdminApp业务字体case `font_business_coverage`/`adminFontBusinessCoverage`由本任务owner（实际登录、等待`window.__adminWorkspaceReady`、人员详情/组织查找/审计长文本/Tooltip/共享人员页、同一TextField值/selection/焦点/IME、完整字体参考构建对照），先单独复现下载/注册/字体重排，再做整体准备；`scripts/check_web_fonts_browser.py`的`font_full_preparation`/`font_first_dialog_and_repaint`只作为底层字体机制证据，不能替代业务case。versionSwitchAndRollback在v1尚未ready时切版并触发旧part404，保留输入、明确失败、不自动重载或进入半准备业务页；刷新及回滚引用闭合。更新原工具参数/策略测试，不新增SPEC检查器或CI流程；未完成前不勾选。
- [ ] 5.2 按 `首屏优化使用同条件前后对照 / 登录提速与工作区完整准备分别验收` 执行最终镜像旧新冷暖各至少5次，固定环境；登录冷中位及最慢均降低，单列鉴权、全部下载注册、业务可用及字节；16 MiB含全部关口资源，独立检查首次弹窗字形及登录输入。完成相关Flutter、字体构建和托管回归，实际断言核对后再勾test-plan映射。

## Workflow follow-up

- 本次仅修订计划；用户要求实施后进入apply，不提前勾选任务。
- 计划语义已变更，原review不再适用，须对本次完整计划重新独立审查后实施。
- 实施后按既有要求提供交互截图供用户审核，通过后提交；完成官方verify、主规格同步、测试映射维护和归档。

## 归档收尾（历史任务处置）

本 change 按“部分满足、已被后续实现替代”归档。当前仍成立的行为选择性同步至主规格及 test-plan 映射，未执行的验收保持未勾选：

- 1.3：后续已合入 dev 的实现补齐了 `AppTheme.text(context)` 的 fallback 传递及 `admin_app_font_theme_test.dart::businessWidgetsKeepManifestFallbackThroughAppThemeText`；保留未勾选作为历史任务记录，本轮不声称已重新执行其验收。
- 4.2：内容哈希引擎/代码/字体 immutable、稳定入口/清单重校验、缺失 404 不长期缓存已由后续托管实现与主规格“内容版本静态资源直接复用浏览器缓存”等条款承载；原任务列出的完整暖缓存/私有策略/回滚回归未在本轮重跑，不补勾。
- 5.1：浏览器工具已接入 `loginEntryResources`、`backgroundStartsAfterReady`、`preparationDownloadConcurrency`、`preparationReusesInFlight`、`preparationFailureAndResume`、`workspacePreparationGate`、`deferredLoginResources`、`allStaticImagesPrepared`、`privateImageAuthorization`、`adminFontBusinessCoverage`、`deepLinkRetry`、`warmContentCache`、`privateAndMissingCache` 等具名 case，但 `compareBaseline` 与 `versionSwitchAndRollback` 未实现，真实业务字体参考构建对照与最终镜像切换未执行；保留未完成记录，不把工具接入冒充验收执行。
- 5.2：最终镜像旧新同条件冷暖各至少 5 次、分阶段字节与 16 MiB 关口对照未执行；design/proposal 中的预算与测量数据仅为当时规划/历史依据，不作为本轮实测结论。现有主规格中的预算与浏览器验收条款保留原样，不追加未验证的新承诺。
- 本 change delta 中“首屏优化使用同条件前后对照”要求及对应 `compareBaseline`/`versionSwitchAndRollback` 验收承诺随部分满足归档跳过，未写入主规格；其余实际成立行为已按当前代码基线选择性合入三个主规格。
