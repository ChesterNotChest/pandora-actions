# Spec Delta

## MODIFIED Requirements

### Requirement: 已知日志动作的中文映射

前端 SHALL 为现有服务端已声明动作码补齐中文标签，包括人员复职、客户当前会员关系新增/移除（CUSTOMER_MEMBERSHIP_ADD/REMOVE）、客户、会员和任务交接动作，不新增服务端动作；未知码继续如实显示。不得继续展示已删除的客户会员合同动作标签。

#### Scenario: 现有动作码完整映射
- **WHEN** 服务端返回已声明日志动作
- **THEN** 前端动作列及筛选显示对应中文名称；USER_RESTORE 显示复职人员，CUSTOMER_MEMBERSHIP_ADD 显示新增客户会员，CUSTOMER_MEMBERSHIP_REMOVE 显示移除客户会员
