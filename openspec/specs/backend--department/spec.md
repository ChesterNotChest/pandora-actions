# backend--department Specification

## Purpose

部门记录的名称与负责人。组织架构页面与跨表权限规则另见对应前端页面和权限机制规格。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：部门。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 部门记录名称与负责人
系统 SHALL 持久化部门，部门 SHALL 记录其名称与负责人。

#### Scenario: 部门有负责人
- **WHEN** 一个部门被创立
- **THEN** 该部门记录中包含其负责人

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
