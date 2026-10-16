## MODIFIED Requirements

### Requirement: 用户团队关系业务异常按统一错误族映射
本表 SHALL 把可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；成员操作的权限不足 SHALL 被拒绝且不枚举无权团队。同一对「用户 id、团队 id」的重复提交 SHALL 保持本规格的幂等成功语义，SHALL NOT 被改成 `STATE_CONFLICT`；缺少部门归属 SHALL NOT 被映射为任何失败。

#### Scenario: 用户团队关系失败按操作条件映射
- **WHEN** 关系写入出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 缺少用户 id 或团队 id、标识格式非法 | 指明失败字段，不写入关系 |
| `NOT_FOUND` | 404 | 写入时任一端（用户或团队）记录不存在 | 拒绝写入，不新增关系、不改变已有关系，不暴露内部细节 |
| `FORBIDDEN` | 403 | 团队长或员工为其他负责人所负责的团队添加成员，按 `team` 增改的资源本身关联人（负责人）事实或拦截准则被拒 | 判据是负责人事实，不引入部门归属或「本级」范围，文案不枚举无权团队 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；关系集合保持原值 |

#### Scenario: 重复关联保持成功幂等
- **WHEN** 同一对用户 id 与团队 id 被重复提交
- **THEN** 返回成功且存储中仍只有一条关系，不返回 `STATE_CONFLICT`

#### Scenario: 关联端不存在
- **WHEN** 写入关系时用户端或团队端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系，也不改变已有关系

#### Scenario: 负责人事实拦截不引入部门范围
- **WHEN** 团队负责人为其他负责人所负责的团队添加成员
- **THEN** 按资源本身关联人（负责人）事实返回 `FORBIDDEN`，不因双方部门归属相同而放行
