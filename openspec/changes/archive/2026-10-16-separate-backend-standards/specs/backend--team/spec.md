## MODIFIED Requirements

### Requirement: 团队业务异常按统一错误族映射
团队模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权团队。本表未定义状态机或团队名唯一键，SHALL NOT 把重复团队名机械映射为 `STATE_CONFLICT`；缺少部门归属 SHALL NOT 被映射为任何失败。

#### Scenario: 团队失败按操作条件映射
- **WHEN** 团队操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 团队名缺失或非法、负责人标识缺失 | 指明失败字段，不写入，已有团队记录不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的团队；创建或修改时指定的负责人用户不存在 | 拒绝写入且不生成孤立团队；不暴露内部细节 |
| `FORBIDDEN` | 403 | 员工请求创建团队或任命负责人；团队长对非本人负责的团队按资源本身关联人准则被拦截 | 判据是负责人事实，不引入部门归属或「本级」范围，文案不枚举无权团队 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 创建拦截只判负责人事实
- **WHEN** 员工请求创建一个团队
- **THEN** 返回 `FORBIDDEN`，判据是 `team` 资源的拦截准则与负责人事实，而不是部门归属范围

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 创建或修改团队时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该团队，已有团队记录不被修改

#### Scenario: 缺部门归属不产生失败
- **WHEN** 一名部门老总创建一个没有部门归属的团队
- **THEN** 创建成功，不返回 `STATE_CONFLICT`、`FORBIDDEN` 或前提不满足
