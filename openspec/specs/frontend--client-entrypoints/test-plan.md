# frontend--client-entrypoints Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 双入口结构

#### Scenario: 入口与共享目录存在

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::两个入口文件与共享目录都存在`
  - [X] `pandora_actions/test/entrypoints_test.dart::入口只包含本端代码`
- Assertion scope: lib/main_field.dart、lib/main_admin.dart 与 lib/core 共享目录存在；两个入口只导入本端应用根，不导入另一端。

#### Scenario: 两个入口均可独立启动

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::员工端入口 main() 先显示开屏，再渲染员工端界面`
  - [X] `pandora_actions/test/entrypoints_test.dart::管理端入口 main() 可启动并渲染管理端界面`
  - [X] `pandora_actions/test/entrypoints_test.dart::入口通过 RuntimeScope 注入运行时上下文，并用各自的应用根`
- Assertion scope: 两个 main() 分别渲染 RuntimeScope + FieldApp/AdminApp，不渲染另一端；入口根分别注入各自应用。

#### Scenario: 员工端启动先显示开屏并至少停留三秒

- Test/check:
  - [X] pandora_actions/test/entrypoints_test.dart::员工端入口 main() 先显示开屏，再渲染员工端界面
  - [X] pandora_actions/test/field/splash/field_splash_screen_test.dart::刚进入时还剩完整时长
  - [X] pandora_actions/test/field/splash/field_splash_screen_test.dart::已停留一部分时按剩余补齐
- Assertion scope: 启动先显示开屏，推进约2.5秒仍无FieldApp，约3.04秒后渲染FieldApp；剩余停留按时间差补齐。

#### Scenario: 校验成功才预加载首页首屏

- Test/check:
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::服务端确认之前不读业务，确认后开屏内预加载，进入首页不重复请求
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::开屏并行启动首屏四项，首页首次读取复用，刷新重新请求
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::首屏请求未完成时复用同一在途结果
- Assertion scope: 校验前业务读取为零、只校验一次；成功后开屏内发起公司目标、公司任务、每日事项当前及相邻月份、未读数，真实首页首次读取复用；刷新重读。

#### Scenario: 未登录或未确认不预加载

- Test/check:
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::未登录只展示开屏，不创建业务数据源
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::会话校验未通过不预加载 rejected=false
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::会话校验未通过不预加载 rejected=true
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::校验返回前换账号，旧校验不能触发任何预加载
- Assertion scope: 未登录不创建业务源且不校验；拒绝、无法确认与旧校验迟到时，开屏内不发首屏或未读请求。

#### Scenario: 预加载失败或未完成不阻塞进入

- Test/check:
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::首屏读取失败或迟迟未返回均不延长开屏 stalled=false
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::首屏读取失败或迟迟未返回均不延长开屏 stalled=true
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::预加载失败留给首页区域，重试走真实仓库
- Assertion scope: 失败与未返回两种输入均在开屏结束后进入FieldApp，公司目标不重复请求；错误交给原区域，重试重新访问仓库；卸载后的迟到结果无异常。

#### Scenario: 会话变化隔离预加载

- Test/check:
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::开屏期间换账号丢弃原账号预加载
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::每日事项写入与通知变动使未领取的首屏快照失效
  - [X] pandora_actions/test/field/splash/field_home_preload_test.dart::跨月进入首页按新月份读取
- Assertion scope: A预加载后退出并登录B，首页只展示B的数据且不复用A源；事项写入、通知变更使旧快照失效；新月份使用相应范围读取。

#### Scenario: 卡通开屏与减少动态效果

- Test/check:
  - [X] pandora_actions/test/field/splash/field_splash_screen_test.dart::展示品牌与准备提示
  - [X] pandora_actions/test/field/splash/field_splash_screen_test.dart::卡通动画播放后收敛，减少动态效果时不启动动画
  - [X] pandora_actions/test/field/splash/field_splash_screen_test.dart::小屏大字号保留品牌与准备提示且无布局溢出
- Assertion scope: 品牌、准备提示及说明文案可见；正常动画启动并有限收敛，减少动态效果时无运行中动画；320×568、1.6倍文字无布局异常。

#### Scenario: 开屏不进入业务返回历史

- Test/check:
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::冷启动通知经开屏进入目标，返回首页不回到开屏，热恢复不重复开屏
  - [X] pandora_actions/test/field/navigation/field_root_back_test.dart::首次在首页返回只显示底部轻提示，2秒内再次返回退出 Android APP
