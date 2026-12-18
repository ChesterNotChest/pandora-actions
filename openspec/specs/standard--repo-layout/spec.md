# standard--repo-layout Specification

## Purpose

仓库自身的形状：顶层产品与规格内容收敛为三个目录，另保留仓库基础设施目录、客户端工程同时承载两端、忽略规则覆盖三套工具链。

> 提交信息的格式与「不得署名」两条**已移至 `standard--code-style`**。移而不是复制：那边讲的是「人写东西时的规矩」，这边讲的是「仓库的形状」，两处都放会漂移。见 `openspec/specs/standard--code-style/spec.md`。

## Requirements

### Requirement: 仓库顶层结构
仓库根的产品与规格目录 SHALL 为 `openspec/`、`pandora_actions/`、`pandora_server/`；仓库基础设施目录（如 `.git/`、`.github/`、`githooks/`、`scripts/`）及仓库级文件可保留，不得借此另建平行业务或文档目录。

#### Scenario: 顶层结构符合约定
- **WHEN** 列出仓库根目录
- **THEN** 产品与规格内容只在 `openspec/`、`pandora_actions/`、`pandora_server/` 三个目录；其余目录仅承担仓库基础设施职责

#### Scenario: 遗留目录已清除
- **WHEN** 检查 `pandora_server/` 的内容
- **THEN** 不存在 `backend/` 或 `frontend/` 目录

### Requirement: 客户端工程承载两个端
`pandora_actions/` SHALL 是 Flutter 客户端工程的唯一位置，并 SHALL 同时承载员工端与管理端的界面代码。

#### Scenario: README 说明管理端位置
- **WHEN** 阅读 `pandora_actions/README.md`
- **THEN** 文档明确说明管理后台 UI 位于本工程内，并指出其入口文件与构建命令

### Requirement: 版本控制忽略规则
仓库根 SHALL 提供 `.gitignore`，覆盖 Dart、Java、Node 三套工具链的构建产物，以及 IDE 与操作系统生成的临时文件。

#### Scenario: 构建产物不被追踪
- **WHEN** 本地完成一次 Flutter 构建与一次服务端构建后执行 `git status`
- **THEN** `build/`、`.dart_tool/`、`target/`、`node_modules/` 等构建产物均不出现在未追踪文件列表中

#### Scenario: IDE 与系统文件不被追踪
- **WHEN** 使用 IntelliJ IDEA 或 VS Code 打开工程、并在操作系统中浏览过目录后执行 `git status`
- **THEN** `.idea/` 中的用户级配置、`.vscode/` 以及 `.DS_Store`、`Thumbs.db` 等系统文件均不出现在未追踪文件列表中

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

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则、独立文档目录禁止与门禁 |
| 公共能力 | Feature | [71163446 提交、规格与仓库规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则、独立文档目录禁止与门禁 |
| 公共能力 | Story | [71163455 仓库顶层结构与忽略规则](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163455) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Story | [71305951 独立文档目录门禁](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71305951) | 独立文档目录禁止与门禁 |
