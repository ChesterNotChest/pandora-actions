# Design

## Context

基线为已合入#103的dev。在线dev字体主包3,570,056字节、422个字体文件合计38,569,608字节，主程序gzip约1.12 MB；引擎gzip按选型约1.4–2.91 MB。这些是资源大小，不是浏览器首屏时长。当前SDK为Flutter3.47.5，initializeEngine等待FontManifest所有字体；现有primary_codepoints扫描整个lib源码，含注释及field。首屏脚本异步并不解除字体依赖。管理端路由及适配器普通import所有页面，字体缓存已有内容版本，而引擎仍稳定地址重校验。

## Goals / Non-Goals

**Goals:** 按用户确认的四类资源策略减少首屏下载与等待；后续资源在首屏真正可用后主动下载；当前需求优先、同版本缓存复用、保持完整字形及原业务交互。

**Non-Goals:** 不实现负责人交接，不改变APK样式、权限、管理员准入、业务API、数据预加载范围；不加入CDN、Service Worker、Flutter引擎补丁或为此升级SDK；不删字形、字重或已有测试，不修改CI通用部署策略。

## Decisions

### 1. 首屏字库与完整覆盖分离

扩展scripts/prepare_web_fonts.py及既有字体清单。取消全lib字符收集，使用显式管理端登录/外壳用字来源，解析可显示字符串而非注释；已登录深链额外字形走当前需求。FontManifest仅声明小初始字体及必需基础字体，编码后合计512 KiB为初始上限；后续字形仍保持同源NotoSansSC可变字体。APK的pubspec字体不动。

保持SDK当前补字映射可解析校验及真实渲染比较；对映射不能表达的源字符给出应用侧按需字体分片及注册映射，覆盖实际显示与输入路径，不能默默强塞初始包或漏字。当前并不存在全局文字拦截点，本次明确增加core/ui/web_glyph_text.dart中的WebGlyphRegistry、WebGlyphText/WebGlyphRichText及WebGlyphEditable适配。管理端pages、shell、features/**/widgets中直接显示动态字符串的Text、RichText、SelectableText和Tooltip逐处接入；所有管理端可达的原生TextField、TextFormField和EditableText也逐处接入WebGlyphEditable，明确包括admin_task_history_page.dart任务搜索、organization_assignment_board.dart人员搜索、organization_tree_panel.dart和各组织/目标/人员/审计弹窗；core/ui的OverflowText、ReadOnlyText、PaperButton、PaperTextField及core/auth/login/shared_login_page.dart及core/people_lookup/people_lookup_page.dart的人员文字、搜索、错误与空状态复用同一能力，非Web分支直接沿用原控件，不改变员工端字体。常量文案仍直接由首屏或对应页面字体覆盖，不能遗漏验证错误、服务端错误、审计JSON树及长文本弹窗。实施时用现有font_loading_probe与check_web_fonts_browser.py先核对字形、字重、已注册字体复用和切换刷新，不能仅凭CSS浏览器支持判断CanvasKit可用。

不后台下载原17.8 MB TTF，也不把422候选直接全部并发。对字形分配和等价候选复用做去重，生成规范资源URL与补字映射。后台清单只列唯一字体正文；自动补齐的是完整字形覆盖的分片。前台补字与预取共用URL、缓存模式、在途Future。先存浏览器字节缓存，非当前字形不全部立即注册，避免把网络优化变成解码尖峰。

构建输出glyph-ranges.json：按源cmap把未在初始包的字符划成互不遗漏的区间，含分片URL、摘要、字重轴及字符范围，SDK映射有候选者保留引擎兼容入口，无候选者进入同源应用映射。WebGlyphRegistry启动只读小映射，不下载字形；显示组件在initState/didUpdateWidget取得文本codepoints并调用ensureGlyphs，去重下载后通过loadFontFromList注册NotoSansSC同一family，监听系统字体变化并通知该组件重绘，保持样式、语义、选择与尺寸合同。富文本递归收集InlineSpan；输入控件监听controller和IME composing内容，原输入立即保留，字符对应下载完成后重绘，不改值、焦点或光标。Label、hint、error及tooltip文本同样接入。注册实际WOFF2支持必须在当前SDK浏览器探针验证，不支持时同源分片采用该引擎支持的格式，不删除字符或回退到公网。

逐一盘点并迁移上述展示点（覆盖admin及其core/ui/auth/people_lookup等所有实际可达共享文字控件，当前原搜索约317处文字相关构造，必须补查共享人员页，仅改需要动态补字的显示，不改业务值），以真实页面罕见字测试和原页面widget回归核对；不是扫描Element树、注入SDK私有逻辑或假设Theme能拦截字符串。初始包只包含登录/外壳固定实际用字，未映射字形也通过这条注册路径可达；512 KiB按identity和所发布各HTTP压缩编码的首屏必需字体正文合计分别核对，各组均需满足。

