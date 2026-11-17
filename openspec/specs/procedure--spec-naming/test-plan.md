# procedure--spec-naming Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应检查已核对存在；`[ ]` 表示尚无确认覆盖。命名判断类要求没有可执行断言，如实标注，不把人工评审写成测试。

## Current Mapping

### Requirement: 新增 capability 以门类前缀命名

#### Scenario: 新增 capability 带前缀

- Test/check:
  - [X] githooks/pre-commit（第 84-92 行：`standard--|frontend--|backend--|procedure--` 前缀匹配）
- Assertion scope: 新增的 `openspec/specs/<cap>/spec.md` 或变更 delta 中，capability 名必须命中四个门类前缀之一，否则以非零退出并打印改法。

#### Scenario: 同一变更提议多个 capability

- Test/check:
  - [X] githooks/pre-commit（第 45-95 行：逐个 staged 新增文件循环）
- Assertion scope: 一次提交中所有新增 capability 文件逐个校验，任一不合规即失败。

#### Scenario: 不叠加前缀

- Test/check:
  - [ ] 钩子只校验前缀存在，不检查重复前缀
- Assertion scope: 暂无。
- Coverage note: 形如 `backend--backend--task` 会被当前正则放行；规则未实现，属已知缺口。

#### Scenario: 存量 capability 不受约束

- Test/check:
  - [X] githooks/pre-commit（第 45、70-72 行：只取 `--diff-filter=A`，delta 命中 HEAD 已有主规格时跳过）
- Assertion scope: 修改存量规格（M）、改名（R）与既有 capability 的 delta 都不触发拒绝。

#### Scenario: 名称部分仍可自由取

- Test/check:
  - [X] githooks/pre-commit（第 84-92 行：只校验前缀，不限制后缀词汇）
- Assertion scope: 前缀之后的具体名称不被词表白名单限制。

### Requirement: 门类按落点判定

#### Scenario: 页面规格

- Test/check:
  - [ ] 人工判断，无自动化断言
- Assertion scope: 暂无。
- Coverage note: 「页面规格一律进 frontend--」属于命名判断，钩子无法识别内容落点。

#### Scenario: 服务端规则

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。
- Coverage note: 与上条同源。

#### Scenario: 按模块承担完整业务职责

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 跨两端

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 做事的方式

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。
- Coverage note: `procedure--` 的边界靠评审确认，没有可执行判据。

### Requirement: 命名由入库的钩子执行

#### Scenario: 新增的无前缀 capability 被拒

- Test/check:
  - [X] githooks/pre-commit（第 84-92 行：不匹配前缀时 `fail=1`）
- Assertion scope: 新增无前缀的 capability 文件时钩子以非零退出。

#### Scenario: 带前缀的新增放行

- Test/check:
  - [X] githooks/pre-commit（第 84-92 行：匹配前缀时跳过）
- Assertion scope: 合规前缀不阻断提交。

#### Scenario: 存量不触发拒绝

- Test/check:
  - [X] githooks/pre-commit（第 45 行：仅 `--diff-filter=A`）
- Assertion scope: 存量文件的修改与删除不进入校验集合。

#### Scenario: 存档不受校验

- Test/check:
  - [X] githooks/pre-commit（第 52-54 行：`openspec/changes/archive/*` 直接跳过）
- Assertion scope: 归档目录下的新增文件不参与命名校验。

#### Scenario: 拒绝信息自带改法

- Test/check:
  - [X] githooks/pre-commit（第 98-125 行：打印前缀说明与合规范例）
- Assertion scope: 拒绝时输出四个门类的用途、合规范例与规格入口。

#### Scenario: 钩子在仓库内且可执行

- Test/check:
  - [X] githooks/pre-commit（文件入库，第 6-19 行记录 `core.hooksPath` 与执行位要求）
- Assertion scope: 钩子随仓库分发；执行位需 `git update-index --chmod=+x` 保证，钩子注释给出核对方法。

### Requirement: 后端单表与关联表各自成规格

#### Scenario: 实体表与关联表同等对待

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 跨表机制独立

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 强业务关联规则归模块

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

### Requirement: 前端以端和页面确定规格边界

#### Scenario: 两端首页分开

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 公共前端能力独立

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

### Requirement: 划分依据只取已确认内容

#### Scenario: 尚未建业务表

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

#### Scenario: 命名示例不构成表定义

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

### Requirement: 混合规格迁移可逐条追溯

#### Scenario: 一份数据模型拆成多表

- Test/check:
  - [ ] 迁移过程记录在归档变更中，无自动化断言
- Assertion scope: 暂无。
- Coverage note: 追溯依赖归档变更的 proposal/tasks，不是测试。

#### Scenario: 内容不足不代为补齐

- Test/check:
  - [ ] 人工判断
- Assertion scope: 暂无。

### Requirement: 存量迁移作为独立变更归档

#### Scenario: 旧历史保持原样

- Test/check:
  - [X] githooks/pre-commit（第 52-54 行：archive 跳过）
- Assertion scope: 归档目录的历史文件不被校验或改写。

#### Scenario: 迁移完成归档

- Test/check:
  - [ ] 迁移以独立 OpenSpec 变更完成并归档，无自动化断言
- Assertion scope: 暂无。
- Coverage note: 归档动作由 `openspec archive` 执行，过程记录在变更目录。
