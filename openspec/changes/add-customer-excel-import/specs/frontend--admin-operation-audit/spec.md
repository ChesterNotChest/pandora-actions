# Spec Delta

## MODIFIED Requirements

### Requirement: 已知日志动作的中文映射

前端 SHALL 为现有服务端已声明动作码补齐中文标签，包括人员复职、客户当前会员关系新增/移除（CUSTOMER_MEMBERSHIP_ADD/REMOVE）、客户、会员、客户批量导入（CUSTOMER_IMPORT）和任务交接动作，不新增未由服务端声明的动作码，只补中文标签；未知码继续如实显示。不得继续展示已删除的客户会员合同动作标签。

#### Scenario: 现有动作码完整映射

- **WHEN** 服务端返回已声明日志动作
- **THEN** 前端动作列及筛选显示对应中文名称；CUSTOMER_IMPORT 显示“客户批量导入”，USER_RESTORE 显示复职人员，CUSTOMER_MEMBERSHIP_ADD/REMOVE 显示新增/移除客户会员；未知码原样显示

#### Scenario: 批量导入动作可筛选

- **WHEN** 管理员在动作筛选选择“客户批量导入”
- **THEN** 列表只按 CUSTOMER_IMPORT 查询；targetId 为空不显示伪造客户或批次链接，仍展示真实计数摘要
