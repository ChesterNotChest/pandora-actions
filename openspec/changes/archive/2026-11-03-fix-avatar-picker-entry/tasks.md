# Tasks

## 1. 官方插件注册与构建/CI 门禁

- [x] 1.1 用官方 `flutter pub get` 生成 `GeneratedPluginRegistrant.java`（Windows symlink 限制用官方 `flutter config --no-enable-windows-desktop` 临时绕过，生成后恢复），验证注册表包含全部 5 个原生 Android 插件
- [x] 1.2 新增只读检查器 `scripts/ci/check_android_plugin_registrant.py`：注册表缺文件/少插件即失败；`--apk` 校验实际 dex；7 项单元测试通过，不生成、不改写注册表
- [x] 1.3 接入 `scripts/ci/run_checks.py frontend-android-plugin` 与 `.github/workflows/ci.yml` 的 `frontend` job；Linux CI 先官方 `pub get` 再校验注册表
- [x] 1.4 用官方注册表执行 `flutter build apk --release --no-pub -t lib/main_field.dart --android-project-arg=kotlin.incremental=false`，构建成功；`--apk` 校验通过（dex 保留插件注册记录与 image_picker Pigeon 通道）

## 2. 头像单入口交互

- [x] 2.1 删除 `ProfileOverviewSection` 的「修改头像」按钮、`avatarButtonKey` 与按钮禁用态，头像保持 56×56（≥48）点击目标；页面不再出现按钮文案
- [x] 2.2 提示改为“点击头像更换，选择后自动上传”，保留选图/上传中状态、成功「头像已更新」提示、失败内联提示与“重新选择”入口
- [x] 2.3 扩充 `describeAvatarPickerError`：`channel-error`、`no_activity`、`no_valid_media_uri` 给出可恢复且不泄露平台细节的文案；适配器单测通过

## 3. 测试与验收

- [x] 3.1 更新 `profile_avatar_test.dart`：仅点头像触发选图、无按钮、自动上传、成功提示、取消/失败/过期/防重；该文件通过
- [x] 3.2 更新 `profile_avatar_entry_visual_test.dart` 以头像为入口；ready/selecting/error 三张截图生成成功
- [x] 3.3 `flutter analyze --no-pub` 无问题；头像相关测试 23 项通过；检查器单测 7 项通过；CI 基础设施单测 112 项通过（5 skipped）
- [x] 3.4 `openspec validate fix-avatar-picker-entry --strict --no-interactive` 通过，验证记录写入 `verification.md`

## Workflow follow-up

- 用户审核头像截图与真机效果后，再按仓库流程提交/归档；本代理不提交、不推送、不操作手机。
- 主代理在 Android 16 / V2425A 上安装 `avatar-fix-artifact/pandora-field-1.0.1-avatar-fix.apk`，验证点击头像弹出系统相册、选择后自动上传成功、取消与失败可重试。
