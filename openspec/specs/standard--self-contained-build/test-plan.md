# standard--self-contained-build Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 构建产物不依赖运行时外部网络

#### Scenario: 隔离网络中加载管理端

- Test/check:
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::惰性 gstatic 字符串不算外部请求，useLocalCanvasKit=true 时通过`
  - [X] `manual browser acceptance: open the admin web build with public network blocked and verify the page renders`
- Assertion scope: 静态产物审计确认 `useLocalCanvasKit=true`，外部域名只出现在惰性兜底字符串中；人工验收在本地静态服务上用断网浏览器打开真实管理端 release 产物，检查登录页首屏渲染、CanvasKit/中文字体/入口脚本从 `/admins/` 本地加载，以及外部域名不可达。
- Coverage note: 该人工验收只映射管理端登录页首屏与首屏资源；未覆盖登录后的业务页面、真实生产镜像、真实凭据或生产网络环境。没有自动化断网浏览器加载测试；`tool/browser_load_acceptance.dart` 需要最终镜像、真实登录脚本和凭据。静态审计本身不能证明页面完整渲染。

#### Scenario: 运行时无外部请求

- Test/check:
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::index.html 的资源属性指向外部地址时判失败`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::manifest 图标指向外部地址时判失败`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::引导脚本把 CanvasKit 指向外部地址时判失败`
  - [X] `pandora_actions/test/entrypoints_test.dart::入口页面使用基础路径占位符且不引用外部域名`
  - [X] `pandora_actions/test/entrypoints_test.dart::管理端引导脚本使用产物内置渲染引擎且含构建占位符`
- Assertion scope: 构建产物/source 中真实会发起请求的位置不得指向外部域名；引导脚本固定本地 CanvasKit，入口页不引用外部资源。
- Coverage note: 这是静态资源引用审计，不是运行中抓包；员工端 APK 运行期网络请求没有对应的自动捕获测试。

#### Scenario: 服务端除报告生成外不依赖外网

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_server_external_http_is_confined_to_configured_integrations
- Assertion scope: 扫描服务端主源码，外部 HTTP 客户端相关代码仅位于 `services/ExternalModelClient.java` 和 `services/holiday/JdkHolidayHttpTransport.java`；其他业务代码没有直接使用 `java.net.http`/`HttpClient`/`RestTemplate`/`WebClient`。
- Coverage note: 源码级检查不能证明所有依赖库在运行期都不访问外网，也没有在隔离网络中启动服务端处理请求。

#### Scenario: 对外请求限定于已配置集成

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_server_external_http_is_confined_to_configured_integrations
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::validOutputIsWritten
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::invalidOutputIsNotPersisted
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::upstreamFailureIsNotDegraded
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::missingConfigurationListsOnlyNames
- Assertion scope: 外部 HTTP 客户端限定为报告生成和节假日后台传输适配器；报告成功输出会写入，不合格输出/上游失败映射为 `AI_UPSTREAM_FAILED`(502)，不写报告、不用旧报告或本地规则顶替；缺配置只列出缺项名称。节假日刷新与查询隔离的行为映射见 `backend--holiday-calendar/test-plan.md`。
- Coverage note: 没有在真实隔离网络中验证 AI 调用是唯一出网路径；动态库或部署配置仍可能引入其他外部调用。

### Requirement: 渲染引擎本地化

#### Scenario: Web 构建命令显式禁用 CDN 资源

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
- Assertion scope: 读取 `scripts/build-admin-web.sh`，断言 Web 构建命令包含 `--no-web-resources-cdn`，并检查构建后 `useLocalCanvasKit:true` 与内嵌字体路径。
- Coverage note: 这是构建脚本静态检查，未实际执行一次 Web 构建；没有变异测试验证删除参数后 CI 必然失败。

#### Scenario: 原生构建不承担 Web 专属参数

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
- Assertion scope: 读取 `scripts/build-field-apk.py`，断言 APK 构建命令不含 `--no-web-resources-cdn`，且先执行官方 `pub get` 再以 `--no-pub` 构建。
- Coverage note: 只检查构建脚本；未实际构建 APK 验证 Flutter 接受该参数组合。

