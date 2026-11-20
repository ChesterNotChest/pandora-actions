# pandora_actions

Pandora Actions 的 **Flutter 客户端工程**。

> ⚠️ **管理后台 UI 也在本工程内。**
> 本工程同时承载「员工端」与「管理端」两个面。`pandora_server/` 只有后端，
> 找管理后台页面请来这里，不要在 `pandora_server/` 里找。

---

## 一个工程，两个入口，两套产物

```
pandora_actions/
├── lib/
│   ├── core/                   共享：入口运行时、会话/登录、错误、路由工具、主题、契约生成物
│   │   ├── api/adapters/       接口适配隔离层（当前未接：明确失败，见下「业务接口状态」）
│   │   ├── auth/               会话、统一登录界面、准入守卫
│   │   ├── errors/             统一失败类型 AppFailure
│   │   ├── runtime/            入口运行时上下文 RuntimeScope / ClientBootstrap
│   │   └── router/             通用路由工具（不含任何一端的路由表）
│   ├── field/                  员工端功能
│   ├── admin/                  管理端功能
│   ├── main_field.dart         ← 入口 A：员工端
│   └── main_admin.dart         ← 入口 B：管理端
├── assets/fonts/               内嵌中文字体（见下方「两个必需参数」）
├── openapi/                    服务端导出的契约（当前为暂定状态）
├── tool/                       结构校验、产物预算、浏览器加载验收
├── web/                        管理端 Web 入口页与引导脚本
└── test/
```

两个入口共享 `core/`，但产出**彼此独立**的产物。release 构建的 tree shaking
会剔除从各自入口不可达的代码，**管理端的代码不会进入员工端的包**。
结构约束可随时静态验证：

```bash
dart run tool/check_entrypoint_isolation.dart
```

它检查：两端 import 闭包互不含另一端、`lib/core/**` 不依赖端特有代码、
登录界面全工程只有一份实现、路由表不重复 `/admins` 前缀、
业务页面不直接消费生成 client。

### 构建命令

```bash
# 员工端 → Android APK（release 为默认）
flutter build apk -t lib/main_field.dart

# 管理端 → Web 静态产物（由 pandora_server 托管于 /admins）
flutter build web -t lib/main_admin.dart \
  --release --base-href=/admins/ --no-web-resources-cdn
```

#### Android APK 构建前置：插件注册表

`flutter build apk --no-pub` **不会**生成 `GeneratedPluginRegistrant.java`。在新工作区直接这样构建，APK 将不注册任何插件；头像选图在真机上报
`PlatformException(channel-error, ... Unable to establish connection on channel dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages)`。
受支持的顺序是先用 Flutter 官方 `pub get` 生成注册表，再用 `--no-pub` 构建：

```bash
cd pandora_actions
flutter pub get                                  # 官方生成 GeneratedPluginRegistrant.java

cd ..
python scripts/ci/check_android_plugin_registrant.py --project pandora_actions

cd pandora_actions
flutter build apk --release --no-pub -t lib/main_field.dart \
  --android-project-arg=kotlin.incremental=false

cd ..
python scripts/ci/check_android_plugin_registrant.py --project pandora_actions \
  --apk pandora_actions/build/app/outputs/flutter-apk/app-release.apk
```

Windows 若 `flutter pub get` 报 `Building with plugins requires symlink support`：
开启系统开发者模式；或临时执行 `flutter config --no-enable-windows-desktop` 后重跑
`flutter pub get`，构建完成再恢复设置。不要把 `--no-pub` 作为全新工作区的第一条构建命令。
CI 的 `frontend` job 会执行前两步；APK 发布前必须执行最后一步的 `--apk` 校验。
也可以直接使用 `python scripts/build-field-apk.py --build-name=... --build-number=...`，
它按上述顺序执行并在注册表或 APK 不合格时失败。

### 业务时区与 API 时刻

前端所有业务日期/墙钟使用构建参数 `PANDORA_TIME_ZONE`（默认 `+08:00`，
格式严格为 `±HH:MM`，例如 `+00:00`、`-05:00`、`+05:30`）。它必须与后端
`BUSINESS_ZONE` 一致；非法值会让启动明确失败，不会静默回退到设备时区或
`+08:00`。界面不解释该机制，用户只看到按业务时区呈现的日期与时间。

