# Design

## Context

- 客户端：Flutter 3.47.5 / Dart 3.13.4，`image_picker 1.2.4`、`image_picker_android 0.8.13+25`。Android 16 起 image_picker 强制走系统 Photo Picker，`useAndroidPhotoPicker` 在该版本没有作用。
- 构建：本机 Windows 未开启开发者模式，`flutter pub get` 在创建 Windows 插件符号链接时以 1 退出；候选 APK 因此使用 `flutter build apk --release --no-pub ...` 构建。
- 真机证据：`pandora-field-1.0.1-dev.20261103-23-233b07e.apk` 的 `classes.dex` 里没有 `dev.flutter.pigeon.image_picker_android.ImagePickerApi.*` 通道，也没有任何 `io.flutter.plugins.imagepicker` 类；`build/.../mapping/release/usage.txt` 列出 48 个被 R8 删除的 `io.flutter.plugins.imagepicker.*` 类，只有被 Manifest 引用的 `ImagePickerFileProvider` 保留。同一 APK 里 `flutter_secure_storage`、`path_provider`、`jni*` 等插件类也被删除。
- 真因：`flutter_tools/lib/src/runner/flutter_command.dart` 的 `regeneratePlatformSpecificToolingIfApplicable` 在 `shouldRunPub == false`（即 `--no-pub`）时直接返回，跳过 `GeneratedPluginRegistrant.java` 生成；而 Dart 侧 `dart_plugin_registrant.dart` 仍由构建目标生成并执行 `ImagePickerAndroid.registerWith()`。于是 Dart 使用 Pigeon 通道、原生没有对应 handler，抛 `PlatformException(code: 'channel-error')`，被现有兜底文案显示成「无法打开相册」。
- 现有交互：头像与「修改头像」按钮共用选图流程；选图后自动上传、成功显示 SnackBar，失败在身份卡内显示可重试提示。本次要去掉重复按钮并补齐失败原因区分。

## Goals / Non-Goals

**Goals:**

- 点击头像即可打开 Android 系统相册/照片选择器，选择后自动上传，成功与失败都有明确结果。
- 删除「修改头像」按钮，头像成为唯一入口且点击目标不小于 48×48 逻辑像素。
- 让 `--no-pub` 构建也包含全部已声明插件，避免再次出现“编译成功、运行时插件缺失”。
- 选图错误能区分“插件未加载”“没有可用选择器”“权限/已打开”等原因。

**Non-Goals:**

- 不改后端头像上传/读取合同、数据库或 OpenAPI。
- 不引入裁剪、拍照、多选或审核流程。
- 不在本代理内操作真机、安装 APK 或抓取手机日志（由主代理负责）。
- 不修复与本变更无关的其他用户 ID 显示代码。

## Decisions

### D1：只用 Flutter 官方路径生成注册表

Flutter 3.47 的 `FlutterCommand.regeneratePlatformSpecificToolingIfApplicable` 在 `shouldRunPub == false`（`--no-pub`）时直接返回，所以全新工作区直接 `flutter build apk --no-pub` 不会生成 `GeneratedPluginRegistrant.java`。受支持的生成入口是 Flutter 自己：

```text
flutter pub get
  → FlutterProject.regeneratePlatformSpecificTooling
  → refreshPluginsList + injectPlugins
  → android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
```

- 生成后再执行 `flutter build apk --no-pub`；`--no-pub` 只是“不再跑 pub get”的性能开关，不能作为全新工作区的第一条命令。
- 本机 Windows 未开启开发者模式、`flutter pub get` 会在 Windows 桌面插件 symlink 处失败。此时用官方配置临时关闭 Windows 桌面支持：`flutter config --no-enable-windows-desktop` → `flutter pub get` → 生成后恢复设置（或直接开启开发者模式）。不移动 `windows/` 目录、不手写注册表。
- 不采用 `MainActivity` 单插件注册或 Gradle 自写解析器：它们只能覆盖 image_picker，注册表静默失败时其他插件（安全存储、路径等）仍然缺失，且把“构建流程错误”伪装成“代码已兜底”。
- 本机实测：上述 `pub get` 退出码 0，官方注册表同时包含 `FlutterSecureStoragePlugin` 与 `ImagePickerPlugin`；随后 `--no-pub` 构建出的 APK 保留插件通道。

### D2：构建/CI 对实际注册表与 APK 强制校验

新增只读门禁 `scripts/ci/check_android_plugin_registrant.py`：

