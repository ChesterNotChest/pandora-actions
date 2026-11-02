# Test Plan

## frontend--field-profile

### Requirement: 头像选择入口可达与过程反馈

#### Scenario: 头像与按钮均可打开选图

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::avatarAndButtonOpenPicker
  - [X] pandora_actions/test/shared/avatar_picker_test.dart::androidPhotoPickerAndGalleryOptions
- Assertion scope: 两处点击分别启动一次选择，显式按钮高度至少48，未进入资料表单。Android 实现启用 useAndroidPhotoPicker；适配器真实调用 gallery、1024、质量90和关闭元数据并读回字节；非Android不改选择实现。
- Coverage note: 应用侧入口、适配器配置和参数可由测试证明；Android 系统窗口显示与旧系统回退仍需真机验收。

#### Scenario: 等待选择时防重与取消恢复

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::selectionBusyAndCancel
- Assertion scope: 等待选择时显示状态、两处入口禁用，快速重复点击只调用一次；取消无上传无错误，旧头像保持且可再次选择。

#### Scenario: 选图失败明确提示并可重试

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::pickerFailureAndRetry
- Assertion scope: 参数化权限、无系统处理程序、插件缺失、already_active及其他平台异常的安全提示、恢复建议，旧头像不变，重试入口恢复可用。

#### Scenario: 过期选择不上传

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::staleSelectionIsDiscarded
- Assertion scope: 销毁或替换会话后完成选择/异常：无上传、无旧提示、无销毁后状态异常。

## 设备与构建补充

- Test/check:
  - [X] flutter build apk --debug --no-pub -t lib/main_field.dart
- Assertion scope: Android 应用与原生选择器插件可编译生成 APK；不表示手机窗口已实测。
- Coverage note: Android系统窗口需受影响设备验收：进入我的，点击头像/修改头像，观察选择器出现，选择PNG/JPEG上传；另验取消和连续点击。当前无连接设备，不能用替身测试或截图代替原生验收。