#### Scenario: 产物配置指向本地引擎

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::管理端引导脚本使用产物内置渲染引擎且含构建占位符`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::惰性 gstatic 字符串不算外部请求，useLocalCanvasKit=true 时通过`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::构建配置未本地化引擎时判失败`
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
- Assertion scope: 引导脚本固定本地 `canvaskit` 且不引用 gstatic；产物构建配置 `useLocalCanvasKit=true`；构建脚本检查该配置为 true，工具在 false 时判失败。
- Coverage note: 静态脚本与合成产物检查；未对真实构建产物执行工具或浏览器加载。

#### Scenario: 引擎资源随产物一同部署

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::wasmGzipMatchesSourceBytes
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::missingStaticAssetsAre404
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_three_large_resource_types_round_trip_and_are_reproducible
- Assertion scope: 已存在的 `canvaskit/canvaskit.wasm` 经 gzip 协商返回 200、`application/wasm`、解压后与源字节一致；缺失引擎资源返回 404 且不回退入口 HTML；预压缩脚本为 Wasm 生成可复现 gzip 变体。
- Coverage note: `AdminWebConfigTest` 使用临时目录和合成文件，不是最终镜像；没有从真实部署实例读取引擎文件。

### Requirement: 中文字体内嵌

#### Scenario: 无外网时中文正常渲染

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_font_covers_assigned_cjk_and_keeps_the_weight_axis
  - [X] `pandora_actions/test/entrypoints_test.dart::文字层级全部映射内嵌中文字体（避免公网字体回退请求）`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::缺少内嵌中文字体、占位符未替换、base href 不符都判失败`
- Assertion scope: 内嵌字体覆盖 U+4E00–U+9FEF 的全部已分配 CJK 统一表意文字，并保留 `wght` 100–900 轴；所有 Material 文字槽位映射到内嵌字体；产物缺失 NotoSansSC 时校验工具判失败。
- Coverage note: 字体覆盖和配置检查不能证明真实页面在断网环境渲染无豆腐块；没有断网设备/浏览器验收。

#### Scenario: 两个入口均内嵌字体

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::两端都内嵌中文字体`
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
- Assertion scope: `pubspec.yaml` 声明 `NotoSansSC` 与 `assets/fonts/NotoSansSC-VF.ttf`，两个入口共享该 Flutter 工程；管理端 Web 构建脚本检查产物中存在该字体文件。
- Coverage note: 没有分别检查管理端 Web 产物与员工端 APK 中的字体文件；APK 产物字体检查不存在。

#### Scenario: 主题显式指定内嵌字体

- Test/check:
  - [X] `pandora_actions/test/core/theme/app_theme_test.dart::所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题`
  - [X] `pandora_actions/test/core/theme/app_theme_test.dart::主题带出内嵌中文字体与纸面底色`
  - [X] `pandora_actions/test/field/navigation/field_page_scope_test.dart::FieldApp 使用共用浅深主题与内嵌中文字体`
- Assertion scope: 浅色/深色主题的所有 Material 文字槽位都使用 `AppTheme.fontFamily`（NotoSansSC），员工端入口使用共用浅深主题与内嵌字体。
- Coverage note: 没有单独实例化管理端页面做字体断言；依据是两端共用同一主题定义。

#### Scenario: 字体文件确实随产物分发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::fontGzipMatchesSourceBytes
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_three_large_resource_types_round_trip_and_are_reproducible
- Assertion scope: 部署路径请求字体时返回 `font/ttf`，gzip 解压后与构建源文件逐字节一致；预压缩脚本为字体生成可复现 gzip 变体。
- Coverage note: 只覆盖管理端 Web 产物；员工端 APK 内字体是否随包分发没有自动化检查。

### Requirement: 字体优化保持既有字形覆盖与跨主题一致

#### Scenario: 动态中文不在固定界面文案内

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_font_covers_assigned_cjk_and_keeps_the_weight_axis
  - [ ] `manual comparison: verify the shipped font's cmap and weights before/after any subsetting or format change`
