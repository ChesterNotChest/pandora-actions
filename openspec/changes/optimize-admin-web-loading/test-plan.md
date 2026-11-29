# Test Plan

## frontend--client-entrypoints

### Requirement: 管理端以发布构建加载当前页面所需资源

#### Scenario: 登录页首次进入

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::loginEntryLoadsOnlyRequiredResources
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::firstLoginFrameWaitsForManifestBeforeAdminRoutes
- Assertion scope: 登录首屏仅等待登录必需的release资源及选中引擎，无全工作区等待、隐藏页业务请求、备用引擎或重复字体。AdminApp在首个登录帧前完成`web-fonts.json`读取和`AdminWebFontManifest`建立；未就绪只显示`admin-font-manifest-loading`/`admin-font-manifest-retry`，不构建MaterialApp.router；首个登录帧路由为`AdminLoginGate`（有runtime时为共享登录页），不构建业务路由或读取业务数据。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 登录可用后一次性准备完整工作区静态资源

#### Scenario: 登录首屏后后台全量准备

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::backgroundStartsAfterReady
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::startsAfterLoginReadyAndPreparesAllResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::backgroundStartsAfterLoginReadyBeforeAdmission
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::admissionStartsPreparationOnce
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::preparationDownloadConcurrency
- Assertion scope: 登录可用前无全量下载，可用后无需点击便由AdminApp持有的唯一`AdminWorkspacePreparationController.ensurePrepared()`启动并完成清单全部静态资源、代码加载与完整字库注册。`backgroundStartsAfterLoginReadyBeforeAdmission`以受控首帧/准备Future和未登录session断言首帧前零调用、首帧后准入前一次启动；`admissionStartsPreparationOnce`断言准入只标必需并复用该Future、没有第二次准备。真实release的`preparationDownloadConcurrency`按CDP请求开始与结束记录，从登录可用到全量ready统计字体分片、静态资源、业务part的合计在途数最多2，且三类实际均有请求；分别统计字体、静态资源、代码阶段的请求窗口，断言上一阶段结束不晚于下一阶段开始，不能只验证静态图片队列。登录输入提交不阻塞，无隐藏页业务API；路由builder不自行触发下载。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 登录复用正在进行或已完成的准备

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::preparationReusesInFlight
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::reusesInFlightAndCompletedResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::authenticationRunsAlongsidePreparation
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::preparationControllerReusesInFlight
- Assertion scope: 快速/慢速登录、失败再试及暖缓存共用同版本准备Future和成功状态；鉴权独立开始，在途去重，成功项不重复传输或注册，代码加载不创建业务页。同一浏览器文档的AdminApp只持有一份`AdminWorkspacePreparationController`/Future，重复准入或页面重建不新建第二份。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 准备失败或后台暂停后恢复

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::preparationFailureAndResume
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::failurePauseResumeAndRequiredPreparation
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::failureShowsRetryAndResumes
- Assertion scope: 断网、失败、hidden、省流均不破坏登录；暂停后仅续做未完成项；准入成功且前台可见时省流不阻止必需准备，失败有明确重试且不忙循环或无限动画，未就绪不进业务区。`AdminWorkspacePreparationGate`的错误态只显示明确错误和`retry`，重试调用`controller.retry()`并复用成功项。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 工作区渲染前通过统一准备关口

#### Scenario: 登录成功而资源尚未就绪

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::workspacePreparationGate
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::waitsForCodeFontsAndStaticAssetsBeforeBusinessBuild
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::businessBuilderNotCalledBeforeReady
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::preparingShowsSpinnerAndText
- Assertion scope: 分别延迟代码加载、字体注册和静态资源，显示小幅循环动画及“正在准备工作区”，无业务Widget构建或读取；全部完成后自动进入目标。本场景只验证关口放行顺序，首次业务弹窗字形归`缺字映射和字重保持`场景，不能由本场景或字体探针代替。落点为`AdminRoutes.router`的业务`GoRoute.builder`调用`AdminWorkspacePreparationGate.build`，ready前不得执行`AdminPageBindings.build`；不得用redirect或隐藏业务路由替代gate；loading态使用稳定key `admin-workspace-preparing`且只有小幅循环动画与“正在准备工作区”，错误/重试使用`admin-workspace-preparation-error`/`admin-workspace-preparation-retry`。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 资源先就绪或准入不通过

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::workspacePreparationGate
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::readyEntersImmediatelyButDeniedOrExpiredNeverEnters
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::readyEntersWithoutFixedDelay
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::deniedOrExpiredNeverEnters
- Assertion scope: 准备先完成时准入通过直接进入，无固定动画时长；登录失败、准入拒绝、会话失效即使静态已ready也不展示业务内容。gate ready时直接调用原业务builder；拒绝/失效路径不调用builder、不创建业务页；首个登录帧与已登录深链的gate语义一致。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 管理端页面代码分块并保持路由行为