API 绝对时刻统一使用 UTC ISO 8601 `Z`、固定 3 位毫秒；日期字段
（如日志/报告日期）保持 `YYYY-MM-DD`，不做时区偏移。构建示例：

```bash
flutter build apk -t lib/main_field.dart \
  --dart-define=PANDORA_API_BASE_URL=https://<host>:<port> \
  --dart-define=PANDORA_TIME_ZONE=+08:00
```

### 本地开发

员工端 APK 通过 `--dart-define=PANDORA_API_BASE_URL=https://<host>:<port>`
指定后端地址。自签证书环境还需同时提供 `PANDORA_TLS_PIN_HOST` 和
`PANDORA_TLS_PIN_SHA256`（证书 DER 的 SHA-256，64 位十六进制）；这些是公开的
部署参数，可放入本机 JSON 文件后使用 `--dart-define-from-file=<path>` 构建。
正常系统信任链仍按默认方式验证；仅对指定主机、匹配指纹且处于有效期内的
证书追加原生信任。Web 仍由浏览器处理信任。换证书后须更新指纹并重新分发 APK。

从仓库根目录可用以下命令核对部署证书，`--host` 和 `--fingerprint` 也可分别
通过 `PANDORA_TLS_PIN_HOST`、`PANDORA_TLS_PIN_SHA256` 环境变量提供：

```bash
python scripts/ci/check_certificate_pin.py --host <host> --port <port> --fingerprint <sha256>
```

退出码 0 表示指纹、主机和有效期一致；1 表示不一致或证书内容无法判定；
2 表示无法连接或获取证书。此检查不替代客户端的 TLS 信任校验。

```bash
flutter run -t lib/main_field.dart     # 跑员工端
flutter run -t lib/main_admin.dart     # 跑管理端
```

---

## ⚠️ 管理端 Web 的两个参数不可省略

管理端 Web 的 `--no-web-resources-cdn` 与 `--base-href=/admins/` **都不是优化项，是必需项**。
去掉它们的后果是应用在内网环境下**完全不可用**。

这两条结论来自本项目的技术验证（spike），详见
`openspec/changes/archive/2026-09-19-bootstrap-scaffold/design.md` 的「技术验证结论」。

### `--no-web-resources-cdn`

本参数只用于 `flutter build web`。员工端 APK 是原生产物，不支持也不需要该 Web 专属参数；将它传给 `flutter build apk` 会直接报参数不存在。

Flutter Web 默认从 `www.gstatic.com` 加载 CanvasKit 渲染引擎（约 7MB）。
该 flag **默认为 on**，必须显式关闭才能改用产物内的本地副本。

若省略：中国网络环境或隔离内网下渲染引擎加载失败，**应用白屏**。

### 内嵌中文字体

`assets/fonts/NotoSansSC-VF.ttf` 经 `pubspec.yaml` 的 `fonts` 段落打包进产物，
并在 `lib/core/theme/app_theme.dart` 中通过 `fontFamily` 指定。

若省略：运行时遇到中文字符会向 `fonts.gstatic.com` 请求 Noto 回退字体
（实测约 17 个分片）。该域名在内网不可达，**中文将永久显示为豆腐块**。

> 实测：两项措施同时生效后，运行时外部请求数为 **0**，应用完全自包含。

### `--base-href=/admins/`

必须与 `pandora_server` 的挂载路径**完全一致**。两者是成对修改的关系，
改一处必须改另一处，否则全部静态资源 404。应用内路径不重复该前缀。

---

## 入口、会话与登录

- 入口负责绑定初始化、Web 路径路由、运行时信息与会话控制器，并把它们放进
  `RuntimeScope`；启动**不预取**任何登录后页面的业务数据。
- 登录界面**只有一份实现**：`lib/core/auth/login/shared_login_page.dart`。
  员工端用 `LoginVariant.field`（卡片下移、上方预留品牌留白，暂无 Logo 素材），
  管理端用 `LoginVariant.admin`。其它页面不得再写第二份登录界面。