- Assertion scope: 当前字体覆盖 U+4E00–U+9FEF 的全部已分配 CJK 统一表意文字与 100–900 字重轴；因此该主区段内的中文姓名、任务名和日志字符都有字形。扩展区（如 CJK Ext A/B）未纳入该断言。人工对照计划用于未来真正做字体优化时。
- Coverage note: 当前产物使用完整字体，尚未做子集化，因此没有“优化前后”的字符映射对照；覆盖测试证明 cmap 范围，不渲染动态字符串，也不检测缺字方块。

#### Scenario: 系统切换外观

- Test/check:
  - [X] `pandora_actions/test/core/theme/app_theme_test.dart::深浅主题的角色一一对应，不混用`
  - [X] `pandora_actions/test/core/theme/app_theme_test.dart::两主题的字级完全相同，只有颜色不同`
  - [X] `pandora_actions/test/core/theme/app_theme_test.dart::主题带出内嵌中文字体与纸面底色`
- Assertion scope: 浅深主题共用同一内嵌字体与文字层级，只有颜色角色变化；主题对象带出同一字体族。
- Coverage note: 只验证主题构造，不验证运行时切换外观时没有重复下载字体或另一套引擎。

### Requirement: Web 大资源在构建期预压缩并随镜像分发

#### Scenario: 三类大资源进入镜像

- Test/check:
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_three_large_resource_types_round_trip_and_are_reproducible
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::gzipVariantIsServedWithCorrectHeaders
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::wasmGzipMatchesSourceBytes
  - [X] pandora_server/src/com/pandora/server/tests/shared/AdminWebConfigTest.java::fontGzipMatchesSourceBytes
- Assertion scope: `main.dart.js`、`canvaskit.wasm`、`NotoSansSC-VF.ttf` 三类资源都生成可复现 gzip 变体；服务端对 JS、Wasm、字体按 `Accept-Encoding` 返回 gzip，MIME 正确，解压后逐字节等于源文件。
- Coverage note: 测试使用临时目录和合成夹具，不是最终服务端镜像或 JAR；没有断言三类资源确实进入最终镜像。

#### Scenario: 压缩变体过期或丢失

- Test/check:
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_modified_source_is_rejected_even_with_unchanged_size
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_modified_encoded_body_is_rejected
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_missing_beneficial_variant_is_rejected
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_stale_encoded_resource_is_rejected
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_unlisted_resource_is_rejected
  - [X] scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_binary_mime_cannot_be_changed_in_manifest
- Assertion scope: 预压缩校验拒绝源文件变化、编码体损坏、应生成的 gzip 变体缺失、未登记的源资源/变体、清单 MIME 被改；`build-admin-web.sh` 在打包前以 `--check` 运行该校验，失败即非零退出。
- Coverage note: 测试直接调用校验函数；没有运行真实打包流程证明失败后不会继续发布。

### Requirement: 约束由持续集成校验

#### Scenario: 产物中不含外部域名引用

- Test/check:
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::index.html 的资源属性指向外部地址时判失败`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::manifest 图标指向外部地址时判失败`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::引导脚本把 CanvasKit 指向外部地址时判失败`
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_ci_runs_the_self_contained_checks
- Assertion scope: 外部域名进入入口 HTML、manifest 或 CanvasKit 配置时工具判失败并指出位置；CI 的 `frontend-build` 作业运行该工具与构建脚本。
- Coverage note: 只审计已知请求位置；没有对真实构建产物做全量字符串扫描或浏览器网络抓包。

#### Scenario: 客户端产物不含报告集成端点与凭据

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_client_sources_do_not_embed_ai_endpoint_or_credentials
- Assertion scope: 扫描 `pandora_actions/lib/**/*.dart`，不存在 `AI_BASE_URL`、`AI_API_KEY`、`AI_MODEL` 或 `api.openai.com` 字样；这些配置只在服务端部署期提供。
- Coverage note: 源码扫描不能证明编译后的 Web/APK 产物中不存在经过编码、拼接或第三方依赖带入的端点/凭据。

#### Scenario: 构建参数被改动

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::构建配置未本地化引擎时判失败`
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_ci_runs_the_self_contained_checks
- Assertion scope: Web 构建脚本必须含 `--no-web-resources-cdn`，构建后校验 `useLocalCanvasKit`；工具在构建配置未本地化时判失败；CI 运行 `frontend-build`。
- Coverage note: 没有变异测试实际删除参数并验证 CI 失败；检查的是脚本内容和合成产物配置。