#### Scenario: 登录不下载全工作区代码

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::deferredLoginResources
  - [ ] pandora_actions/test/admin/loading/admin_deferred_routes_test.dart::loginThenLoadsAllBusinessCodeWithoutCreatingPages
- Assertion scope: 真实release的登录首屏无独立业务part；随后无需页面访问即loadLibrary全部七条业务路径的分块，无普通引用拉回完整实现、隐藏页创建、控制器、订阅及业务读取。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 已登录深链与加载失败

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::deepLinkRetry
  - [ ] pandora_actions/test/admin/loading/admin_deferred_routes_test.dart::restoredSessionAndDeepLinksUsePreparationGate
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::nestedDeepLinkUsesDocumentBase
  - [ ] pandora_actions/test/admin/loading/admin_workspace_gate_test.dart::deepLinkKeepsTargetAfterReady
- Assertion scope: 会话恢复、组织/归档深链先过全量关口；慢或失败时不创建半准备业务页，明确重试；成功保留原目标、准入、返回及原页面操作，不跳首页。`nestedDeepLinkUsesDocumentBase`注入页面URL `/admins/goals/archive` 与文档base `/admins/`，断言字体/运行时清单及其相对资源解析到 `/admins/...` 而非 `/admins/goals/...`；`deepLinkRetry`在真实浏览器刷新该嵌套路径并核对实际清单请求URL。刷新/深链复用`AdminRoutes.router`的同一gate，ready前不调用业务builder，也不通过redirect丢原目标。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 图片及可见资源渐进下载

#### Scenario: 静态图片全量缓存后按原流程显示

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::allStaticImagesPrepared
  - [ ] pandora_actions/test/admin/loading/admin_image_loading_test.dart::allStaticImagesCachedWithoutDecodingEverything
- Assertion scope: 登录可见图片优先；隐藏区域静态图片不等滚动即全量下载缓存并计入关口，未下载不能ready；无需全部解码驻留；显示复用缓存，保持布局及失败替代。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 私有资源不被预取扩大

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::privateImageAuthorization
  - [ ] pandora_actions/test/admin/loading/admin_image_loading_test.dart::privateResourcesExcludedFromPreparation
- Assertion scope: 未登录/无权限时不枚举隐藏业务数据；私有头像不进入静态关口或公共缓存，原授权及缓存规则保持。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 首屏优化使用同条件前后对照

#### Scenario: 登录提速与工作区完整准备分别验收

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::compareBaseline
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::workspacePreparationGate
- Assertion scope: 同浏览器/网络/CPU/视口/账号数据，旧新冷暖各至少5次；登录中位及最慢改善；分别记录登录、鉴权、全量下载注册、业务可用及字节；关口必需静态正文总和不超过16,777,216字节（从本次启动累计，包含登录及全量准备，不将后台传输排除），登录可操作、业务页无提前渲染、暖正文复用。首次业务弹窗缺字的真实断言归属`缺字映射和字重保持`场景，本场景只做同条件计时/字节对照，不重复映射该业务断言，也不以字体探针替代。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

## standard--backend-admin-web-hosting

### Requirement: 内容版本静态资源直接复用浏览器缓存

