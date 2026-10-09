# backend--position-permission Specification

## Purpose

已确认的职位名与权限实体名对应关系是权限配置的存储形式；权限解析、层级与矩阵判定另见权限机制规格。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：职位—权限实体关联。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 权限配置以职位与权限实体的对应关系存储

系统 SHALL 以「职位名 — 权限实体名」的对应关系作为权限配置的存储形式，SHALL NOT 把权限规则散落在各资源的代码中。

#### Scenario: 权限来源唯一
- **WHEN** 需要判断某职位对某资源的权限
- **THEN** 该判断来自「职位名 — 权限实体名」的对应关系，而不是代码里的分支

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
