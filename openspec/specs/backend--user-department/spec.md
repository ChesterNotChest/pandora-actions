# backend--user-department Specification

## Purpose

已确认的用户与部门多对多归属。原用户规格中的联合验收场景保留，其中团队归属另见用户—团队关联规格。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：用户—部门关联。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 用户与部门归属为多对多
用户与部门的归属 SHALL 为**多对多**。

> 需求材料把「所在部门」写为用户的单值字段。答复明确用户与部门是**多对多**，故不再是单值字段。

> 以下联合验收场景保持原样；其中团队归属由 `backend--user-team` 承载。

#### Scenario: 归属为多对多
- **WHEN** 为一名用户设置部门归属与团队归属
- **THEN** 一名用户可以归属多个部门与多个团队，一个部门或团队也可以包含多名用户

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
