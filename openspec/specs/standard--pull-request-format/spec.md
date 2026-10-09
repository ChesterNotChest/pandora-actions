# standard--pull-request-format Specification

## Purpose

规定团队 PR 如何表达本次新增与修复及验证证据，让模板和自动校验共享清晰边界；栏目不要求凑数，自动检查负责结构，评审继续确认描述是否符合实际变更。

## Requirements

### Requirement: PR 描述本次交付与验证
PR 正文 SHALL 用 NEW | 新增内容和 FIX | 修复漏洞描述本次交付，至少一个栏目 SHALL 有非占位条目。无内容栏目 SHALL 可以省略或写无，不要求 COMING。正文 SHALL 有可读的验证说明，记录执行结果或未执行检查的原因。

#### Scenario: 仅修复变更
- **WHEN** PR 只有修复，列出 FIX 条目及验证结果
- **THEN** 校验通过，不要求补 NEW 或 COMING

#### Scenario: 未执行检查
- **WHEN** PR 有有效条目并说明未执行检查的具体原因
- **THEN** 格式校验通过，评审依据说明决定是否接受该验证范围

### Requirement: 模板内容不能冒充交付说明
PR 模板 SHALL 引导填写有效条目及验证信息。自动校验 SHALL 忽略 HTML 注释和 fenced 示例中的占位说明；空条目、仅省略号或待填写文字 SHALL NOT 视为有效交付内容。

#### Scenario: 原样保留模板
- **WHEN** PR 保留占位条目与待填写的验证说明
- **THEN** 校验失败并指出需要补充的内容

### Requirement: PR 修改触发结构重验
PR 创建、提交更新及正文修改 SHALL 触发格式检查，失败 SHALL 给出可操作的说明。自动校验 SHALL 仅判断结构与非占位内容，SHALL NOT 宣称业务描述已经核实。PR 文本 SHALL 作为数据读取，不作为执行命令。

#### Scenario: 修改正文修复缺项
- **WHEN** 提交者补齐缺失的验证说明
- **THEN** 格式检查重新执行，并可据修正后的正文通过

### Requirement: PR 与 commit 格式分别维护
PR 格式 SHALL 独立于 code-style 的 commit 条目格式，SHALL NOT 用 PR 的 NEW/FIX 栏目替代 commit 的 NEW/AMEND/FIX 约定。

#### Scenario: 修改既有行为的提交
- **WHEN** PR 内含符合 commit 规范的 AMEND 提交
- **THEN** PR 根据本次交付内容撰写，commit 不因 PR 栏目而被改成其他关键字