- 会话按端隔离存储（`pandora.auth.session.field` / `.admin`）：管理端准入被拒或
  职位降级只清管理端会话，**不影响员工端登录态**。
- 退出登录以服务端撤销为准：撤销失败会如实提示并允许重试，不会宣称退出完成。
- 外壳接线：`AuthRouteGuard` + `AppRouter.createRouter(refreshListenable: session)`；
  未登录不得渲染工作区。签名与用法见
  `.cache/frontend-implementation/contracts/frontend--client-entrypoints.md`。

### 业务接口状态（本轮）

业务 API 后置（用户决定，见 `QUESTIONS.md` Q-96）：`openapi/openapi.json` 与
`lib/core/api/generated/**` 已随 dev 同步目标、日志接口，仍需保持与服务端派生契约一致，尚未绑定到页面。

- 生产默认注入 `UnavailableAuthRepository`：登录、退出、会话校验都**明确失败**
  （`AppFailure.backendUnavailable`），绝不伪登录、绝不自动进入工作区；
- 页面数据与操作各自定义可注入 port，**不得**直接消费生成 client 的响应 JSON；
- 真实适配的唯一接入点是 `lib/core/api/adapters/`；契约审核通过后在那里接入，
  页面与控制器无需改动；
- 测试只用显式替身（`test/core/auth/fakes.dart`），替身不是生产回退。

---

## 发布构建资源与验收工具

Web 发布前安装 `python -m pip install -r scripts/web-font-requirements.txt`，再运行仓库的
`scripts/build-admin-web.sh`。脚本在 Flutter 编译后生成首屏 WOFF2 和按需补字分片，
并校验当前 SDK 的全部候选映射、字形覆盖、字重轴与内容版本。直接运行
`flutter build web` 得到的是未经字体优化的中间产物，不能跳过后处理发布。

首屏包含固定文案、非 CJK 字符和 SDK 没有补字映射的源字符；其余字形仅在实际缺字时
由 Flutter 加载本地分片，不在空闲时下载整包。完整字体保留在源码和原生 APK，
每片同时保留用于自动微调笔画的参考字，防止裁字改变字重的边缘渲染。
Web 的 FontManifest 只引用首屏 WOFF2。所有字体位于内容版本路径，成功响应长期缓存；
入口仍重校验，字体内容变化会更换路径，发布和回滚无需手动清缓存。

真实浏览器检查：安装 `playwright` 和 Chrome，运行
`python scripts/check_web_fonts_browser.py --web-dir pandora_actions/build/web`。
脚本另建验收入口，对照完整字体与按需字体的 100/400/700/900 字重像素，检查中英语言下
的动态补字、空闲不预取及刷新复用缓存，截图写入 `.cache/web-font-acceptance/`。
也可先按脚本中的命令构建 `tool/font_loading_probe.dart`，再加 `--skip-build` 检查该新产物。
此检查使用本地验收服务，不能代替最终部署镜像的传输验收。

```bash
# 1) 结构边界（随时可跑）
dart run tool/check_entrypoint_isolation.dart

# 2) release 产物：base href、真实外部依赖、被选用的引擎、16 MiB 首屏正文预算
dart run tool/check_web_release.dart --build-dir build/web --base-href /admins/ \
  --json ../.cache/frontend-implementation/web-release-audit.json

# 3) 浏览器冷/暖加载验收（对最终镜像，冷、暖各 ≥5 次）
dart run tool/browser_load_acceptance.dart \
  --login-url https://<host>/admins/login \
  --page-url  https://<host>/admins/<已登录代表页面> \
  --chrome "<chrome.exe 路径>" --image-version <镜像 tag> \
  --login-script <真实登录脚本.js> \
  --page-marker "window.__pandoraPageReady === true" \
  --runs 5 --viewport 1440x900 --out build/perf
```

`browser_load_acceptance` 判定真实可用性，不接受"看起来像通过"：

- 每次运行记录**最终地址**；代表页面若与 `/login` 相同或被守卫重定向到登录页，
  直接判失败，不允许拿登录页冒充已登录代表页；
