# Spec Delta

## ADDED Requirements

### Requirement: 客户路由保留来源上下文

员工端 SHALL 登记 /customers 与 /customers/:customerId 为根覆盖层，分别由我的或任务详情进入；不新增底部顶层入口。返回 SHALL 恢复来源任务、客户列表查询和滚动位置；无权或不存在客户的深链不能通过来源参数扩大授权。

#### Scenario: 任务来源返回原位
- **WHEN** 在任务详情进入客户并返回，或无来源深链被拒
- **THEN** 正常返回同一任务原位置；无权深链安全收束，不能转成全量客户列表资格
