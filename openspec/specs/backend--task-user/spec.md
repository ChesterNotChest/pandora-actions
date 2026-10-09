# backend--task-user Specification

## Purpose

已确认的任务与用户多对多关系，每条关联独立记录且不重复。不补充物理字段或类型。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：任务—用户关联。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 任务与用户的关联为多对多
任务与用户之间的关联 SHALL 独立持久化，以支持一项任务对应多名用户、一名用户对应多项任务。

#### Scenario: 关联独立存储
- **WHEN** 为一项任务指定多名关联人
- **THEN** 每条「任务—用户」关联被记录，且不重复

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
