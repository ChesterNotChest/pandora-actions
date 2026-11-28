# Test Plan

## frontend--client-entrypoints

### Requirement: 管理端以发布构建加载当前页面所需资源

#### Scenario: 登录页首次进入

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources
  - [ ] pandora_actions/test/admin/loading/admin_loading_flow_test.dart::loginEntryLoadsOnlyRequiredResources
- Assertion scope: 加载 release 产物与所选引擎，不预先读取组织、人员、任务等登录后页面的业务数据，也不请求备用引擎或同一字体的重复副本
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 后台静态下载不阻塞当前操作

#### Scenario: 首屏优先后台随后开始

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::backgroundStartsAfterReady
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::starts_after_ready
- Assertion scope: 可用首屏之前不下载无关页面或全字体；首屏可用后自动逐步下载后续静态资源，登录表单可持续输入与提交
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 点击优先且复用预取

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::foregroundPreemptsPrefetch
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::foreground_preempts_and_deduplicates
- Assertion scope: 对应请求复用或缓存命中，未完成的当前需求优先；其他后台任务让路，外壳和原操作不被全局加载层锁定
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 后台失败和省流不阻塞

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::backgroundFailureAndSaveData
  - [ ] pandora_actions/test/admin/loading/admin_resource_queue_test.dart::background_failure_and_save_data
- Assertion scope: 当前可用内容与操作保持，后台不忙重试；纯预取可暂停，恢复可见或实际需要后按同一资源身份恢复，业务失败仍按原页面显示重试
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 管理端页面代码分块并保持路由行为

#### Scenario: 登录不下载全工作区代码

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::deferredLoginResources
  - [ ] pandora_actions/test/admin/loading/admin_deferred_routes_test.dart::login_does_not_fetch_workspace
- Assertion scope: 首屏不下载组织、人员、目标、归档、审计和任务历史的独立页面实现分块，不读取这些页面业务数据；登录可用后可后台预取静态代码
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 已登录深链与加载失败

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::deepLinkRetry
  - [ ] pandora_actions/test/admin/loading/admin_deferred_routes_test.dart::deep_link_failure_retry
- Assertion scope: 优先取得该页代码，导航外壳保持可用；失败显示该页重试，不误跳首页、不放宽准入，成功后保留原页面操作
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 图片及可见资源渐进下载

#### Scenario: 可见图片先行

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::visibleImagesFirst
  - [ ] pandora_actions/test/admin/loading/admin_image_loading_test.dart::visible_images_first
- Assertion scope: 可见图片优先，其余静态图片后台逐步下载；滚动到目标区域时复用在途或缓存，失败不遮挡无关操作
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 私有资源不被预取扩大

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::privateImageAuthorization
  - [ ] pandora_actions/test/admin/loading/admin_image_loading_test.dart::private_images_keep_authorization
- Assertion scope: 后台调度不为了取头像或图片请求隐藏业务数据，不绕过原授权与缓存规则
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 首屏优化使用同条件前后对照

#### Scenario: 真正可用且后台不拖慢交互

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::compareBaseline
- Assertion scope: 同条件下冷加载中位数与最慢值均降低；页面中文正确、首个操作可执行，暖加载复用正文；后台下载期间输入和跳转正常，分别保存首屏及后台瀑布
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

## standard--backend-admin-web-hosting

### Requirement: 内容版本静态资源直接复用浏览器缓存

#### Scenario: 已缓存引擎和页面分块不再联网

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::warmContentCache
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsImmutable
- Assertion scope: 内容版本引擎、字体与页面分块从浏览器缓存复用，没有对应正文传输或强制条件请求；入口仍检查当前版本
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 新版本回滚及旧分块缺失

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::versionSwitchAndRollback
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsRollbackAndMissing
- Assertion scope: 刷新取得同一版本引用链且无需手动清缓存；缺失文件真实返回404且无长期缓存，页面允许重试或普通刷新取得新入口，不以HTML或新版同名内容冒充旧分块
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 静态缓存不泄露私有内容