#### Scenario: 字体配置被移除

- Test/check:
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::缺少内嵌中文字体、占位符未替换、base href 不符都判失败`
  - [X] `pandora_actions/test/entrypoints_test.dart::两端都内嵌中文字体`
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_web_build_disables_cdn_and_native_build_omits_the_web_only_flag
- Assertion scope: 产物缺少 NotoSansSC 时工具判失败；pubspec 必须声明字体文件；Web 构建脚本检查产物字体存在。
- Coverage note: 没有变异测试删除 `pubspec.yaml` 字体声明并验证 CI 失败；检查为配置/脚本级。

### Requirement: 原生插件注册随 Android APK 构建生成

#### Scenario: 干净工作区生成完整注册表

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_complete_registrant_passes
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_dev_dependency_is_ignored
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::ApkChecks.test_apk_with_registrant_and_picker_channel_passes
  - [X] `python scripts/build-field-apk.py`
- Assertion scope: 完整合成注册表通过检查；dev dependency 不被要求注册；带注册记录和 image_picker Pigeon 通道的 APK 通过 `--apk` 校验；标准入口串起官方 `pub get --enforce-lockfile`、注册表校验、`--no-pub` 构建，并对实际 APK dex 校验全部期望原生插件与 image_picker Pigeon 通道。
- Coverage note: 检查器单元夹具只包含一个原生插件，不能单独证明完整依赖图；标准入口会遍历当前依赖图的期望插件集合并在真实 APK 上校验。未在设备上验证系统图片选择实际打开、选择并返回。

#### Scenario: 注册表缺失或遗漏插件

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_missing_registrant_fails_with_official_instruction
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_registrant_missing_a_plugin_fails
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::ApkChecks.test_apk_without_plugin_registration_fails
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::ApkChecks.test_apk_without_picker_channel_fails
- Assertion scope: 缺注册表时退出码 1 并给出 `flutter pub get` 与 `--no-pub` 指引；注册表少一个原生插件时失败并指名插件；APK 只有 Dart 侧通道、没有原生注册记录或缺少 Picker Pigeon 通道时失败。
- Coverage note: 这些用例证明检查器拒绝输入，没有证明实际构建入口或 CI 传播失败并阻止 APK 交付。

#### Scenario: 干净工作区直接使用 --no-pub

- Test/check:
  - [X] scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_missing_registrant_fails_with_official_instruction
  - [X] `manual check: 在干净工作区分别执行注册表检查和 flutter build apk --no-pub，核对两者的失败原因`
- Assertion scope: 缺注册表检查明确要求先执行官方依赖解析，并警告不要用 `--no-pub` 作为全新工作区首条命令；真实干净工作区中 `flutter build apk --no-pub` 因缺少 `.dart_tool/package_config.json` 失败，未产出 APK。
- Coverage note: 该手工检查覆盖真实 `--no-pub` 首条命令被拦截；不覆盖“注册表存在但过期”的完整重建。

### Requirement: 干净工作区与 cherry-pick 后从锁定依赖重建

#### Scenario: 干净工作区首次构建

- Test/check:
  - [X] `python scripts/ci/run_checks.py frontend-android-plugin`
  - [X] `python scripts/build-field-apk.py`
  - [X] `manual check（已核实映射，仅手工检查）: from a workspace without .dart_tool, registrant, build/ or APK, run the standard build entry`
- Assertion scope: CI 入口先执行 `flutter pub get --enforce-lockfile` 再校验注册表；标准入口在无 `.dart_tool`、插件注册表、`build/` 与 APK 的独立工作区先解析锁定依赖、生成注册表，再以 `--no-pub` 构建并校验实际 APK。
- Coverage note: 该场景没有自动化测试；上述标准入口与 manual check 仅记录手工映射，勾选不代表自动化测试执行；设备安装/运行与真实 `--no-pub` 首条构建不在本场景。

#### Scenario: cherry-pick 到新工作区

- Test/check:
  - [X] `manual check: cherry-pick the change into a fresh worktree and run scripts/build-field-apk.py`
- Assertion scope: 在无依赖解析结果和构建产物的新工作区 cherry-pick 提交后执行标准构建，确认按锁文件和源码重新生成注册表、以 `--no-pub` 构建 APK，并通过实际 APK dex 插件注册与 image_picker Pigeon 通道校验。
- Coverage note: 该手工检查使用 APK 插件注册相关提交在独立工作区重建；不覆盖设备安装/运行、旧版 Android 或当前主分支所有后续提交。

#### Scenario: 锁文件或依赖变化

- Test/check:
  - [X] `cd pandora_actions && flutter pub get --enforce-lockfile`
  - [X] `manual check: change the lockfile or plugin declaration, rebuild, and assert stale registrant/APK is rejected`
  - [X] `manual check: add a resolvable plugin dependency, sync the lockfile, rebuild with scripts/build-field-apk.py, and assert the registrant and APK include the plugin`
- Assertion scope: `--enforce-lockfile` 强制依赖解析与锁文件一致；不匹配的依赖约束使标准入口在依赖解析阶段非零退出，旧 APK 保持原 SHA256；成功解析的插件依赖变化使标准入口重新生成包含新插件的注册表，并产出与基线不同 SHA256 的新 APK，注册表门禁与实际 APK dex 校验均通过。
- Coverage note: 成功路径本次在隔离工作树执行，临时插件依赖在验证后回退，未进入提交；失败路径沿用既有手工检查记录。仍未覆盖插件声明语义变化的所有类型、真实设备安装/运行，也未把“旧 APK 未被复用”做成自动化断言。

### Requirement: 系统图片选择能力经真实 APK 验证

#### Scenario: 真机打开并返回图片

- Test/check:
  - [X] `pandora_actions/test/field/profile/profile_avatar_test.dart::头像本身是唯一入口并打开选图`
  - [X] `pandora_actions/test/shared/avatar_picker_test.dart::androidPhotoPickerAndGalleryOptions`
- [ ] `adb install -r outputs/pandora-dev-<timestamp>.apk`
- Assertion scope: Widget 用例断言点击头像恰好调用一次选图入口且不进入资料编辑表单；适配器用例断言 Android 平台使用正常 Photo Picker 选项并返回所选字节；`adb install` 只是设备安装步骤。
- Coverage note: Widget 用例不模拟系统选择器窗口，也不验证选择后的上传；适配器用例不是真机。系统选择器真实打开、选择、返回图片并完成上传没有自动化检查，也未在设备上执行；该 THEN 尚未覆盖。

#### Scenario: 取消或系统回退

- Test/check:
  - [X] `pandora_actions/test/field/profile/profile_avatar_test.dart::取消选择不改变头像、不报错`
  - [X] `pandora_actions/test/shared/avatar_picker_test.dart::pickerErrorCodesMapToRecoverableMessages`
  - [X] `pandora_actions/test/shared/avatar_picker_test.dart::channelErrorReportsMissingComponentNotMissingGallery`
  - [ ] `manual/planned device check: exercise a device without a Photo Picker and verify the fallback path`
- Assertion scope: Widget 用例断言取消后头像不变、不报错且上传调用为 0；适配器用例把权限、无可用界面、无效媒体、已活跃等错误码映射为可恢复文案，并把 channel-error 归因于相册组件未加载；人工计划覆盖无 Photo Picker 的系统回退。
- Coverage note: 系统无 Photo Picker 时的真实回退、应用不崩溃、无额外存储权限提示均无自动化检查，也未做设备验证；该部分 THEN 尚未覆盖。

#### Scenario: 权限保持最小化

- Test/check:
  - [X] scripts/ci/tests/test_self_contained_build.py::SelfContainedBuildTest.test_android_manifest_keeps_image_picker_permissions_minimal
- Assertion scope: 当前入库 `AndroidManifest.xml` 不包含 `READ_MEDIA_IMAGES`、`READ_EXTERNAL_STORAGE`、`WRITE_EXTERNAL_STORAGE` 三项广泛存储权限。
- Coverage note: 只检查主清单文本，不检查合并后的清单、插件间接权限或运行时授权行为；正常 Photo Picker 由系统选择结果授予媒体访问这一 THEN 仍无断言。

### Requirement: Web 字体按实际字形需求加载

#### Scenario: 首屏与后续动态文字
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_initialThenFullBackgroundFontPreparation`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_disjointShardCoverageAndBudget`
  - [X] `pandora_actions/test/admin/loading/admin_font_preparation_test.dart::allFontsRegisteredBeforeFirstDialog`
  - [X] `pandora_actions/test/admin/loading/admin_font_preparation_test.dart::fontChangeRepaintsOpenTextAndPreservesEditing`
  - [X] `pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::adminThemeAppliesManifestFallbackToEveryTextStyle`
  - [X] `pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::employeeThemeDoesNotInjectAdminFallback`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web --case font_full_preparation`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web --case fontGlyphCoverageAndWeights`
- Assertion scope: 首屏只声明并请求小字库，identity 与发布编码合计不超过 512 KiB，FontManifest 仅指向内容版本主字体；登录可用后按 manifest `shardFamilies` 声明顺序下载并注册每个规范分片为唯一 family，全部注册成功前不就绪；已显示文字在注册后原位重新排版并保持值、待处理 composing、光标与焦点；浏览器探针断言仅有主字体首屏请求、后台请求全部规范分片且无重复/无 SDK 候选/无完整 TTF、无外部请求，并验证 100/400/700/900 字重与完整参考字体的栅格一致。
- Coverage note: 字体探针验证的是真实 CanvasKit 与生成字体机制，不代替真实 AdminApp 业务页面验收；真实业务页面与首次弹窗的业务断言在 `缺字映射和字重保持` 场景单独映射。

#### Scenario: 构建保留全部源字体字符
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_full_source_coverage_and_native_unchanged`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_dynamic_missing_glyph_weights`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web --case fontGlyphCoverageAndWeights`
- Assertion scope: 源字体、主字体与全部规范分片的 cmap 并集等于源字体全部字符，每片保留相同 100–900 字重轴且为 WOFF2；SDK 映射未覆盖的源字符也落在可达规范分片且不在首屏主字体；源 TTF 与 pubspec 未被生成器改写；浏览器探针将各字重渲染与完整参考字体逐像素对照并确认四档字重栅格彼此不同。
- Coverage note: 不以此宣称真实 APK 安装验收或设备渲染验收。

