# Spec Delta

## MODIFIED Requirements

### Requirement: 日志的新增与历史查询
日志页面 SHALL 支持新增日志与查询历史日志。原文保存 SHALL 遵循 `data-model` 的日志持久化合同；报告生成失败 SHALL NOT 导致用户原文丢失，页面 SHALL 分别表达原文保存结果与报告生成失败。

#### Scenario: 新增
- **WHEN** 用户提交一条新日志
- **THEN** 该日志被保存，并可在历史中查到

#### Scenario: 报告失败仍可查询原文
- **WHEN** 用户已保存日志，但后续报告生成失败
- **THEN** 页面告知报告失败，保存的原文仍可在历史中查到

#### Scenario: 查询历史
- **WHEN** 用户查看历史日志
- **THEN** 系统呈现按日期排列的历史日志记录

## REMOVED Requirements

### Requirement: 日志页展示拆解出的日志条

**Reason**: 需求方取消该处理或计算依据，清退失效要求。

**Migration**: 无替代实体或处理；仍有效的页面呈现与未决计算口径保留。
