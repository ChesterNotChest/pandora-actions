# Spec Delta

## MODIFIED Requirements

### Requirement: 已知日志动作的中文映射

前端 SHALL 为服务端声明的动作码补齐中文标签，包括新增的 CUSTOMER_IMPORT（客户批量导入）、人员复职、客户、任务交接，以及已退役写入口但历史记录仍需展示的 CUSTOMER_MEMBERSHIP_ADD/REMOVE、MEMBERSHIP_CREATE/UPDATE。前端 MUST NOT 新增未由服务端声明的动作码，只补中文标签；未知码继续如实显示。历史会员标签不得触发旧接口或暗示仍可写。

#### Scenario: 现有动作码完整映射

- **WHEN** 服务端返回已声明日志动作或历史会员动作
- **THEN** 动作列及筛选显示对应中文名称；CUSTOMER_IMPORT 显示“客户批量导入”，历史 CUSTOMER_MEMBERSHIP_ADD/REMOVE 仍可读，未知码原样显示；不出现可执行会员写动作

#### Scenario: 批量导入动作可筛选

- **WHEN** 管理员在动作筛选选择“客户批量导入”
- **THEN** 列表只按 CUSTOMER_IMPORT 查询；targetId 为空不显示伪造客户或批次链接，仍展示真实计数摘要
