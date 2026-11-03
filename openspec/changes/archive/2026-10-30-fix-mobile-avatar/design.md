# Design

## Context

已在开工 fetch 后将当前分支从 52c6124d 安全快进至 origin/dev@bb13a724。此前基于旧分支的整链新增方案已撤回，本计划替换之。CLI 解析的规划根为 D:/project/pandora-actions（nearest/repo），变更显式 anvil。现有 _pickAvatar 仅以 isUploadingAvatar 防重，pick await 期间没有保护，旁边提示是不可点击文本。实际 ImagePickerAvatarPicker 已调用 gallery，但锁定 image_picker_android 0.8.13+25 在 Android 15 及以下默认不用 Photo Picker。用户确认问题是点击无弹窗；没有连接的 ADB 设备，尚不能确定其设备唯一根因。

## Goals / Non-Goals

**Goals:** 提供明确可操作的选图入口，优先系统 Photo Picker，修复选图防重和错误反馈，验证真实适配器调用并产出可安装 APK 与截图。

**Non-Goals:** 重建上传/存储、改变现有立即上传交互、增加拍照/裁剪/预览确认、iOS 工程、进程回收恢复。Android retrieveLostData 缺口记录为后续，不把它与普通点击无弹窗混同。

## Decisions

1. 头像与显式 PaperButton 共用 _pickAvatar。页面增加独立 selecting 状态，在任何 await 前设置，用 finally 释放。等待期间展示“正在打开相册”并禁用两个入口；选择取消无错误无上传。上传阶段沿用控制器状态与成功/失败行为。按钮高度至少48，窄屏和1.3倍字号可达。
2. 真实适配器调用前检查 ImagePickerPlatform.instance；仅当是 ImagePickerAndroid 设置 useAndroidPhotoPicker=true，其他平台保持原实现。将当前锁定的 image_picker_android 与 image_picker_platform_interface 声明为直接依赖，不升级版本。gallery、1024上限、质量90、requestFullMetadata=false 保持。按锁定子包官方说明验证配置，而不依赖总包过时描述。旧 Android 回退交给插件 ActivityResultContract，不手写原生 Intent、不请求整库读取权限。参考 https://pub.dev/packages/image_picker_android 。
3. 把平台异常转换为选图专用安全错误文案：权限拒绝建议系统设置中允许照片访问；无可处理相册入口建议检查系统相册/文件应用；MissingPluginException 提示完全关闭重开/安装最新完整版本；already_active 提示关闭已打开的相册后重试；其余异常统一提示无法打开相册。页面只呈现安全文案，不显示插件堆栈。
4. 开始选择捕获当前 FieldPageDependencies 的 AuthSession（测试无运行时则为null）；结果/错误处理前核对当前快照和 mounted，改变则丢弃。调用 uploadAvatar 前在同一同步段复核。上传已开始后的全局会话缓存隔离沿用现有会话数据源生命周期，本轮不宣称新修复其内部异步实现。
5. 先用可控 AvatarPicker 复现重复调用/不明确失败，再补控件与真实 ImagePicker 适配器测试。Android platform fake 验证 Photo Picker 属性启用，ImagePicker fake 验证 gallery 参数与字节读取；这些不证明手机原生窗口。构建 APK 验证原生插件编译接入；若有 ADB 设备再实测。截图供用户审核，审核前不提交；之后按官方 verify/sync、anvil-test-plan、archive 收尾。

## Risks / Trade-offs

- 缺少设备时不能声称原生窗口实测通过；需用户在受影响手机安装本次 APK 验收。
- Photo Picker 是否可用依系统版本/组件，插件提供兼容回退；没有任何可用系统处理程序时只能明确提示恢复建议。
- 部分权限异常代码依系统实现，保留安全通用兜底，不未经证据添加媒体权限。
- Windows pub get 可能受 symlink 支持限制，若出现如实记录并采用不改系统配置的可验证构建路径。
