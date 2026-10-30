# 手机头像选择入口审核材料

截图为真实 Flutter 页面在390×844逻辑像素下渲染，使用测试账号和测试头像；不是Android系统相册窗口实测。

- `profile-avatar-ready.png`：头像及明确的“修改头像”按钮。
- `profile-avatar-selecting.png`：等待相册时禁用入口并显示独立状态文字。
- `profile-avatar-error.png`：模拟相册拒绝访问后的安全提示和重新选择入口。

应用侧验证日志在仓库本机 `.cache/`（不进入提交）：

- `fix-mobile-avatar-tests.log`：157项个人资料、头像组件及API回归完成。为绕开本机Dart 3.13.3优化JIT崩溃，用同一Flutter SDK的Dart启动flutter_tools.snapshot，临时传入 `--optimization-counter-threshold=-1`；未改SDK或项目构建配置。
- `fix-mobile-avatar-final-ui.log`：最终页面状态布局下14项入口/适配器/截图定向检查通过。
- `fix-mobile-avatar-visual.log`：最终三张截图重渲染通过。
- `fix-mobile-avatar-analyze.log`：静态检查无问题；随后只补充截图等待帧。

Android构建尚未完成，没有本次可交付APK：

- `fix-mobile-avatar-build.log`：`flutter build apk --debug --no-pub -t lib/main_field.dart`在本机Dart 3.13.3编译器内触发0xC0000005，已尝试保留旧缓存后重建，仍失败。
- `fix-mobile-avatar-release-build.log`：release已通过Dart阶段，但本机NDK clang编译既有jni依赖x86时崩溃（0xC0000374）。
- `fix-mobile-avatar-release-arm64.log`：arm64定向release仍在kernel_snapshot_program阶段失败。
- 构建失败发生在宿主编译器/依赖编译阶段，未据此修改业务逻辑或系统设置。原Android构建缓存保留为`.dart_tool/flutter_build/c3d6cde28439ece1a124f8fcce28d98f-avatar-before`。

ADB检查无连接设备。受影响手机需使用包含本次修改的新安装包，分别点击头像和修改头像，确认系统照片选择器出现，再验取消、快速连点、合法PNG/JPEG上传与重开应用后的头像。当前不能宣称设备故障已经实测消除；可在健康Android构建环境继续打包。

仓库AGENTS.md要求用户截图审核通过前不提交。2026-10-30，用户在截图审核回复中明确要求新建 feat-app-head-portrait 分支、提交推送并向 dev 创建PR，作为本次提交授权。构建失败及无真机验收限制保持，未宣称手机症状已实测消除。随后按官方verify/sync、archive及anvil-test-plan同步流程收尾。截图测试默认输出到忽略的 .ci-artifacts/fix-mobile-avatar，避免归档后重建活动变更目录。
