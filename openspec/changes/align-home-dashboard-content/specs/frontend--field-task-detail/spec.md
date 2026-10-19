# Spec Delta

## MODIFIED Requirements

### Requirement: 详情如实呈现状态与状态型进度
任务详情 SHALL 如实呈现待审核、已驳回、进行中或已关闭状态；进度区域 SHALL 直接显示真实状态名称，不显示或推算百分比，也不常驻重复解释状态或审核资格。一般编辑 SHALL NOT 绕过审核，审核和终止资格引用 backend--task 与 backend--role-permission。操作区只呈现当前可用动作；没有可用动作时 SHALL NOT 为规则介绍保留说明卡片。缺少审核人等阻止操作的实际问题 SHALL 给出简短可行动提示，删除、终止等后果 SHALL 在确认操作时说明。

#### Scenario: 待审核不冒充进行中
- **WHEN** 打开待审核任务详情
- **THEN** 状态保持待审核，不能用一般编辑直接改成进行中

#### Scenario: 进度不换算百分比
- **WHEN** 查看任一状态的任务详情
- **THEN** 进度区域显示真实状态，不用零值、日志数或时间比例生成百分比
