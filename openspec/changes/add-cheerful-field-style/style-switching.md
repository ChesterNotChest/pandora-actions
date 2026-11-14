# 员工端新旧风格配置

没有本机偏好时缺省启用 cheerful；本机已保存选择优先。开发/构建时可选择：

```powershell
flutter run -t lib/main_field.dart --dart-define=PANDORA_FIELD_STYLE=cheerful
flutter run -t lib/main_field.dart --dart-define=PANDORA_FIELD_STYLE=classic
```

配置仅影响员工端，管理端不读取此参数。大小写敏感，空值或未知值会明确报配置错误。

运行时由程序持有控制器，传入员工端根组件：

```dart
final style = FieldVisualStyleController(FieldVisualStyle.cheerful);
// 放在生产入口既有 RuntimeScope 内，保留原来的会话装配。
FieldApp(visualStyle: style);
// 程序需要切换时更新同一个控制器，无须更换路由或应用 Key。
style.value = FieldVisualStyle.classic;
style.value = FieldVisualStyle.cheerful;
// 持有方结束生命周期时释放控制器。
style.dispose();
```

“我的”页修改密码下方可直接切换“办公主题 / 卡通主题”，关闭为办公，开启为卡通；选择保存在本机，不写账号偏好或后端。保存失败会提示仅本次生效并可重试。截图使用测试注入的示例数据，测试入口不会进入生产产物。

生产入口 `fieldAppRoot` 创建带本机存储的控制器并等待恢复，之后注入 FieldApp。单独嵌入 FieldApp 时可传入控制器；无 store 的控制器仅内存切换，不宣称持久化。程序的 `style.value = ...` 只切换内存，`await style.select(...)` 同时保存偏好。