### 2. 页面拆包与依赖边界

在admin_page_bindings.dart按现有七条业务路径设置deferred加载包装；login、路由和AdminShell保持初始。页面模型/窄端口保留共享可达类型，页面实现只从deferred引用取得；审查admin_backend_dependencies.dart的生产适配器，延后对应页装配，防止普通import将页面大依赖重新拉回主包。保留共享BackendApi与原生命周期，代码预取不创建页面控制器、不订阅业务数据。用户深链先加载目标分块，不串行走首页或下载全部工作区。loadLibrary在首屏后可被同一后台队列提前触发，用户点击复用Future，失败可显式重试。

### 3. 一套下载调度

新增admin/loading/内的静态资源队列及Web平台适配，统一管理前台、背景的URL/Future去重。首屏真实就绪后开始字体、页面、图片预取；后台并发2，字体/静态fetch使用支持时的priority:low，注册/解码按帧或空闲分批。requestIdleCallback仅是CPU调度提示，不代表网络空闲；不只靠unawaited声称非阻塞。当前页资源提升优先级，暂停排队项并取消可取消的无关fetch，无法中止的loadLibrary限制为小批次，不同时追加背景任务。页面隐藏、省流或连接失败暂停纯预取；恢复后继续，不轮询忙重试；真实需求随时可触发。仅静态资源进入队列，当前业务API仍按原权限和页面流程运行。

### 4. 引擎内容版本和缓存

扩展build-admin-web.sh的构建后处理及precompress_admin_web.py清单：为CanvasKit文件组按相对路径及内容生成稳定哈希目录，bootstrap的canvasKitBaseUrl指向同源目录；组内JS/Wasm等相对引用保持一致。SDK选型仍决定只下载当前引擎，不预取其他渲染器。Dart2JS主程序与所有part文件作为一个代码组，按排序相对路径及未改写内容计算组哈希，整组原文件名移入code/web-<hash>/，bootstrap配置entrypointBaseUrl为该组路径。当前SDK的self.dartDeferredLibraryLoader钩子收到分块URI时，以构建生成的原始part文件名清单解析到同一组URL，使用script标签并正确调用success/failure；保留Dart2JS的分块注册校验，不eval或修改SDK。主程序、全部part、bootstrap的组路径、后台预取清单及服务端压缩清单逐一核对闭合，不只重命名主文件；part间加载也使用同一钩子。钩子及未来SDK协议变化由实际deferred示例和错误输入测试验证，不能静默放行。不能假定当前SDK具备未来版本的内容哈希开关，不能混用与deferred不兼容的选项。

AdminWebConfig扩展已验证内容版本路径的immutable策略，稳定HTML/bootstrap/清单仍no-cache+ETag。资源缺失包括版本目录必须404，禁止SPA回退。更新/回滚由新入口完整选择资源版本；旧页面找不到已下线旧分块时局部报错并提供普通刷新，不覆盖成新版同名文件、不引入强制整页自动重载丢失输入。无SW，浏览器驱逐缓存不视为永久存储承诺。

### 5. 图片与验证

可见图片维持现有尺寸、失败替代和授权；当前已出现的图片先取，已知后续静态图片按队列预取，不枚举业务人员来取头像。下载与图片解码分开避免长任务，复用Flutter已有ImageProvider缓存，跨导航持久字节由HTTP缓存负责。本次图片继续使用既有稳定逻辑asset key和稳定assetBase，未变图片通过现有ETag/304或有效浏览器缓存复用，不强制为全部图片重写AssetManifest或增加哈希目录。FontManifest和小初始字体继续使用现有独立的字体内容版本路径，图片变化不改变其URL；字体变化也不重写图片URL。只有引擎和代码组新增内容哈希路径，图片静态缓存沿用原托管规则，头像仍原授权/私有缓存。这样避免assetBase同时给字体与图片加同一组哈希，保留Flutter原资源查找，无须为本次后台图片预取改写所有资源清单。

复用tool/browser_load_acceptance.dart扩展同条件基线、首屏后流量、真实输入及跳转的检查；新增计划内的--baseline参数读取该工具原输出结果，--scenario-case选择下表动作，--version-switch-script执行由操作者明确配置的隔离候选环境版本切换，严禁脚本默认修改线上部署。扩展原字体浏览器探针覆盖中文输入、罕见字、浅深和规定字重。基线与优化版分别在最终镜像验证登录、已登录组织页和归档深链，冷暖各5次，保留16 MiB上限，并要求冷中位与最慢可用时间均降低。另测缓存驱逐、慢网、省流、断网重试、更新回滚与后台进行中操作；不新增针对SPEC文本的检查器或CI流程。

