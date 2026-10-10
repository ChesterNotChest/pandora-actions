# standard--code-style Specification

## Purpose

仓库级的代码与提交书写规范，分为三类：提交信息的内容与格式、保证规范生效的 Git 钩子，以及脚本入库时的换行与执行位。它不规定 Java 或 Dart 源码的缩进、排版与命名。与 `standard--repo-layout` 的分工 —— 那边讲**仓库的形状**（顶层目录、工程承载、忽略规则），这边讲**人与工具写东西时的规矩**。

## Requirements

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
- **THEN** 关键字为 `NEW`（新增）、`AMEND`（修改既有行为或结构）、`FIX`（修复缺陷）**三者之一**，不得自造

#### Scenario: 每条自足可读
- **WHEN** 单独阅读任一条目，不参考其它条目
- **THEN** 能读出这次改动做了什么

#### Scenario: 不出现无信息量的条目
- **WHEN** 检查条目内容
- **THEN** 不存在「更新了若干文件」「修复了若干问题」这类无法据此判断改动内容的条目

#### Scenario: 技术名词保留原文
- **WHEN** 条目涉及函数名、字段名、枚举值等标识符
- **THEN** 该标识符保持原样，不被翻译或意译

### Requirement: 规范由入库的钩子执行

上述两条 SHALL 由一个**入版本控制**的 git 钩子执行，SHALL NOT 只靠约定或只存在于 `.git/hooks/`。

钩子 SHALL 能真正拒绝不合规的提交，而 SHALL NOT 只打印提示后放行 —— 一个放行的钩子比没有钩子更坏：它让人以为规矩有人守。

#### Scenario: 钩子在仓库内
- **WHEN** 检查仓库内容
- **THEN** 存在 `githooks/` 目录且其内容被版本控制，而不是只有 `.git/hooks/` 里的一份本地副本

#### Scenario: 启用方式
- **WHEN** 新克隆一份仓库
- **THEN** 执行一次 `git config core.hooksPath githooks` 即可启用，无需手工拷贝文件

#### Scenario: 不合规的提交被拒
- **WHEN** 提交信息不符合条目格式、用了集合外的关键字、或含署名尾注
- **THEN** 提交被拒绝，且不产生提交

#### Scenario: 合并提交不受阻
- **WHEN** 进行合并（信息由 git 生成，不适用本约定）
- **THEN** 钩子放行

> ⚠️ `core.hooksPath` 是**替换**而非叠加：一旦设置，`.git/hooks/` 完全不再被读。故钩子必须在仓库里有一份，否则每人手里一份副本、改了一处别人拿不到 —— 这条正是本要求存在的原因。

### Requirement: 脚本以 LF 检出并带执行位

入库的 shell 脚本 SHALL 以 LF 换行检出，SHALL 带可执行位。

Windows 上 `core.filemode` 为 false，git **不跟踪执行位** —— 本地 `chmod +x` 有效，入库后仍是 `100644`，Linux 上（CI 与部署）执行即报 `Permission denied`（exit 126）。故执行位 SHALL 显式补：

```bash
git add <脚本>
git update-index --chmod=+x <脚本>
```

核对：`git ls-files -s <脚本>` 应为 `100755`。

#### Scenario: 脚本的执行位正确
- **WHEN** 检查仓库中全部 `.sh` 与钩子脚本的执行位
- **THEN** 均为 `100755`，不存在 `100644`

#### Scenario: 钩子的换行符正确
- **WHEN** 检查 `githooks/` 下文件
- **THEN** 以 LF 检出 —— 钩子没有扩展名，`.gitattributes` 中针对 `*.sh` 的那条规则覆盖不到它，须另有规则

#### Scenario: 换行符不符时的症状可辨认
- **WHEN** 一个以 CRLF 检出的脚本在 POSIX 环境下被直接执行
- **THEN** 报 `bad interpreter: No such file or directory`，能据此定位到换行符而非脚本内容

## 与其他 capability 的关系

- **`standard--repo-layout`** —— 提交规范原在该 capability 下。移到此处是因为它讲的是**书写规范**而非**仓库形状**，与「脚本的换行与执行位」同类。移动而非复制：两处必然漂移。
- **`procedure--prototype-workflow`** —— 该 capability 规定原型的提交不审不查，与本 capability 的格式要求并行不悖：不审的是**代码**，格式仍照此执行。
