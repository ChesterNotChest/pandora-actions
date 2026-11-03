# Tasks

## 1. 系统选图适配器

- [X] 1.1 按 frontend--field-profile / 头像选择入口可达与过程反馈 / 头像与按钮均可打开选图，启用 Android Photo Picker，声明现有锁定直接依赖；通过 avatar_picker_test.dart::androidPhotoPickerAndGalleryOptions 验证配置、参数、字节与非Android路径。
- [X] 1.2 按同一要求 / 选图失败明确提示并可重试，提供平台异常安全文案；通过 profile_avatar_test.dart::pickerFailureAndRetry 验证提示和恢复。

## 2. 页面入口与异步状态

- [X] 2.1 实现明确按钮与选图阶段防重，运行 profile_avatar_test.dart::avatarAndButtonOpenPicker、selectionBusyAndCancel，覆盖同一要求对应两个场景。
- [X] 2.2 按同一要求 / 过期选择不上传，实现会话变化和销毁后的丢弃，运行 profile_avatar_test.dart::staleSelectionIsDiscarded。
- [X] 2.3 运行资料页、头像组件及API回归和静态分析；核对测试计划定位与断言后仅更新映射复选框，生成手机尺寸截图供用户审核。

## 3. Android 构建

- [X] 3.1 执行 flutter build apk --debug --no-pub -t lib/main_field.dart，交付 APK 或记录确切构建阻塞；检查 ADB 设备可用性，如有设备验证系统弹窗，未连接时明确设备验收缺口。

## Workflow follow-up

- 用户截图审核后提交；使用官方 verify、sync，调用 anvil-test-plan 维护同步后的映射，再 archive。未批准前不提交或归档。
