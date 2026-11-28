# Test Plan

## frontend--client-entrypoints

### Requirement: 管理端以发布构建加载当前页面所需资源

#### Scenario: 登录页首次进入

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::loginEntryLoadsOnlyRequiredResources
- Assertion scope: 登录首屏仅等待登录必需的release资源及选中引擎，无全工作区等待、隐藏页业务请求、备用引擎或重复字体。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 登录可用后一次性准备完整工作区静态资源

#### Scenario: 登录首屏后后台全量准备

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::backgroundStartsAfterReady
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::startsAfterLoginReadyAndPreparesAllResources
- Assertion scope: 登录可用前无全量下载，可用后无需点击便完成清单全部静态资源、代码加载与完整字库注册；网络并发最多2且分批执行，登录输入提交不阻塞，无隐藏页业务API。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 登录复用正在进行或已完成的准备

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::preparationReusesInFlight
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::reusesInFlightAndCompletedResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::authenticationRunsAlongsidePreparation
- Assertion scope: 快速/慢速登录、失败再试及暖缓存共用同版本准备Future和成功状态；鉴权独立开始，在途去重，成功项不重复传输或注册，代码加载不创建业务页。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 准备失败或后台暂停后恢复

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::preparationFailureAndResume
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::failurePauseResumeAndRequiredPreparation
- Assertion scope: 断网、失败、hidden、省流均不破坏登录；暂停后仅续做未完成项；准入成功且前台可见时省流不阻止必需准备，失败有明确重试且不忙循环或无限动画，未就绪不进业务区。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 工作区渲染前通过统一准备关口

#### Scenario: 登录成功而资源尚未就绪

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::workspacePreparationGate
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::waitsForCodeFontsAndStaticAssetsBeforeBusinessBuild
- Assertion scope: 分别延迟代码加载、字体注册和静态资源，显示小幅循环动画及“正在准备工作区”，无业务Widget构建或读取；全部完成后自动进入目标，首次业务弹窗不需按字补充。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 资源先就绪或准入不通过

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::workspacePreparationGate
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::readyEntersImmediatelyButDeniedOrExpiredNeverEnters
- Assertion scope: 准备先完成时准入通过直接进入，无固定动画时长；登录失败、准入拒绝、会话失效即使静态已ready也不展示业务内容。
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
- Assertion scope: 会话恢复、组织/归档深链先过全量关口；慢或失败时不创建半准备业务页，明确重试；成功保留原目标、准入、返回及原页面操作，不跳首页。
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
  - [ ] scripts/check_web_fonts_browser.py::font_first_dialog_and_repaint
- Assertion scope: 同浏览器/网络/CPU/视口/账号数据，旧新冷暖各至少5次；登录中位及最慢改善；分别记录登录、鉴权、全量下载注册、业务可用及字节；关口必需静态正文总和不超过16,777,216字节（从本次启动累计，包含登录及全量准备，不将后台传输排除），登录可操作、业务页无提前渲染、首次弹窗不缺字、暖正文复用。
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

## standard--self-contained-build

### Requirement: Web 字体按实际字形需求加载

#### Scenario: 首屏与后续动态文字

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_full_preparation
  - [ ] scripts/ci/tests/test_web_fonts.py::initialThenFullBackgroundFontPreparation
  - [ ] scripts/ci/tests/test_web_fonts.py::disjointShardCoverageAndBudget
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 首屏只取小字库，登录可用后后台下载注册完整字库且登录可操作；业务及首次弹窗展示前全部字形已注册，规定字重正确，无公网请求、无关闭重开。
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
- Assertion scope: 员工端/注释/隐藏页文字新增不扩大初始字库；FontManifest首屏全部族在identity及各发布编码分别不超512 KiB，其他字仍同源可显示。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 缺字映射和字重保持

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_first_dialog_and_repaint
  - [ ] pandora_actions/test/admin/loading/admin_font_preparation_test.dart::allFontsRegisteredBeforeFirstDialog
  - [ ] pandora_actions/test/admin/loading/admin_font_preparation_test.dart::fontChangeRepaintsOpenTextAndPreservesEditing
  - [ ] scripts/ci/tests/test_web_fonts.py::dynamic_missing_glyph_weights
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 全量准备后首次弹窗、人员查找、原生搜索、富文本/SelectableText/Tooltip/长文本和IME输入包含罕见源字符时无需再按字下载注册；源字形及100–900轴、浅深保持；另在登录页或独立字体探针表面延迟注册，验证同一文字实例自动重排、光标和值不变（不在关口前打开业务弹窗），无需重开、无重复字体。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

### Requirement: 引擎及代码分块使用实际内容版本

#### Scenario: 相同引擎跨业务版本复用

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::unchanged_engine_reuses_hash
  - [ ] scripts/ci/tests/test_web_fonts.py::full_source_coverage_and_native_unchanged
  - [ ] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks::test_complete_registrant_passes
  - [ ] python scripts/ci/check_android_plugin_registrant.py --project pandora_actions --apk pandora_actions/build/app/outputs/flutter-apk/app-release.apk
- Assertion scope: 仅业务变更不改引擎URL，业务组按内容变更；字体和图片URL互不联动，最终引用闭合、APK字体及插件保持。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

#### Scenario: 引擎升级及独立分块入包

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::changed_bundle_has_closed_references
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::completePreparationManifestMatchesRuntimeAssets
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources
- Assertion scope: 引擎/代码内容变动换组URL，主程序/part/bootstrap/全量清单闭合、压缩解码一致；清单覆盖全部管理端运行时静态资源，排除备用引擎、原生/诊断文件、压缩重复副本、私有和业务数据；缺失混版阻断发布；真实浏览器从登录首屏到全量准备完成只请求当前选用的一套引擎。
- Coverage note: 具名测试与工具扩展均待实施；当前不声明已执行或覆盖完成，实施后按实际断言确认映射。

## 运行参数

浏览器具名检查按design第5节case及完整命令执行；compareBaseline提供旧版结果，versionSwitchAndRollback提供隔离候选环境的切换脚本，不默认改线上。字体使用现有探针扩展font_full_preparation、font_first_dialog_and_repaint及fontGlyphCoverageAndWeights，命令为python scripts/check_web_fonts_browser.py --web-dir "$WEB_BUILD" --chrome "$CHROME"；输入固定、失败非零退出。以上case及新参数均待实施，不假定旧工具已有。
