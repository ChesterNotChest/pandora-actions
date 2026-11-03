# Proposal

## Why

真机（Android 16 / V2425A）上点击「我的」头像后不弹系统相册，页面提示「无法打开相册」。调查发现候选 APK 使用 `flutter build apk --no-pub` 构建：Flutter 3.47 在 `shouldRunPub == false` 时跳过 `GeneratedPluginRegistrant.java` 生成，release R8 随即把未被引用的全部 Android 插件类裁掉；Dart 侧仍注册并调用 image_picker 的 Pigeon 通道，于是得到 `channel-error`，被现有兜底文案误报成「无法打开相册」。同一 APK 里安全存储、路径等插件也一并缺失，属于会重复出现的构建陷阱。

同时，「我的」页既允许点头像又提供「修改头像」按钮，与本次要求的单一入口交互重复；成功后的结果提示只覆盖上传成功，选图失败仅有内联提示，用户难以区分「选图器没打开」和「上传失败」。

## What Changes

- 点击「我的」现有头像即调用 Android 系统相册/照片选择器；不再要求先进入资料编辑页。
- 选择图片后立即上传：上传中显示进度并防重；成功提示「头像已更新」，失败保留旧头像并给出可重试的明确原因；取消选择不改头像、不报错。
- 删除多余的「修改头像」按钮及对应测试/视觉入口，头像本身作为唯一且不小于 48 逻辑像素的点击目标。
- Android 端不再手写注册表或做单插件旁路：改用 Flutter 官方 `flutter pub get` 生成完整的 `GeneratedPluginRegistrant.java`，再执行 `--no-pub` 构建。Windows 缺少 symlink 权限时，用官方 `flutter config --no-enable-windows-desktop` 临时绕过（或开启开发者模式），生成后恢复设置。
- 新增构建/CI 门禁：校验官方注册表包含所有原生 Android 插件，并对实际 APK 的 dex 校验注册记录与 image_picker Pigeon 通道；缺失即失败，不再让“编译成功、运行时无插件”的 APK 流出。
- 选图异常映射补充 Pigeon `channel-error`、`no_activity`、`no_valid_media_uri` 等代码：插件未加载与真正无相册入口分开提示，不暴露平台原始异常。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-profile`: 「头像选择入口可达与过程反馈」由“头像 + 修改头像按钮”双入口改为“仅点击头像”单入口；选择后自动上传并明确告知成功/失败结果；Android 系统选图与插件注册失败均可恢复。

## Impact

- 前端：`pandora_actions/lib/field/features/profile/profile_overview.dart`、`field/pages/field_profile_page.dart`、`shared/avatar/avatar_picker.dart` 及相关头像测试、截图用例。
- 构建/CI：`scripts/ci/check_android_plugin_registrant.py`、`scripts/build-field-apk.py`、`scripts/ci/run_checks.py`、`.github/workflows/ci.yml`、`pandora_actions/README.md`；不修改 Android 源码注册逻辑，不引入自写注册表。
- 规格：`openspec/specs/frontend--field-profile/spec.md` 的对应需求与场景。
- 不涉及后端接口、数据库、OpenAPI 或头像上传/存储合同变更。
