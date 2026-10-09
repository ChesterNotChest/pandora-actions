# backend--journal Specification

## Purpose

个人日志按创建人与日期记录原文并保证唯一；页面填写与历史查询另见员工端日志页规格。本规格仅承载已确认的职责与约束，不添加字段、类型或新业务要求；具体边界和实现状态见下文。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：个人日志。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 日志以人加日期为单位持久化
系统 SHALL 持久化个人日志，一条日志 SHALL 记录其原文、日期与创建人。日志 SHALL 以「创建人 + 日期」为唯一维度。

#### Scenario: 同一人同一天唯一
- **WHEN** 同一创建人在同一天已有日志
- **THEN** 不产生第二条

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
- [AI 拆解与分析编排](../backend--ai-analysis/spec.md)
