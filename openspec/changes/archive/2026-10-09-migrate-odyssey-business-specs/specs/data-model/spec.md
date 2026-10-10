# Spec Delta

## ADDED Requirements

### Requirement: 日志原文保存独立于报告生成
用户提交的日志原文及其编辑 SHALL 在报告模型调用前保存。报告生成或报告写入失败 SHALL NOT 回滚原文保存；保存后的日志 SHALL 保持可查询。自动报告生成 SHALL 引用 `backend--ai-report`。

#### Scenario: 报告失败不丢失输入
- **WHEN** 已保存日志后的报告生成失败
- **THEN** 日志原文和日期归属仍在存储中，报告失败单独如实反馈

## MODIFIED Requirements

### Requirement: 进度不由任务承载
任务 SHALL NOT 持久化「进度」字段。

#### Scenario: 任务无进度存储列
- **WHEN** 检查任务的持久化字段
- **THEN** 其中没有进度字段

## REMOVED Requirements

### Requirement: 任务与用户的关联为多对多

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--task-user；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 用户记录其职位、职称与个人信息

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--user、backend--user-department、backend--user-team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 部门与团队的负责人

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--department、backend--team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 团队与部门之间没有硬关联

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--team；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: AI 分析报告以用户加日期为粒度

**Reason**: 按本次业务表分工迁移要求，移除旧承载位置，业务要求继续有效。

**Migration**: 迁至 backend--ai-report；本变更 design.md 记录条款映射，未决项仍见 QUESTIONS.md。

### Requirement: 日志条是日志的原子构成，且必须关联任务

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。
