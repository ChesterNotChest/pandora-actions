# standard--repo-layout Specification

## Purpose

仓库自身的形状：顶层只留三个目录、客户端工程同时承载两端、忽略规则覆盖三套工具链。

> 提交信息的格式与「不得署名」两条**已移至 `standard--code-style`**。移而不是复制：那边讲的是「人写东西时的规矩」，这边讲的是「仓库的形状」，两处都放会漂移。见 `openspec/specs/standard--code-style/spec.md`。

## Requirements

### Requirement: 仓库顶层结构
仓库根 SHALL 仅包含 `openspec/`、`pandora_actions/`、`pandora_server/` 三个顶层目录，以及仓库级文件（`.git/`、`.gitignore`、`README.md`）。

#### Scenario: 顶层结构符合约定
- **WHEN** 列出仓库根目录
- **THEN** 除仓库级文件外，仅存在 `openspec/`、`pandora_actions/`、`pandora_server/` 三个目录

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

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 公共能力模块（非业务表）](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Feature | [71163446 提交、规格与仓库规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
| 公共能力 | Story | [71163455 仓库顶层结构与忽略规则](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163455) | 仓库顶层结构、客户端工程承载两个端、版本控制忽略规则 |