#### Scenario: 不兼容映射阻断构建
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_invalidMappingRejectsBuild`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_outOfRangeMappingRejectsBuild`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_missingShardRejectsBuild`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_incompleteCmapRejectsBuild`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_contentVersionAndBootstrapAreClosed`
- Assertion scope: 非法编码、Unicode 区间不完整、字体索引越界、嵌套映射/常量变化、缺失或字节变化分片、字符映射不完整、内容版本摘要与 bootstrap 引用不闭合均触发明确失败；构建脚本在复制产物前依次运行生成与 `--check`。

### Requirement: 字体拆分以入口可见用字为边界

#### Scenario: 非首屏文字不扩大初始字体
- Test/check:
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_unrelated_text_does_not_expand_primary`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_firstScreenVisibleCopyIsInInitialSubset`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_initialThenFullBackgroundFontPreparation`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_disjointShardCoverageAndBudget`
- Assertion scope: 首屏字集按可见文案清单生成，逐字校验管理端登录标题和副标题、加载提示、管理员注册提示及工作区准备和重试文案。员工端、注释或隐藏页新增的独有字不会扩大初始字集。首屏字体 identity 与编码后合计不超过 512 KiB，全部规范分片不重叠覆盖源字体字符，候选 URL 归并到规范分片且每分片有唯一 family。

#### Scenario: 缺字映射和字重保持
- Test/check:
  - [X] `pandora_actions/test/admin/loading/admin_font_preparation_test.dart::allFontsRegisteredBeforeFirstDialog`
  - [X] `pandora_actions/test/admin/loading/admin_font_preparation_test.dart::fontChangeRepaintsOpenTextAndPreservesEditing`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_dynamic_missing_glyph_weights`
  - [X] `pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::fourWeightAxisUsesManifestFallback`
  - [X] `pandora_actions/test/admin/loading/admin_app_font_theme_test.dart::businessWidgetsKeepManifestFallbackThroughAppThemeText`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web --case font_first_dialog_and_repaint`
  - [X] `python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web --case fontGlyphCoverageAndWeights`
  - [X] `pandora_actions/tool/browser_load_acceptance.dart::adminFontBusinessCoverage`
- Assertion scope: 全部字体分片注册完成后才显示首次业务弹窗；同一 Text/TextField 实例在字体注册后原位重新排版，值、selection、composing 与焦点保持，后续弹窗不新增下载/注册；管理端主题在每个自定义 TextStyle 显式写入主字体+有序 fallback，100/400/700/900 字重轴保留，真实业务组件经 `AppTheme.text(context)` 保留 fallback 而员工端不注入；探针覆盖其自身输入框/弹窗的机制与完整源字体栅格对照；浏览器 case 覆盖真实 AdminApp 登录并等待关口 ready 后的人员搜索/详情、组织查找、审计长文本、Tooltip、共享人员页、真实键盘输入 U+3400、同一 TextField 的 selection/focus/IME 及详细姓名与参考构建截图/字形裁剪对照，业务交互期间不得新增字体分片下载。
- Coverage note: 浏览器 case 以真实登录账号、可访问业务数据与 `--font-reference-url` 完整字体参考构建为前提；探针覆盖机制对照，不替代真实业务页面断言。

### Requirement: 引擎及代码分块使用实际内容版本

#### Scenario: 相同引擎跨业务版本复用
- Test/check:
  - [X] `scripts/ci/tests/test_admin_web_versioned_assets.py::VersionedAssetsTest.test_unchanged_engine_reuses_hash`
  - [X] `scripts/ci/tests/test_admin_web_versioned_assets.py::VersionedAssetsTest.test_imageAndFontUrlsRemainIndependent`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_full_source_coverage_and_native_unchanged`
  - [X] `scripts/ci/tests/test_check_android_plugin_registrant.py::RegistrantChecks.test_complete_registrant_passes`
  - [ ] `python scripts/ci/check_android_plugin_registrant.py --project pandora_actions --apk outputs/pandora-dev-<timestamp>.apk`（路径含未绑定具体 APK 的占位符，命令定位与断言范围未确认）