- Assertion scope: 冷启动通知在开屏结束后进入目标详情，返回先回 APP 首页且不重新进入开屏；前台热恢复不重复挂载开屏或重做预加载；未登录仍停在登录页，不绕过认证。

### Requirement: 两套产物独立构建

#### Scenario: 员工端构建

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::入口只包含本端代码`
  - [X] `dart run tool/check_entrypoint_isolation.dart`
  - [X] `python scripts/build-field-apk.py`
- Assertion scope: 入口静态导入不含管理端；隔离工具检查员工端完整 import 闭包不含 lib/admin/**；标准 APK 入口以 lib/main_field.dart 构建 release，先执行锁文件依赖解析，再校验官方插件注册表并以 `--no-pub` 构建，最后校验实际 APK dex 的插件注册与 image_picker Pigeon 通道。
- Coverage note: 标准入口已纳入映射；现有 APK 检查覆盖插件注册与 image_picker 通道，未对 APK 内管理端代码做独立内容级断言，产物级管理端隔离仍由 import 闭包检查承担。

#### Scenario: 管理端构建

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::入口页面使用基础路径占位符且不引用外部域名`
  - [X] `pandora_actions/test/entrypoints_test.dart::路由表不手工重复 /admins 前缀（基础路径由构建参数提供）`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::缺少内嵌中文字体、占位符未替换、base href 不符都判失败`
  - [X] `./scripts/build-admin-web.sh`
- Assertion scope: web/index.html 使用 `$FLUTTER_BASE_HREF` 且无外部域名；应用内路由不手工写 /admins/xxx；release 校验工具对 base href、占位符和字体做失败判定；标准构建检查产物 base href 为 `/admins/`，并核对 CanvasKit、字体与入口脚本请求使用 `/admins/` 前缀。
- Coverage note: 该映射覆盖管理端 Web 构建与 `/admins/` 资源前缀；断网浏览器首屏渲染映射到 `standard--self-contained-build` 的“隔离网络中加载管理端”场景，未覆盖其他管理端页面或生产环境。

### Requirement: 共享代码的边界

#### Scenario: 共享目录不含业务代码

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::共享目录不依赖任何一端（core 边界）`
  - [X] `pandora_actions/test/entrypoints_test.dart::业务页面不直接消费生成 client`
  - [X] `pandora_actions/test/entrypoints_test.dart::通知领域端口不依赖 API 传输与 JSON 映射`
  - [X] `dart run tool/check_entrypoint_isolation.dart`
- Assertion scope: lib/core 不导入 lib/field 或 lib/admin；业务页面不直接导入生成的 client（API 适配层除外）；通知领域端口不依赖传输/JSON；工具对完整 core 目录做 import 边界检查。
- Coverage note: 这是静态导入边界，不是对全部共享文件逐行业务逻辑的人工审查；也没有验证 OpenAPI 生成物能否完全重新生成、是否混入手写业务规则；这两点仍是缺口。

### Requirement: 共用界面元素的单一实现

#### Scenario: 登录界面复用

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::登录界面全工程只有一份实现`
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::管理端变体不套用员工端下移位置`
- Assertion scope: lib 下公开登录页类只有 SharedLoginPage 一份且位于 core/auth；两个应用源文件均引用 SharedLoginPage；管理端变体不套用员工端品牌留白布局。

### Requirement: 员工端登录表单下移并预留上方品牌区域

#### Scenario: 常规竖屏上方留白

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::常规竖屏上方留白
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::classic登录仍保留上方连续留白
- Assertion scope: classic 常规竖屏键盘收起时检查卡片下移、连续留白且没有占位图片、框或文字。

#### Scenario: 键盘与小屏适配

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::键盘与小屏适配
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::双风格小屏大字键盘下字段错误和提交均可达
- Assertion scope: 两种员工风格用小屏、大字及键盘组合，验证品牌可收缩，滚动可操作账号、密码、错误提示与提交。

#### Scenario: 新风格登录装饰与共享逻辑

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::新风格登录装饰与共享逻辑
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::cheerful员工登录装饰与管理端隔离且失败关闭
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端变体不套用员工端下移位置
- Assertion scope: 确认同一 SharedLoginPage 和表单实现，cheerful 员工端有原创装饰，管理端无装饰或下移留白。两端认证失败不调用成功回调。

#### Scenario: 管理端共享登录布局

- Test/check:
  - [X] pandora_actions/test/core/auth/shared_login_page_test.dart::管理端共享登录布局
