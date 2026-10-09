# backend--journal-piece Specification

## Purpose

日志条归属于日志且必须关联任务；自动产生和调整日志条的过程另见 AI 分析机制规格。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：日志条。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 日志条是日志的原子构成，且必须关联任务
系统 SHALL 将日志条作为日志的原子构成持久化，一条日志条 SHALL 归属于一条日志。

日志条与任务的关联 SHALL **不可为空** —— 不存在不关联任何任务的日志条。

> 需求方给出的理由是：让 AI 分析时不会偏离主线，且日志条的展示高度依赖于「挂在任务下」。

#### Scenario: 日志条归属日志
- **WHEN** 一条日志条被写入
- **THEN** 它归属于某一条日志

#### Scenario: 不存在无任务的日志条
- **WHEN** 检查任一日志条
- **THEN** 它关联着一项任务，不存在关联为空的日志条

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
- [AI 拆解与分析编排](../backend--ai-analysis/spec.md)
