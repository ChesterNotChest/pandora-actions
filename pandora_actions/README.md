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
│   ├── core/                   共享：主题、路由基础设施、网络层
│   ├── field/                  员工端功能
│   ├── admin/                  管理端功能
│   ├── main_field.dart         ← 入口 A：员工端
│   └── main_admin.dart         ← 入口 B：管理端
├── assets/fonts/               内嵌中文字体（见下方「两个必需参数」）
└── test/
```

两个入口共享 `core/`，但产出**彼此独立**的产物。release 构建的 tree shaking
会剔除从各自入口不可达的代码，**管理端的代码不会进入员工端的包**。

### 构建命令

```bash
# 员工端 → Android APK
flutter build apk -t lib/main_field.dart

# 管理端 → Web 静态产物（由 pandora_server 托管于 /admins）
flutter build web -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn
```

### 本地开发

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
改一处必须改另一处，否则全部静态资源 404。

---

## 已知约束

### 浏览器原生 Ctrl+F 不可用

Flutter Web 将文字渲染到 canvas 上，**页面文字不存在于 DOM 中**（经实测确认：
`domInnerTextLength: 0`，语义树默认不构建）。因此浏览器查找、划词翻译、
自动化测试工具都无法访问页面文字。

HTML renderer（真 DOM）已在 Flutter 3.29 移除，**无退回真 DOM 的选项**。

**推论**：管理端**必须**在应用内提供搜索/筛选能力。这是功能要求，不是可选项。

### 开发环境前置：Windows 开发者模式

构建带原生插件的工程需要符号链接支持。若报错
`Building with plugins requires symlink support`，需开启：
`设置 → 系统 → 开发者选项 → 开发人员模式`。

---

## 相关文档

- 变更提案与设计：`openspec/changes/archive/2026-09-19-bootstrap-scaffold/`
- 能力规范：`openspec/changes/archive/2026-09-19-bootstrap-scaffold/specs/`
- 服务端工程：`../pandora_server/`
