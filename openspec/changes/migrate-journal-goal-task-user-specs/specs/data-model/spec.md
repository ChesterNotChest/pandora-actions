# data-model Delta

## MODIFIED Requirements

### Requirement: 任务以总体为单位持久化
系统 SHALL 持久化任务，一条任务 SHALL 记录其名称、来源、优先级、创建者、开始时间、结束时间、**完成时间**与状态。

#### Scenario: 一条任务的完整记录
- **WHEN** 一项任务被创建
- **THEN** 其名称、来源、优先级、创建者、开始时间、结束时间与状态均被记录

#### Scenario: 完成时间
- **WHEN** 一项任务被标记完成
- **THEN** 其完成时间被记录为该任务从进行中被标记完成并转为「已关闭」的时刻，审核驳回不作为完成

### Requirement: 任务的三组取值集合
任务 SHALL 具有三组受限取值：来源 SHALL 为「公司」或「个人」；优先级 SHALL 为「高」或「低」；状态 SHALL 为「待审核」、「进行中」或「已关闭」。

#### Scenario: 取值不越界
- **WHEN** 写入一项任务的优先级或状态
- **THEN** 取值落在上述集合内，其它取值被拒绝

## REMOVED Requirements

### Requirement: 日志以人加日期为单位持久化
**Reason**: 按表迁移日志合同，统一至日志模块。
**Migration**: 使用 backend--journal 的对应日志合同。

### Requirement: 日志原文保存独立于报告生成
**Reason**: 按表迁移日志合同，统一至日志模块。
**Migration**: 使用 backend--journal 的对应日志合同。

