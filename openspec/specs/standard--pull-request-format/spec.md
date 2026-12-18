# standard--pull-request-format Specification

## Purpose

规定团队 PR 如何表达本次新增与修复，让模板和自动校验共享清晰边界；栏目不要求凑数，自动检查负责结构，评审继续确认描述是否符合实际变更。

## Requirements

### Requirement: PR 描述本次交付
PR 正文 SHALL 用 NEW | 新增内容和 FIX | 修复漏洞描述本次交付，至少一个栏目 SHALL 有非占位条目。无内容栏目 SHALL 可以省略或写无，不要求 COMING。验证说明和通过率 SHALL 为可选内容，SHALL NOT 要求在正文末尾补充；省略这些内容 SHALL NOT 导致格式校验失败。

#### Scenario: 仅修复变更
- **WHEN** PR 只有修复，列出 FIX 条目而不附验证说明或通过率
- **THEN** 校验通过，不要求补 NEW 或 COMING

#### Scenario: 省略验证说明
- **WHEN** PR 至少一个 NEW/FIX 栏目有有效条目，未写验证说明
- **THEN** 格式校验通过，实际检查结果由 CI 提供

### Requirement: 模板内容不能冒充交付说明
PR 模板 SHALL 引导填写有效交付条目，SHALL NOT 放置必填的验证说明或通过率栏。自动校验 SHALL 忽略 HTML 注释和 fenced 示例中的占位说明；空条目、仅省略号或待填写文字 SHALL NOT 视为有效交付内容。

#### Scenario: 原样保留模板
- **WHEN** PR 仅保留占位交付条目
- **THEN** 校验失败并指出需要补充的内容

### Requirement: PR 修改触发结构重验
PR 创建、提交更新及正文修改 SHALL 触发格式检查，失败 SHALL 给出可操作的说明。自动校验 SHALL 仅判断结构与非占位内容，SHALL NOT 宣称业务描述已经核实。PR 文本 SHALL 作为数据读取，不作为执行命令。

#### Scenario: 修改正文修复缺项
- **WHEN** 提交者将占位交付条目替换成有效 NEW/FIX 条目
- **THEN** 格式检查重新执行，并可据修正后的正文通过

### Requirement: PR 与 commit 格式分别维护
PR 格式 SHALL 独立于 `standard--code-style` 的 commit 条目格式，SHALL NOT 用 PR 的 NEW/FIX 栏目替代 commit 的 NEW/AMEND/FIX 约定。

#### Scenario: 修改既有行为的提交
- **WHEN** PR 内含符合 commit 规范的 AMEND 提交
- **THEN** PR 根据本次交付内容撰写，commit 不因 PR 栏目而被改成其他关键字

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | PR 与 commit 格式分别维护、PR 修改触发结构重验、PR 描述本次交付、模板内容不能冒充交付说明 |
| 公共能力 | Feature | [71163446 提交、规格与仓库规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163446) | PR 与 commit 格式分别维护、PR 修改触发结构重验、PR 描述本次交付、模板内容不能冒充交付说明 |
| 公共能力 | Story | [71163453 PR 交付条目与结构校验](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163453) | PR 与 commit 格式分别维护、PR 修改触发结构重验、PR 描述本次交付、模板内容不能冒充交付说明 |