#### Scenario: 已缓存引擎和页面分块不再联网

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::warmContentCache
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsImmutable
- Assertion scope: 有效缓存内内容版本引擎、字体、代码无正文传输或强制条件请求，稳定入口重校验；新文档仍加载代码并注册字体才ready，不复用持久化ready标记。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 新版本回滚及旧分块缺失

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::versionSwitchAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsRollbackAndMissing
- Assertion scope: 在v1准备阶段切v2造成旧part404，明确失败而不进业务页、保留原输入不自动重载；普通刷新及回滚取得完整匹配引用链，无手动清缓存，缺失不长期缓存、不伪装HTML或新版同名内容。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 静态缓存不泄露私有内容

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::privateAndMissingCache
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsDoNotCachePrivateResponses
- Assertion scope: API、头像维持原授权与缓存，缺失无长期成功缓存；静态准备不建立业务数据旁路。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 稳定资源地址重校验且缓存不阻碍版本更新

#### Scenario: 同版本条件请求
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::stableAssetsRevalidateByContent
- Assertion scope: 稳定HTML、bootstrap、清单和仍稳定的图标字体对相同ETag返回304无正文；首次完整响应no-cache且正文完整。

#### Scenario: 字体目录不等于内容哈希
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::stableDirectoriesAreNotImmutable
- Assertion scope: 实际稳定MaterialIcons、CupertinoIcons及FontManifest即使在资源目录也no-cache，不因目录名添加immutable；不恢复旧TTF或引擎稳定别名。

#### Scenario: 发布和回滚均可见
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsRollbackAndMissing
- Assertion scope: 普通刷新发布/回滚后入口与各自哈希引用闭合，不手工清缓存；稳定URL内容变化返回200新正文、未变内容条件请求304；未变独立part和引擎地址保持并正常复用。

#### Scenario: 修改内容但保留文件时间戳
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::sameTimestampChangedContentInvalidatesEtag
- Assertion scope: 同时间戳不同字节时旧ETag不得304，返回新正文。

## standard--self-contained-build

### Requirement: Web 字体按实际字形需求加载

#### Scenario: 首屏与后续动态文字

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_full_preparation
  - [ ] scripts/ci/tests/test_web_fonts.py::initialThenFullBackgroundFontPreparation
  - [ ] scripts/ci/tests/test_web_fonts.py::disjointShardCoverageAndBudget
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::adminThemeAppliesManifestFallbackToEveryTextStyle
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::employeeThemeDoesNotInjectAdminFallback
- Assertion scope: 首屏只取小字库；登录可用后按manifest `shardFamilies`声明顺序把每个规范分片注册为唯一family（同一family不得承载多个分片），fallback列表顺序与manifest一致，登录/工作区只经主family+fallback的唯一管理端主题接入，员工端主题不注入这些family；全部注册成功前不ready，规定字重正确，无公网请求、无关闭重开。`font_full_preparation`/`fontGlyphCoverageAndWeights`只作为底层字体机制证据；真实业务页面/首次弹窗及100/400/700/900四档轴的归属统一放在`缺字映射和字重保持`场景，本场景不重复映射，也不以探针满足业务断言。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 构建保留全部源字体字符

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::full_source_coverage_and_native_unchanged
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 初始及分片覆盖全部源cmap和100–900轴；SDK映射不能覆盖的源字也有可达下载/注册与实际显示路径，不扩大首屏；APK声明与文件不变。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 不兼容映射阻断构建

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::invalidMappingRejectsBuild
  - [ ] scripts/ci/tests/test_web_fonts.py::outOfRangeMappingRejectsBuild
  - [ ] scripts/ci/tests/test_web_fonts.py::missingShardRejectsBuild
  - [ ] scripts/ci/tests/test_web_fonts.py::incompleteCmapRejectsBuild
- Assertion scope: 映射解析失败、越界、分片缺失或字符覆盖失败明确阻断构建，不发布缺字或公网依赖。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 字体拆分以入口可见用字为边界

