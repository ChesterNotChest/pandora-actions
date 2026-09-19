# repo-layout Specification

## Purpose
TBD - created by archiving change bootstrap-scaffold. Update Purpose after archive.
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

### Requirement: 提交信息禁止署名尾注

提交信息 SHALL NOT 包含任何形式的署名或生成标记。提交的作者身份 SHALL 只有实际提交者本人。

工具参与编写代码不改变提交的作者归属；把工具写进提交信息，等于把不属于提交者的身份混入项目历史。

#### Scenario: 无协作者尾注
- **WHEN** 检查任一提交的完整信息
- **THEN** 不包含 `Co-Authored-By:` 形式的尾注

#### Scenario: 无生成工具标记
- **WHEN** 检查任一提交的完整信息
- **THEN** 不包含任何标明「由某工具生成」的文本或图标

#### Scenario: 修正既有提交
- **WHEN** 检查仓库中全部提交
- **THEN** 无一包含上述两类内容

### Requirement: 提交信息采用条目式格式

提交信息 SHALL 由若干行条目组成，每行描述一条变更。每行的格式为：

```
- <关键字> <中文短句>
```

即：连字符、空格、大写英文关键字、空格、中文短句。

#### Scenario: 每行符合条目格式
- **WHEN** 检查提交信息中的每一行
- **THEN** 每行均以「连字符 + 空格 + 大写英文关键字 + 空格」开头，后接中文短句

#### Scenario: 关键字在允许集合内
- **WHEN** 检查条目使用的关键字
- **THEN** 关键字为 `NEW`（新增）、`AMEND`（修改既有行为或结构）、`FIX`（修复缺陷）三者之一

#### Scenario: 每条自足可读
- **WHEN** 单独阅读任一条目，不参考其它条目
- **THEN** 能读出这次改动做了什么

#### Scenario: 不出现无信息量的条目
- **WHEN** 检查条目内容
- **THEN** 不存在「更新了若干文件」「修复了若干问题」这类无法据此判断改动内容的条目

#### Scenario: 技术名词保留原文
- **WHEN** 条目涉及函数名、字段名、枚举值等标识符
- **THEN** 该标识符保持原样，不被翻译或意译

