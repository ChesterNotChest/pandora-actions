# backend--journal Specification

## Purpose

个人日志按创建人与日期唯一保存原文，服务端以东八区实际保存日期限制修改，任何角色不能修改历史日志；原文先入库，后续真实 AI 分析失败不回滚已保存的内容。

## Scope

- 规格类型：单表（含关联表）。
- 对应对象：个人日志（东八区当天可改、历史只读）。
- 实现状态：已确认的逻辑表；当前 master 的迁移脚本未建业务表，物理表名、字段类型、键和索引尚未由本次迁移确定。

## Requirements

### Requirement: 日志以人加日期为单位持久化
系统 SHALL 持久化个人日志，一条日志 SHALL 记录其原文、日期与创建人。日志 SHALL 以「创建人 + 日期」为唯一维度。

#### Scenario: 同一人同一天唯一
- **WHEN** 同一创建人在同一天已有日志
- **THEN** 不产生第二条

### Requirement: 历史日志任何角色不可修改
服务端 SHALL 在实际保存时以 UTC+08:00 判断当天日期；历史日期的日志 SHALL 禁止任何角色修改或重写，包括管理员。客户端日期或编辑开始时间 SHALL NOT 绕过保存时的判断。该限制 SHALL 与既有权限判定共同生效，不赋予新的角色权限。

#### Scenario: 当天保存
- **WHEN** 有既有修改权限的用户保存当天日志
- **THEN** 按人和日期更新当天同一条日志，保持原唯一维度

#### Scenario: 历史日志拒绝修改
- **WHEN** 员工或管理员尝试修改或重写历史日志
- **THEN** 服务端拒绝修改，原历史内容保持不变

#### Scenario: 跨天编辑
- **WHEN** 编辑在东八区午夜前开始，但保存时已进入下一天
- **THEN** 原编辑日期已成为历史，服务端拒绝保存该修改

### Requirement: 日志先入库且不受分析失败回滚
日志原文 SHALL 先完成保存，再触发保留的画像与建议分析。AI 分析失败 SHALL NOT 回滚已保存日志，SHALL 如实报告分析失败；保存成功与分析失败 SHALL 可区分。系统 SHALL NOT 伪造替代分析结果。

#### Scenario: 模型服务失败
- **WHEN** 日志已保存而外部分析服务不可用
- **THEN** 日志仍在存储中并可阅读，分析失败被如实提示，不产生替代结果

#### Scenario: 分析成功
- **WHEN** 日志保存后分析成功
- **THEN** 已保存日志保持不变，按既有报告规则使用真实分析结果

## Related Specifications

- [全局逻辑删除和多公司预留](../backend--data-model-common/spec.md)
- [跨表权限判定](../backend--access-control/spec.md)
- [日志原文 AI 分析](../backend--ai-analysis/spec.md)