- Assertion scope: 仅主程序/part 内容变化时引擎组哈希保持不变，变化文件改地址而未变 part 地址保持；图片与字体资源身份彼此独立，图片变化不改字体路径且不获得 immutable；原生字体源文件与 pubspec 不变，插件注册检查器对完整注册表放行。
- Coverage note: 映射中有检查器单元用例，但实际 APK dex 检查需要绑定某个具体构建产物路径；当前占位命令不作为已确认的自动化定位。

#### Scenario: 引擎升级及独立分块入包
- Test/check:
  - [X] `scripts/ci/tests/test_admin_web_versioned_assets.py::VersionedAssetsTest.test_changed_bundle_has_closed_references`
  - [X] `scripts/ci/tests/test_admin_web_versioned_assets.py::VersionedAssetsTest.test_completePreparationManifestMatchesRuntimeAssets`
  - [X] `scripts/ci/tests/test_admin_web_versioned_assets.py::VersionedAssetsTest.test_deferred_loader_preserves_supported_priority_hint`
  - [X] `scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_three_large_resource_types_round_trip_and_are_reproducible`
  - [X] `scripts/ci/tests/test_precompress_admin_web.py::PrecompressionTest.test_stale_encoded_resource_is_rejected`
  - [X] `scripts/ci/tests/test_web_fonts.py::WebFontsTest.test_contentVersionAndBootstrapAreClosed`
  - [X] `pandora_actions/tool/browser_load_acceptance.dart::loginEntryResources`
- Assertion scope: 引擎组、主程序及每个 part 按实际内容写入独立哈希路径，bootstrap 精确映射并移除旧文件；运行时清单逐项匹配实际文件摘要，排除 Service Worker、source map、诊断文件、备份引擎与重复压缩副本；deferred loader 保留最多 2 个在途、同 URL 去重、CSP nonce、受支持 priority 与 `dart2jsRetry=1/2/3`，并拒绝未知/越界输入；预压缩三类资源可复现且过期变体被拒绝；字体内容版本/bootstrap 引用错误阻断校验；浏览器 case 覆盖真实 release 从登录到全量准备只请求选用的一套版本化 CanvasKit、无备用引擎且业务 part 均加载。
