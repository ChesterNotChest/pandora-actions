## ADDED Requirements

### Requirement: 生成工具链保持 SDK 一致

客户端生成 SHALL 使用所选 Flutter SDK 自带的 Dart，并报告所用工具路径与版本。所需 Dart 不存在时 SHALL 明确失败，SHALL NOT 静默借用 PATH 中其他 SDK；指定路径包含空格或经符号链接进入 SDK 时，仍 SHALL 保持同一 SDK。

#### Scenario: PATH 中有另一份 Dart
- **WHEN** 开发者指定 Flutter SDK，而 PATH 中的 Dart 属于另一个安装
- **THEN** 生成器使用指定 Flutter SDK 自带的 Dart，依赖解析继续遵守锁文件

#### Scenario: 缺少配对 Dart
- **WHEN** 所选 Flutter SDK 中找不到可运行的 Dart
- **THEN** 生成在修改客户端契约前失败，并给出所缺工具的定位信息
