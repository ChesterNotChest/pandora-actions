# Verification

日期：2026-11-03。范围：`fix-avatar-picker-entry` 头像选图入口、错误反馈、Android 插件注册与构建/CI 门禁。未提交、未推送、未操作手机。

## 根因

- 真机直接异常（主代理捕获）：
  `PlatformException(channel-error, Unable to establish connection on channel dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages)`。
- 现有候选 APK `pandora-field-1.0.1-dev.20261103-23-233b07e.apk`：
  - Dart 侧 `libapp.so` 含 Pigeon 通道名；
  - `classes.dex` 没有任何 `io.flutter.plugins.imagepicker` 插件类，也没有该 Pigeon 通道；
  - R8 `build/app/outputs/mapping/release/usage.txt` 列出 48 个被删除的 `io.flutter.plugins.imagepicker.*` 类，仅 Manifest 引用的 `ImagePickerFileProvider` 保留；
  - 同一 APK 里 `flutter_secure_storage`、`path_provider`、`jni*` 等插件类也被删除。
- 触发条件：候选 APK 用 `flutter build apk --release --no-pub ...` 构建。Flutter 3.47 的
  `FlutterCommand.regeneratePlatformSpecificToolingIfApplicable` 在 `shouldRunPub == false`
  时直接返回，因此新工作区不会生成 `GeneratedPluginRegistrant.java`；Gradle 仍按
  `.flutter-plugins-dependencies` 编译插件 AAR、合并 Manifest，但没有任何 Java 代码引用插件类，release R8 将全部插件裁掉。
- 本机 Windows 未开启开发者模式，`flutter pub get` 在 Windows 桌面插件 symlink 处失败；候选构建因此绕过了官方 `pub get`，这是本次缺失的直接原因。

## 修复

- 不再手写注册表、不做 `MainActivity` 单插件兜底；`MainActivity.kt` 与 `android/app/build.gradle.kts` 保持原样。
- 官方生成路径：

  ```text
  flutter pub get
    → FlutterProject.regeneratePlatformSpecificTooling
    → refreshPluginsList + injectPlugins
    → android/app/src/main/java/io/flutter/plugins/GeneratedPluginRegistrant.java
  ```

  Windows symlink 限制用官方配置绕过：`flutter config --no-enable-windows-desktop` →
  `flutter pub get` → 完成后恢复设置（本机已恢复为 Not set）。
- 新增只读门禁 `scripts/ci/check_android_plugin_registrant.py`：
  - 校验官方注册表存在且包含每个声明了原生 `pluginClass` 的 Android 插件；
  - `--apk` 读取实际 APK 的 `classes*.dex`，校验插件注册记录与 image_picker Pigeon 通道；
  - 不生成、不补写注册表。
- `scripts/ci/run_checks.py` 新增 `frontend-android-plugin`（官方 `pub get` + 检查器）；`.github/workflows/ci.yml` 的 `frontend` job 执行该步骤。
- 头像交互：删除「修改头像」按钮；仅点击头像打开系统选图；选择后自动上传；成功 SnackBar、失败内联提示与重试；选图错误区分 `channel-error`/`no_activity`/`no_valid_media_uri`。

## 已验证

| 检查 | 命令/证据 | 结果 |
| --- | --- | --- |
| 官方注册表生成 | `flutter pub get`（Windows 桌面临时关闭） | 退出码 0；`GeneratedPluginRegistrant.java` 含 `ImagePickerPlugin`、`FlutterSecureStoragePlugin` 等 5 个原生插件 |
| 注册表门禁 | `python scripts/ci/check_android_plugin_registrant.py --project pandora_actions` | `OK`，5 个原生 Android 插件均存在 |
| APK 构建 | `flutter build apk --release --no-pub -t lib/main_field.dart --build-name=1.0.1-dev.avatar-fix --build-number=31 --android-project-arg=kotlin.incremental=false` | 退出码 0；`app-release.apk` 73,018,969 字节 |
| APK 门禁 | 同一检查器加 `--apk` | `OK`；dex 含 `dev.flutter.pigeon.image_picker_android.ImagePickerApi.pickImages`、`Error registering plugin image_picker_android`、`Error registering plugin flutter_secure_storage` |
| R8 保留 | `mapping.txt` | `FlutterSecureStoragePlugin -> v8` 等插件类保留；不再只剩 FileProvider |
| 静态分析 | `flutter analyze --no-pub` | `No issues found!` |
| 头像测试 | `flutter test --no-pub test/shared/avatar_picker_test.dart test/field/profile/profile_avatar_test.dart test/field/profile/profile_avatar_controller_test.dart test/shared/user_avatar_test.dart` | 23 项全部通过 |
| 截图 | `flutter test --no-pub test/field/profile/profile_avatar_entry_visual_test.dart --dart-define=AVATAR_ENTRY_CAPTURE_OUT=../openspec/changes/fix-avatar-picker-entry/evidence` | 3 张通过；`evidence/profile-avatar-{ready,selecting,error}.png` |
| 检查器单测 | `python -m unittest discover -s scripts/ci/tests -p test_check_android_plugin_registrant.py` | 7 项通过 |
| CI 基础设施单测 | `python -m unittest discover -s scripts/ci/tests` | 112 项通过，5 skipped |
| OpenSpec | `openspec validate fix-avatar-picker-entry --strict --no-interactive` | 通过 |

交付 APK：`E:\AI\pandora-actions\.cache\avatar-fix-20261103\pandora-field-1.0.1-avatar-fix.apk`
（73,018,969 字节，SHA-256 `70D7BC4703434831EE65E3E73BF3203651C4B8790D02B67E20DDA67EC480EBA3`）。
该 APK 使用官方注册表构建并通过 dex 门禁；包含同期其他代理尚未提交的用户 ID 显示改动。

## 设备与后续

- 真机验收由主代理完成：安装上述 APK，进入「我的」，点击头像应弹出 Android 16 系统相册；选择图片后自动上传并提示「头像已更新」；取消、选图失败与上传失败可恢复。
- 本代理未执行 adb 安装、未操作手机、未提交、未推送。
- 用户审核截图与真机效果后，再按仓库流程提交/归档。