- Assertion scope: 检查两端唯一表单与管理端双栏、浅色品牌及深色同布局，窄屏上下重排并滚动。大字两字段等高，通过键盘切换密码明文与遮蔽、错误和提交可达，连击只请求一次，认证或准入失败不进入工作区。

### Requirement: 管理端以发布构建加载当前页面所需资源

#### Scenario: 登录页首次进入

- Test/check:
  - [X] `pandora_actions/test/entrypoints_test.dart::管理端引导脚本使用产物内置渲染引擎且含构建占位符`
  - [X] `pandora_actions/test/entrypoints_test.dart::入口页面使用基础路径占位符且不引用外部域名`
  - [X] `pandora_actions/test/core/runtime/client_bootstrap_test.dart::启动不发起任何后端请求，只读取本机会话`
  - [X] `pandora_actions/test/core/auth/shared_login_page_test.dart::渲染与输入期间不发起任何后端请求`
  - [X] `pandora_actions/test/entrypoints_test.dart::文字层级全部映射内嵌中文字体（避免公网字体回退请求）`
- Assertion scope: 引导脚本固定本地 canvaskit、使用构建占位符且不引用外部域名；共享启动层只恢复和确认会话，员工端开屏经明确校验后按本规格预加载首页；登录渲染与输入不发后端请求；文本层级全部映射 NotoSansSC。
- Coverage note: 没有在最终 release 产物上记录真实网络瀑布，因此“加载所选引擎、不请求备用引擎/重复字体”的请求级证据仍是缺口；现有测试只证明静态配置与启动行为。

### Requirement: 管理端首屏静态资源传输具有明确预算

#### Scenario: 冷加载传输预算

- Test/check:
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::上界不超预算 → pass（任何浏览器都安全）`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::只有上界超预算 → inconclusive，交由浏览器工具判定`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::连下界都超预算 → fail（任何浏览器选用组合都超）`
  - [X] `pandora_actions/test/core/runtime/web_release_tool_test.dart::退出码不得让未判定通过冒充预算通过`
- Assertion scope: 工具按编码后正文与互斥引擎上/下界执行 16 MiB 分档：上界通过即 pass，只有上界超为 inconclusive，下界超为 fail；未判定通过不能以退出码 0 冒充通过。
- Coverage note: 这些用例锁定预算判定逻辑，但没有对最终镜像执行冷加载，真实静态正文字节、重传/预取计数和主程序/引擎/字体分列报告仍是缺口。

#### Scenario: 同版本暖加载

- Test/check:
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::暖加载缺少成功的冷加载前置 → 失败（结果不可解释）`
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::预算超限与暖加载未复用 → fail`
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::冷加载清空存储后仍有本站条目 → 失败（登录条件可能残留）`
- Assertion scope: 暖加载必须以成功冷加载为前置；静态响应正文未复用即失败；冷加载清空存储后仍存在本站条目即失败。
- Coverage note: 没有对最终镜像执行正常暖加载，未记录 304/缓存来源与零正文证据；现有测试只锁定判定逻辑。

### Requirement: 浏览器加载验收区分冷暖缓存并记录真实可用时间

#### Scenario: 登录和业务页面分别测量

- Test/check:
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::代表页面被重定向到登录页 → 失败（不能冒充已登录代表页）`
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::没有真实登录准备 → 失败（不得造登录）`
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::缺少页面级就绪标记 → 失败（仅根首帧不代表页面可用）`
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::未渲染 / 不可命中 / 根首帧未出现 → 各自失败`
- Assertion scope: 代表页面被守卫重定向到登录页、没有真实登录准备、缺少页面级就绪标记、未渲染/不可命中/根首帧缺失均判失败，不允许只测空壳入口。
- Coverage note: 本次对齐没有最终镜像、真实登录脚本和浏览器报告，因此登录页与组织页的冷暖可用时间、资源瀑布、p50/最慢值和归档报告仍是缺口。

#### Scenario: 调试工具禁用了缓存

- Test/check:
  - [X] `pandora_actions/test/core/runtime/browser_acceptance_policy_test.dart::禁缓存诊断分组的异常只作警告，不改变结论`
- Assertion scope: 禁缓存诊断分组的异常只进入 warnings，不改变冷暖加载的通过/失败结论。
- Coverage note: 没有实际运行 DevTools Disable cache 诊断并生成分组报告；工具行为由纯判定测试锁定，真实诊断记录仍是缺口。
