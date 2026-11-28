# Tasks

## 0. 已完成的体积调研

- [x] 0.1 实测现有源TTF保持全部字符与变量轴的完整WOFF2参考体积，以及现有本机构建主程序、两种CanvasKit组合和静态图片大小；结果记录在design第5节预算表之后。此项完成的是现有材料的体积调研；新规范分片、完整运行时清单、CanvasKit注册及真实浏览器可用性按下列实施项验证。

## 1. 登录字库缩减与完整字体准备

- [ ] 1.1 按 `standard--self-contained-build / Web 字体按实际字形需求加载 / 首屏与后续动态文字` 和 `字体拆分以入口可见用字为边界 / 非首屏文字不扩大初始字体` 修改prepare_web_fonts.py：只取登录及准备关口实际文案，首屏所有字体族在identity及各发布编码合计分别不超512 KiB；完整cmap、100–900轴、源字符不重叠规范分片（仅hinting参考字可重复）及APK字体不变。先测design第5节资源预算表，超限先调整分片/压缩，不提高预算或放行半准备业务页；实测release字体格式、family匹配和完整字库注册，运行映射中的构建及浏览器检查。
- [ ] 1.2 按 `字体拆分以入口可见用字为边界 / 缺字映射和字重保持` 实现同一Web字体准备器，后台下载全部分片并分批注册才ready，不逐处引入按字ensureGlyphs或替换全部文字控件。实现admin_font_preparation_test.dart的两个具名测试及font_full_preparation、font_first_dialog_and_repaint，验证下载/注册/重排、首次弹窗、罕见字、IME、字重、光标及原位置自动更新。

## 2. 全量资源清单、队列及图片

- [ ] 2.1 按 `登录可用后一次性准备完整工作区静态资源` 三个Scenario实现admin/loading协调器及队列：登录可用后自动全量准备、同文档同版本一份Future、并发2、分批执行、成功项复用、鉴权并行；hidden/省流暂停与准入后必需准备区分，失败明确重试且不忙循环。实现test-plan列明的队列测试及backgroundStartsAfterReady、preparationReusesInFlight、preparationFailureAndResume。
- [ ] 2.2 按 `图片及可见资源渐进下载` 两个Scenario实现完整管理端运行时清单和全部静态图片缓存；私有头像及业务数据不纳入，保留稳定assetBase、ImageProvider及原布局，不要求全量解码驻留。实现admin_image_loading_test.dart两个具名测试及allStaticImagesPrepared、privateImageAuthorization，验证不等滚动即可完成全部静态图片。

## 3. 页面拆包与登录后准备界面

- [ ] 3.1 按 `管理端页面代码分块并保持路由行为 / 登录不下载全工作区代码` 更新七条路径的deferred与依赖装配，登录首屏保持最小，随后全部loadLibrary；不创建隐藏业务页及控制器或发业务请求。实现admin_deferred_routes_test.dart对应测试并运行deferredLoginResources和原路由回归。
- [ ] 3.2 按 `工作区渲染前通过统一准备关口` 两个Scenario及 `管理端页面代码分块并保持路由行为 / 已登录深链与加载失败` 实现小幅循环动画与“正在准备工作区”；准入和全部资源ready才构建业务页，已ready直接进、失败可重试、未准入不放行。实现admin_loading_flow_test.dart对应测试及workspacePreparationGate、deepLinkRetry，覆盖快慢登录、会话恢复、刷新、组织/归档深链、拒绝、失效及返回。

## 4. 引擎、代码内容版本与托管

- [ ] 4.1 按 `引擎及代码分块使用实际内容版本` 两个Scenario落实CanvasKit、Dart2JS完整组、bootstrap及全量清单闭合，以当前SDK deferred loader钩子加载同一版本组。实现test-plan列明的四个test_admin_web_versioned_assets.py检查，保留不变引擎复用、图片字体URL独立、缺失混版拒绝、预压缩及JAR入包校验，并按映射运行既有Android插件注册检查及实际APK dex检查。
- [ ] 4.2 按 `内容版本静态资源直接复用浏览器缓存` 三个Scenario扩展AdminWebConfig及其测试；仅内容哈希资源immutable、入口重校验、缺失404及原私有策略保持。运行warmContentCache、privateAndMissingCache和对应托管回归，暖缓存新文档仍须完成代码加载及字库注册。

## 5. 分阶段浏览器验收与交付

- [ ] 5.1 按design第5节扩展browser_load_acceptance.dart所有具名case、基线和隔离切换参数，先单独复现下载/注册/字体重排，再做整体准备。versionSwitchAndRollback在v1尚未ready时切版并触发旧part404，保留输入、明确失败、不自动重载或进入半准备业务页；刷新及回滚引用闭合。更新原工具参数/策略测试，不新增SPEC检查器或CI流程。
- [ ] 5.2 按 `首屏优化使用同条件前后对照 / 登录提速与工作区完整准备分别验收` 执行最终镜像旧新冷暖各至少5次，固定环境；登录冷中位及最慢均降低，单列鉴权、全部下载注册、业务可用及字节；16 MiB含全部关口资源，独立检查首次弹窗字形及登录输入。完成相关Flutter、字体构建和托管回归，实际断言核对后再勾test-plan映射。

## Workflow follow-up

- 本次仅修订计划；用户要求实施后进入apply，不提前勾选任务。
- 计划语义已变更，原review不再适用，须对本次完整计划重新独立审查后实施。
- 实施后按既有要求提供交互截图供用户审核，通过后提交；完成官方verify、主规格同步、测试映射维护和归档。
