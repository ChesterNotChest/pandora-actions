# Spec Delta

## ADDED Requirements

### Requirement: 原生插件注册随 Android APK 构建生成

Android APK 构建 SHALL 使用 Flutter 官方工具生成并包含当前依赖图中全部声明原生 Android 插件的注册；SHALL NOT 手写注册表或以单插件旁路代替。`--no-pub` SHALL 仅可在官方工具已生成注册表后使用，SHALL NOT 作为干净工作区的首条构建命令。构建产物缺少任一原生插件注册时 SHALL 判定构建失败，SHALL NOT 以“编译成功”交付。

#### Scenario: 干净工作区生成完整注册表

- **WHEN** 在干净工作区按官方路径完成依赖解析并构建 Android APK
- **THEN** APK 包含依赖图中每个原生 Android 插件的注册，系统图片选择等已声明能力在产物中可用

#### Scenario: 注册表缺失或遗漏插件

- **WHEN** 构建前缺少 Flutter 官方插件注册表，或注册表遗漏任一原生 Android 插件
- **THEN** 构建门禁失败并指出缺失插件，不交付“编译成功但运行时缺少插件”的 APK

#### Scenario: 干净工作区直接使用 --no-pub

- **WHEN** 干净工作区未经官方依赖解析和注册表生成直接执行 `--no-pub` 构建
- **THEN** 门禁识别注册表缺失或过期并失败，给出先执行依赖解析的修复指引

### Requirement: 干净工作区与 cherry-pick 后从锁定依赖重建

干净检出、新建工作区或 cherry-pick 后，SHALL 将依赖解析结果、Flutter 生成的原生插件注册表、构建目录与 APK 视为未生成产物，SHALL NOT 假定其存在、复用其他工作区的旧内容或要求先手工搬运。构建 SHALL 先按依赖锁文件完成解析并重新生成构建期产物；生成物 SHALL NOT 作为源码提交或替代依赖声明。

#### Scenario: 干净工作区首次构建

- **WHEN** 工作区没有 `.dart_tool`、插件注册表、`build/` 或 APK 时执行标准构建入口
- **THEN** 构建先完成锁定依赖解析并重新生成注册表与产物，不因缺失生成物而失败或退回复用旧缓存

#### Scenario: cherry-pick 到新工作区

- **WHEN** 将提交 cherry-pick 到没有依赖解析结果和构建产物的新工作区后构建
- **THEN** 构建按当前锁文件和源码重新解析、生成并构建，不把原工作区的注册表、构建目录或 APK 当作已存在

#### Scenario: 锁文件或依赖变化

- **WHEN** 依赖锁文件或插件声明发生变化后构建
- **THEN** 构建重新解析并生成新的注册表与产物，不复用旧注册表或旧 APK，门禁发现过期产物时失败

### Requirement: 系统图片选择能力经真实 APK 验证

涉及系统图片选择的变更 SHALL 在干净构建的可安装 APK 上，于受影响 Android 设备验证系统选择器真实打开、选择并返回结果；widget、替身、截图或仅编译成功 SHALL NOT 代替。实现 SHALL 使用系统或插件提供的正常 Photo Picker 流程，SHALL NOT 为此新增不必要的广泛存储权限；系统版本差异与回退 SHALL 由系统或插件处理，SHALL NOT 绑定特定 Flutter 版本或绕过系统选择器。

#### Scenario: 真机打开并返回图片

- **WHEN** 在受影响 Android 设备安装干净构建的 APK，点击头像选图入口并选择图片
- **THEN** 系统图片选择器真实打开并返回所选图片，应用继续完成后续上传流程，不以截图或替身测试宣称通过

#### Scenario: 取消或系统回退

- **WHEN** 用户取消选择，或设备系统没有可用的 Photo Picker 而由插件/系统回退处理
- **THEN** 应用保持可用且不崩溃，取消不产生上传，回退路径不需要额外的广泛存储权限

#### Scenario: 权限保持最小化

- **WHEN** 检查选图相关 Android 权限声明与运行路径
- **THEN** 未为系统图片选择新增不必要的广泛存储权限；正常 Photo Picker 的媒体访问由系统选择结果授予