#### Scenario: 非首屏文字不扩大初始字体

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::unrelated_text_does_not_expand_primary
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 登录/准备所有固定状态文案逐字在初始字集中，遗漏阻断构建；员工端/注释/隐藏页文字新增不扩大初始字库；FontManifest首屏全部族在identity及各发布编码分别不超512 KiB，其他字仍同源可显示。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 缺字映射和字重保持

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_first_dialog_and_repaint
  - [ ] pandora_actions/test/admin/loading/admin_font_preparation_test.dart::allFontsRegisteredBeforeFirstDialog
  - [ ] pandora_actions/test/admin/loading/admin_font_preparation_test.dart::fontChangeRepaintsOpenTextAndPreservesEditing
  - [ ] scripts/ci/tests/test_web_fonts.py::dynamic_missing_glyph_weights
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::adminFontBusinessCoverage
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::fourWeightAxisUsesManifestFallback
  - [ ] pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::businessWidgetsKeepManifestFallbackThroughAppThemeText
- Assertion scope: 全量准备后真实AdminApp的人员详情、组织查找、审计长文本、Tooltip、共享人员页及同一TextField/IME输入包含罕见源字符时无需再按字下载注册；源字形及100–900轴、浅深保持。真实浏览器业务覆盖由`adminFontBusinessCoverage`在实际AdminApp登录并等待关口ready后打开上述页面/输入框，检查罕见字、同一TextField的value/selection/focus/IME且无新增下载注册；100/400/700/900四档轴由`fourWeightAxisUsesManifestFallback`在真实AdminApp自定义textTheme上断言，业务浏览器只检查页面实际出现的700/600/400字重角色。`font_first_dialog_and_repaint`仅运行`.dart_tool/web_font_probe`、通过`window.setFontProbeField`/`window.showFontProbeDialog`操作探针自己的输入框/对话框，只证明同一实例/注册时序机制，不打开真实业务页面，不能替代本场景业务断言。 `businessWidgetsKeepManifestFallbackThroughAppThemeText` 检查真实人员页、按钮和详情浮层经 `AppTheme.text(context)` 取得的字级保留 manifest 的有序 fallback，并检查员工端同一入口仍无管理端 fallback。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 引擎及代码分块使用实际内容版本

#### Scenario: 相同引擎跨业务版本复用

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::unchanged_engine_reuses_hash
  - [ ] scripts/ci/tests/test_web_fonts.py::full_source_coverage_and_native_unchanged
  - [ ] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks::test_complete_registrant_passes
  - [ ] python scripts/ci/check_android_plugin_registrant.py --project pandora_actions --apk pandora_actions/build/app/outputs/flutter-apk/app-release.apk
- Assertion scope: 仅业务变更不改引擎URL，主程序及每个part按各自内容变更；只改一个part时其它字节未变的part URL必须保持；字体和图片URL互不联动，最终引用闭合、APK字体及插件保持。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 引擎升级及独立分块入包

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::changed_bundle_has_closed_references
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::completePreparationManifestMatchesRuntimeAssets
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources
- Assertion scope: 引擎配套变化更换对应引擎组哈希URL，代码变化仅更换该文件自身哈希URL，主程序/part/bootstrap/全量清单闭合、压缩解码一致；清单覆盖全部管理端运行时静态资源，排除备用引擎、原生/诊断文件、压缩重复副本、私有和业务数据；缺失混版阻断发布；真实浏览器从登录首屏到全量准备完成只请求当前选用的一套引擎。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

## 运行参数

浏览器具名检查按design第5节case及完整命令执行；compareBaseline提供旧版结果，versionSwitchAndRollback提供隔离候选环境的切换脚本，不默认改线上。真实业务字体使用`dart run tool/browser_load_acceptance.dart --login-url "$WEB_ORIGIN/admins/login" --page-url "$WEB_ORIGIN/admins/personnel" --chrome "$CHROME" --login-script "$LOGIN_SCRIPT" --page-marker "window.__adminWorkspaceReady === true" --scenario-case font_business_coverage --font-reference-dir "$FULL_FONT_REFERENCE_BUILD"`，实际登录后等待关口ready并检查人员详情/组织查找/审计长文本/Tooltip、同一TextField及IME；探针命令`python scripts/check_web_fonts_browser.py --web-dir "$WEB_BUILD" --chrome "$CHROME"`只作底层字体机制证据，不能替代上述业务场景。输入固定、失败非零退出。以上case及新参数均待实施，不假定旧工具已有。