扩展工具后，统一命令模板（在pandora_actions目录执行）：dart run tool/browser_load_acceptance.dart --login-url "$WEB_ORIGIN/admins/login" --page-url "$WEB_ORIGIN/admins/org" --chrome "$CHROME" --image-version "$IMAGE_VERSION" --login-script "$LOGIN_SCRIPT" --page-marker "$PAGE_READY_EXPRESSION" --runs 5 --down-kbps 20000 --up-kbps 10000 --latency-ms 40 --cpu-throttle 1 --scenario-case <下列case> --out build/perf/<case>。其中WEB_ORIGIN、CHROME、IMAGE_VERSION、LOGIN_SCRIPT、PAGE_READY_EXPRESSION为实施验收时固定的真实环境输入，缺少即报用法错误。page-marker检查实际页面数据及所需字形完成，不使用根首帧标记冒充。测试计划映射使用工具中拟新增的具名scenario函数；它们目前尚未实现。

| case / 具名函数 | 具体动作和可观察断言 |
| --- | --- |
| login_entry / loginEntryResources | 清空正常缓存打开登录，记录首屏前请求，确认release、所选唯一引擎、无重复字体、无工作区业务API；就绪后开始静态预取。 |
| starts_after_ready / backgroundStartsAfterReady | 延迟后台资源响应，在页面级就绪前无预取、后自动有预取，同时在账号密码框输入并提交；原权限正常。 |
| foreground_preempts / foregroundPreemptsPrefetch | 延迟两项预取后点击对应组织页，确认同URL只一条在途、暂停无关队列、外壳可导航、成功页面可操作。 |
| failure_save_data / backgroundFailureAndSaveData | 对后台URL注入失败和离线，再触发页面hidden、saveData配置；确认无忙重试及全局遮挡；恢复后正常继续，实际访问失败有局部重试。 |
| deferred_login / deferredLoginResources | 冷登录瀑布确认不取业务part及业务API，首屏后取得part，调用钩子不创建隐藏控制器。 |
| deep_link_retry / deepLinkRetry | 使用真实登录分别刷新org和goals/archive，阻断目标part一次，确认原路由、外壳、局部重试及未授权重定向保持。 |
| visible_images / visibleImagesFirst | 固定含可见及后续静态图片的页面，拦截响应并滚动，确认可见优先、后续复用、失败尺寸不跳、无关按钮可用。 |
| private_images / privateImageAuthorization | 未登录及后端拒绝时检查后台请求，无隐藏业务枚举，无头像公共immutable。 |
| compare_baseline / compareBaseline | 先对旧镜像输出基线，再用同条件新镜像追加--baseline "$BASELINE_RESULT"，冷暖各5次断言中位、最慢、正文及输入指标，首屏后流量另列。 |
| warm_cache / warmContentCache | 保留正常缓存刷新，DevTools/CDP确认版本引擎、字体、part来自缓存且不逐项发条件网络请求。 |
| versions / versionSwitchAndRollback | v1加载且保留未下载的一个part及未提交输入，通过明确--version-switch-script切v2，旧tab请求旧part，确认404、局部错误、输入未自动丢失；普通刷新解析v2完整引用链，再切回v1刷新复核，无清缓存。 |
| private_missing / privateAndMissingCache | 请求私有及不存在版本资源，确认原授权/缓存及无长期404缓存。 |

字体探针扩展具名场景font_unmapped_input：从源cmap减去SDK有候选字符集合取Ext-A等未映射样本，先在真实组织人员查找、组织分配搜索及任务历史搜索输入，再展示服务端返回值及富文本/SelectableText/Tooltip/Paper按钮/Overflow长文本/共享登录错误，确认只需对应分片、字重及原字体像素一致、光标保留；另用font_background_phases记录首屏前/缺字/后台补齐三个阶段。原“Idle page fetched additional resources”断言改为首屏前无后台、当前需求先于其余、补齐完毕后空闲无新增，不再要求首屏后永久无新资源。zh-CN与en-US、浅深及100–900覆盖仍保留。

## Risks / Trade-offs

- 512 KiB初始预算需要精确界定首屏字符和fallback；超限应先改字形分配与注册路径，不能削字重或自动放大预算。
- 字体动态注册可能造成重排或占CPU；对照原字形和布局，后台只缓存非当前字节，当前注册分批。
- JS异步下载后仍有解析执行开销；拆分粒度和实际长任务一同验收，后台优先级提示不是独占带宽保证。
- 缓存及低优先级提示受浏览器能力影响；不支持提示仍依靠两项限流及前台让路，缓存驱逐允许正常重取。
- 旧tab跨版本会遇到分块404；保留输入及可读错误，普通刷新取得完整新版本，不增不受控的多版本部署方案。