- 从 `.flutter-plugins-dependencies` + 各插件 `pubspec.yaml` 计算**期望**的原生 Android 插件（只有 `pluginClass` 的插件；`dartPluginClass` 不要求原生注册）。
- 检查官方 `GeneratedPluginRegistrant.java` 存在且每个期望插件都有 `new <package>.<class>()`；缺失时给出 `flutter pub get`、Windows symlink 处理与“不要先用 --no-pub”的可操作提示。
- 传 `--apk` 时读取实际 APK 的 `classes*.dex`，确认每个插件的注册记录（`Error registering plugin <name>, ...` 或完整类名）以及 `dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages` 通道仍在；缺失即失败。
- 门禁只读，绝不生成或补写注册表；注册表只能由 Flutter 工具产生。

接入：

- `scripts/ci/run_checks.py` 新增 `frontend-android-plugin`：先 `flutter pub get --enforce-lockfile`（官方生成），再跑注册表检查。
- `.github/workflows/ci.yml` 的 `frontend` job 增加该步骤；Linux 自托管 runner 没有 Windows symlink 限制。
- APK 构建后由构建者/发布步骤执行带 `--apk` 的同一检查；`scripts/build-field-apk.py` 把官方 `pub get`、注册表校验、`--no-pub` 构建、APK 校验串成一条强制路径，README 给出等价的手工命令。

### D3：错误映射区分插件未加载与真正无相册

`describeAvatarPickerError` 增加：

- `channel-error`：Pigeon 原生 handler 不存在，提示“相册组件未加载，请完全关闭应用后重开；仍无法使用时请安装最新完整版本”。
- `no_activity`：插件此刻没有前台 Activity，归入“没有可用的图片选择器/请重开应用”的可恢复提示。
- `no_valid_media_uri`：与 `no_valid_image_uri` 同一类“无法读取所选图片”。

仍然只展示受控文案，不拼接 `PlatformException.message`（可能含路径）。

### D4：头像单入口与结果反馈

- `ProfileOverviewSection` 删除 `avatarButtonKey` 与「修改头像」`PaperButton`；头像由 `UserAvatar` 的 `onTap` 承担，半径 28（直径 56 ≥ 48）。
- 提示文案改为“点击头像更换，选择后自动上传”，让用户明确选择后会自动提交。
- 选择阶段沿用页面级 `_isSelectingAvatar` 防重和“正在打开相册”；上传阶段沿用控制器 `ProfileAvatarPhase.uploading` 与“正在上传头像”。
- 成功保留 SnackBar「头像已更新」；上传/选图失败保留身份卡内 `ProfileNotice` 与“重新选择”动作，旧头像不清空。

### D5：测试与验证分层

- Widget 测试：点击头像调用一次 picker、页面不存在「修改头像」按钮、自动上传且成功提示、取消/失败/过期/防重。
- 适配器测试：真实 `ImagePickerAvatarPicker` 的 gallery 参数与 `useAndroidPhotoPicker` 属性保持；新增 `channel-error` 等错误文案断言。
- 构建验证：官方 `flutter pub get` 生成注册表 → 检查器校验注册表 → `--no-pub` 构建 release APK → 检查器带 `--apk` 校验 dex 中的注册记录与 image_picker Pigeon 通道。
- 检查器单测覆盖：全量通过、缺注册表、少插件、dev 依赖忽略、Dart-only 插件忽略、APK 缺通道、APK 缺注册记录。
- 真机窗口验收由主代理完成；本代理不执行 adb 安装或手机操作。

## Risks / Trade-offs

- [Windows symlink 权限阻断官方 `pub get`] → 开启开发者模式，或用官方 `flutter config --no-enable-windows-desktop` 临时关闭桌面插件 symlink 后执行 `pub get`，完成构建再恢复；CI 的 Linux runner 不受影响。
- [旧工作区遗留的过期注册表] → 检查器按当前 `.flutter-plugins-dependencies` 逐个插件校验，缺少任一原生插件即失败；实际 APK 再验一次 dex。
- [APK 检查依赖注册表日志字符串] → 这些字符串来自 `@Keep` 的官方注册表，已用真实 APK 验证；若 Flutter 未来改模板，检查器会明确失败并由维护者更新只读断言，而不是静默放行。
- [`channel-error` 也可能由其他通道问题引起] → 文案只提示“组件未加载/重开或安装完整版本”，不声称“没有相册”，并保留重新选择入口。
- [CI 增加一次 `pub get`] → 使用 `--enforce-lockfile`，耗时可控；它换来“注册表缺失即红”的硬门禁。
