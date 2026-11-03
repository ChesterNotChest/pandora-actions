# Spec Delta

## ADDED Requirements

### Requirement: 独立文档目录禁止与门禁

仓库根目录 SHALL NOT 存在独立 `docs` 目录，版本控制范围内 SHALL NOT 包含名为 `docs` 的目录。与变更相关的文档和验证资料 SHALL 放入对应 OpenSpec 变更或其归档。共享质量门禁 SHALL 检查这些约束，发现违反时失败。

#### Scenario: 根目录存在 docs

- **WHEN** 仓库根目录出现 `docs` 目录，包括空目录
- **THEN** 规格质量门禁失败并报告该路径

#### Scenario: 版本控制范围包含嵌套 docs

- **WHEN** 已跟踪或未忽略的未跟踪文件位于名为 `docs` 的目录中
- **THEN** 规格质量门禁失败并报告该路径

#### Scenario: 资料归档且无独立 docs

- **WHEN** 资料位于 OpenSpec 变更或对应归档中，且版本控制范围没有独立 `docs` 路径
- **THEN** 文档位置检查通过；被忽略的构建产物和缓存不作为仓库内容检查
