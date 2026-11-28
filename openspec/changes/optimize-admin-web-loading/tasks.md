# Tasks

## 1. 首屏字库与完整字体分片

- [ ] 1.1 按 `standard--self-contained-build / Web 字体按实际字形需求加载 / 首屏与后续动态文字` 和 `字体拆分以入口可见用字为边界 / 非首屏文字不扩大初始字体` 修改 prepare_web_fonts.py：仅提取管理端入口实际文案，生成 glyph-ranges 与去重分片清单；初始字体所有族按 identity 及实际发布编码分别累计不超过512 KiB。扩展并运行 test_web_fonts.py，覆盖全cmap、100–900轴、映射失败及APK字体不变。
- [ ] 1.2 按 `字体拆分以入口可见用字为边界 / 缺字映射和字重保持` 落实 design 第1节 WebGlyphRegistry 及 Text/RichText/Editable 适配，逐项接入管理端直接文字、原生输入和 core/ui/auth/people_lookup 实际共享入口。实现并运行 web_glyph_text_test.dart 的两个具名测试，以及 check_web_fonts_browser.py 的未映射真实输入、字重像素和分阶段下载检查；保留输入、光标、选择、错误和长文本语义。

## 2. 统一后台队列与静态图片

- [ ] 2.1 按 `frontend--client-entrypoints / 后台静态下载不阻塞当前操作` 的三个 Scenario 实现 admin/loading 资源队列和Web适配：真实可用后开始、后台最多两项、前台让路、在途去重、隐藏/省流/断网暂停及非忙重试。实现并运行 admin_resource_queue_test.dart 对应三个具名测试，随后用 backgroundStartsAfterReady、foregroundPreemptsPrefetch、backgroundFailureAndSaveData 检查真实浏览器交互。
- [ ] 2.2 按 `图片及可见资源渐进下载 / 可见图片先行` 与 `私有资源不被预取扩大` 接入可见图片和已知后续静态图片；保留稳定assetBase、布局和ImageProvider缓存，不枚举人员或扩大头像权限。实现并运行 admin_image_loading_test.dart，并完成 visibleImagesFirst 和 privateImageAuthorization 浏览器场景。

## 3. 页面代码拆包

- [ ] 3.1 按 `管理端页面代码分块并保持路由行为 / 登录不下载全工作区代码` 更新 admin_page_bindings、依赖装配和对应页面的deferred边界；保留共享窄类型，避免普通import重新拉回实现；预取不创建隐藏页控制器或业务订阅。实现并运行 admin_deferred_routes_test.dart 和 admin_loading_flow_test.dart，检查所有七条业务路径及真实release的 deferredLoginResources、loginEntryResources。
- [ ] 3.2 按同 Requirement 的 `已登录深链与加载失败` 复用在途加载，保持原准入、深链、刷新、返回和局部重试；实现具名 deepLinkRetry，覆盖组织与归档深链、未授权和分块失败输入，并运行原管理端路由及页面业务回归。

## 4. 引擎、代码内容版本与托管

- [ ] 4.1 按 `standard--self-contained-build / 引擎及代码分块使用实际内容版本` 的两个 Scenario 落实构建后内容分组：CanvasKit完整配套、Dart2JS主程序和所有part、bootstrap及后台清单闭合；以当前SDK的deferred loader钩子定位同一代码组。实现并运行 test_admin_web_versioned_assets.py 的三个具名检查，覆盖不变引擎复用、混版/缺失拒绝、图片与字体URL互不影响；沿用已有预压缩与JAR入包验证。
- [ ] 4.2 按 `standard--backend-admin-web-hosting / 内容版本静态资源直接复用浏览器缓存` 三个 Scenario 扩展 AdminWebConfig 及 AdminWebConfigTest，严格限定内容哈希资源的immutable，稳定入口继续重校验、缺失返回404，保持私有图片与业务API策略。运行对应托管测试及 warmContentCache、privateAndMissingCache 浏览器检查。

## 5. 浏览器前后对照与交付

- [ ] 5.1 按 design 第5节实现 browser_load_acceptance.dart 的具名case、基线和隔离版本切换参数，保留原必填环境与页面级就绪校验；实现 versionSwitchAndRollback，验证v1旧页未提交输入、v2旧part404、普通刷新和回滚后的完整引用链。更新并运行原工具参数/策略测试，不将这些检查替换成SPEC文本检查器或新增CI流程。
- [ ] 5.2 按 `frontend--client-entrypoints / 首屏优化使用同条件前后对照 / 真正可用且后台不拖慢交互` 在最终镜像对基线及优化版执行冷暖各至少五次，固定浏览器/网络/CPU/账号数据，检查冷中位及最慢值均降低、16 MiB上限、暖正文复用、后台输入/跳转及罕见字；首屏后流量单独列出。完成相关Flutter、字体构建与托管回归，核对 test-plan 的实际定位后才勾选映射。

## Workflow follow-up

- 本次仅交付计划；用户要求实施后再进入 apply，不提前勾选实施任务。
- 实施后按既有要求提供交互截图供用户审核，通过后提交；完成官方 verify、主规格同步、测试映射维护和归档。
