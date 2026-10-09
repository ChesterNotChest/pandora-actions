# scope-boundaries Delta

## MODIFIED Requirements

### Requirement: 只做任务的呈现与操作，不含流程执行
系统对任务与日志 SHALL 提供操作与展示，并 SHALL 支持任务创建后的上级审核。系统 SHALL NOT 扩展为通用审批流转或签核平台；审核限于任务的待审核、接受和驳回，不新增多级审批链或其他对象的流程执行。

#### Scenario: 任务上级审核
- **WHEN** 需要上级审核的用户创建任务
- **THEN** 任务进入待审核并允许有资格的上级接受或驳回

#### Scenario: 审核不变成通用工作流
- **WHEN** 检查任务审核能力
- **THEN** 只包含该任务的上级审核，不包含通用流程编排或逐级签核

