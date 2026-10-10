# frontend--field-task-detail Specification

## Purpose

独立任务详情页面呈现名称、详情、关联人、截止时间及真实四状态，进度保留位置但计算口径未确定时展示待定说明（口径见 `QUESTIONS.md` Q-61）；任务审核与终止遵循后端合同，不恢复日志条、职称或已废除的任务优先级与紧急程度字段。

## ADDED Requirements

### Requirement: 任务的可见属性
任务详情页 SHALL 呈现名称、进度、详情、关联人、截止时间。关联人的记录与多对多约束 SHALL 引用 `backend--task-user`。

任务优先级与紧急程度的概念及字段已废除（见 `backend--task`），详情页 SHALL NOT 呈现这两项，也 SHALL NOT 由其它数据推导出替代取值。

#### Scenario: 查看一个任务
- **WHEN** 用户查看任一任务
- **THEN** 可见其名称、进度、详情、关联人、截止时间，不出现优先级或紧急程度

### Requirement: 详情如实呈现状态与待定进度
任务详情 SHALL 如实呈现待审核、已驳回、进行中或已关闭状态；进度保留展示位置，口径未确认时标明待定，不显示虚构进度。进度计算口径见 `QUESTIONS.md` Q-61，未决前 SHALL NOT 自行选择公式。一般编辑 SHALL NOT 绕过审核，审核和终止资格引用 backend--task 与 backend--role-permission。

#### Scenario: 待审核不冒充进行中
- **WHEN** 打开待审核任务详情
- **THEN** 状态保持待审核，不能用一般编辑直接改成进行中

#### Scenario: 进度待定
- **WHEN** 没有确认进度计算口径
- **THEN** 呈现待定说明，不用零值或新算法替代