- 除根首帧与视图渲染外，代表页面必须有 `--page-marker`（该页面自身就绪的表达式）；
  确实只能看根首帧时须显式 `--allow-root-only-readiness`，结论降级为未验证；
- 代表页必须提供 `--login-script`（在登录页执行的**真实登录**）。没有真实 API/凭据时
  工具**如实失败**，不注入 token、不伪造会话；
- 冷/诊断分组清空本站存储后会核对 `localStorage` 条目数，登录条件残留即失败；
  暖加载必须以一次成功的冷加载为前置；
- 禁缓存诊断分组只作诊断，不改变结论；
- 退出码：**0 通过 / 1 失败 / 3 未验证（不得当成通过）/ 2 用法错误**。

缺 `--page-url` 直接失败：不允许只测空壳入口。
curl 的 TTFB/HEAD/Range 不能替代浏览器可用时间。

`check_web_release` 的判定口径（避免把"字符串出现"当成"会请求"）：

- 外部依赖只在**真实请求位置**判定：`index.html`/`manifest.json` 的资源属性、
  `_flutter.buildConfig.useLocalCanvasKit`、引导脚本的 `canvasKitBaseUrl`。
  内联 loader 中指向 gstatic 的惰性兜底字符串在本地引擎开启时不会被请求，只作说明。
- 引擎**同一浏览器只选一个变体**（Chromium 内核取 `chromium/`，其它取根目录；
  `preferWebParagraph` 未启用则不取 `webparagraph/`；`skwasm*`/`wimp*` 只在对应
  渲染器构建里选用）。工具给出**上界**与**下界**：上界即通过 → pass；
  连下界都超 → fail；只有上界超 → inconclusive，必须由浏览器验收工具对
  最终镜像按实际选用资源计数判定。
- gzip 变体要求只针对 **≥16 KiB 且可压缩** 的 JS/Wasm/字体/文本；PNG 等已压缩图片
  不算缺陷；`*.symbols`、`NOTICES*`、`version.json`、未注册的 service worker
  不参与预算。预压缩由 `scripts/precompress_admin_web.py`（构建钩子）生成。

`browser_load_acceptance` 缺 `--page-url` 直接失败：不允许只测空壳入口。
DevTools 禁用缓存的等价设置单独分组，不据此判定暖加载失效；
curl 的 TTFB/HEAD/Range 不能替代浏览器可用时间。

---

## 已知约束

### Flutter Web 文字与界面验收

本构建使用 CanvasKit。默认页面的 DOM `innerText` 实测为空，不能用浏览器原生查找代替全文阅读验收。
阅读、键盘交互、搜索与筛选以对应 OpenSpec 为准，不从渲染方式额外推导业务需求。

常规 `flutter test` 执行独立逻辑与控件测试；另可在真实 Chrome 运行相同交互场景：

```bash
flutter test --platform chrome test/chrome_ui_acceptance.dart
```

此入口显式调用，不重复加入原生测试发现集合。Flutter 3.47.5 在 Windows 的测试服务器有路径兼容问题，
若 CanvasKit 请求为 404，可在测试 Chrome 启动后，从其启动参数取得 `--remote-debugging-port`，另开终端执行：

```bash
node tool/browser_sdk_resource_bridge.mjs <调试端口> <Flutter-SDK目录>
```

辅助工具只向本机 Flutter 测试宿主提供该 SDK 已有的真实引擎文件，不处理业务接口。
本轮实际结果及限制见 [前端实施验收记录](../openspec/changes/archive/2026-10-20-implement-frontend-specs/verification.md)。

### 开发环境前置：Windows 开发者模式

构建带原生插件的工程需要符号链接支持。若报错
`Building with plugins requires symlink support`，需开启：
`设置 → 系统 → 开发者选项 → 开发人员模式`。

---

## 相关文档

- 变更提案与设计：`../openspec/changes/archive/2026-10-20-implement-frontend-specs/`
- 逐条覆盖记录：`../openspec/changes/archive/2026-10-20-implement-frontend-specs/coverage/`
- 入口／会话接收端口：`lib/core/auth/auth_repository.dart`、`lib/core/runtime/runtime_scope.dart`
- 能力规范：`../openspec/specs/`
- 服务端工程：`../pandora_server/`