- Test/check:
  - [ ] pandora_actions/tool/browser_load_acceptance.dart::privateAndMissingCache
  - [ ] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::versionedAssetsDoNotCachePrivateResponses
- Assertion scope: API和头像维持原授权与缓存合同，缺失资源不设长期成功缓存，静态预取不建立业务数据旁路
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

## standard--self-contained-build

### Requirement: Web 字体按实际字形需求加载

#### Scenario: 首屏与后续动态文字

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_background_phases
  - [ ] scripts/ci/tests/test_web_fonts.py::initial_then_background_fonts
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 首屏不请求完整字体，当前新增字形优先取得需要的本地分片；字形与规定字重可渲染，无外部字体请求；首屏可用后其余分片自动在后台逐步补齐，不阻塞当前输入和操作
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 构建保留全部源字体字符

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::full_source_coverage_and_native_unchanged
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 首屏和分片覆盖源字体全部字符及字重轴；补字映射未覆盖的源字符也有可达的同源下载及注册路径，不强塞入首屏扩大阻塞；原生字体声明及文件不变
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 不兼容映射阻断构建

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::incompatible_mapping_fails
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 构建校验明确失败，不发布缺字或依赖公网的产物
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 字体拆分以入口可见用字为边界

#### Scenario: 非首屏文字不扩大初始字体

- Test/check:
  - [ ] scripts/ci/tests/test_web_fonts.py::unrelated_text_does_not_expand_primary
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 初始字体内容与大小不因此扩大；逐一累计FontManifest全部首屏字体族，在identity及各实际发布压缩编码下分别不超过512 KiB；后续文字仍可同源显示
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 缺字映射和字重保持

- Test/check:
  - [ ] scripts/check_web_fonts_browser.py::font_unmapped_input
  - [ ] pandora_actions/test/admin/loading/web_glyph_text_test.dart::unmappedTextRichTextAndEditingPreserveSemantics
  - [ ] pandora_actions/test/admin/loading/web_glyph_text_test.dart::sharedPeopleLookupNativeSearchAndTooltipGlyphs
  - [ ] scripts/ci/tests/test_web_fonts.py::dynamic_missing_glyph_weights
  - [ ] scripts/check_web_fonts_browser.py::fontGlyphCoverageAndWeights
- Assertion scope: 组织人员查找、分配搜索及任务历史原生输入触发未映射字下载，光标与值保持；Text/RichText/SelectableText/Tooltip及Paper/Overflow/共享登录错误字形重绘与源字体一致，100–900轴保留，无重复完整字体
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

### Requirement: 引擎及代码分块使用实际内容版本

#### Scenario: 相同引擎跨业务版本复用

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::unchanged_engine_reuses_hash
- Assertion scope: 引擎资源地址保持，业务分块按各自内容变更地址；字体路径仅随字体内容变化，图片逻辑key及稳定assetBase原样解析，图片变化不改字体URL、字体变化不改图片URL；最终镜像引用闭合，原生字体和插件注册保持
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

#### Scenario: 引擎升级及独立分块入包

- Test/check:
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::imageAndFontUrlsRemainIndependent
  - [ ] scripts/ci/tests/test_admin_web_versioned_assets.py::changed_bundle_has_closed_references
- Assertion scope: 引擎及代码组使用新内容版本；主程序、part、bootstrap和预取清单引用闭合，稳定图片与独立字体查找正确；压缩解码一致，缺失混版阻止发布，浏览器只取得选用的一套引擎
- Coverage note: 新增具名测试或原工具对应输入、断言尚待实施；浏览器项在实施时扩展原工具并固定真实参数，当前不声明已验证。

## 运行参数

浏览器具名检查均为本计划待扩展函数，按design第5节对应case和完整命令执行；compareBaseline必须提供基线结果，versionSwitchAndRollback必须提供隔离候选环境的版本切换脚本。测试源仅描述预期，不宣称原工具已有这些参数。字体具名检查由既有Python浏览器探针扩展，执行python scripts/check_web_fonts_browser.py --web-dir "$WEB_BUILD" --chrome "$CHROME"，脚本依次执行三项具名检查并在失败时非零退出；WEB_BUILD及CHROME是固定验收输入。
