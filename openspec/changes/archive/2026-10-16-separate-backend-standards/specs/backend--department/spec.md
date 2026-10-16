## MODIFIED Requirements

### Requirement: 部门业务异常按统一错误族映射
部门模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权部门。本表未定义状态机或部门名唯一键，SHALL NOT 把重复部门名机械映射为 `STATE_CONFLICT`。

#### Scenario: 部门失败按操作条件映射
- **WHEN** 部门操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 部门名缺失或非法、负责人标识缺失 | 指明失败字段，不写入，已有部门记录不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的部门；创建或修改时指定的负责人用户不存在 | 拒绝写入且不生成孤立部门；不暴露内部细节 |
| `FORBIDDEN` | 403 | 部门老总请求创建部门；部门老总修改非本人负责的部门；无部门增改权限的请求 | 判据是负责人事实，文案不枚举无权部门（与 `NOT_FOUND` 相区分） |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；已有记录整体保持原值 |

#### Scenario: 创建被拦截与不存在相区分
- **WHEN** 分别读取一个不存在的部门与请求创建一个部门（操作者为部门老总）
- **THEN** 前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露部门负责人信息

#### Scenario: 负责人不存在拒绝写入
- **WHEN** 创建或修改部门时指定的负责人用户不存在
- **THEN** 返回 `NOT_FOUND`，不写入该部门，已有部门记录不被修改

#### Scenario: 持久化失败不改记录
- **WHEN** 部门修改在提交阶段失败
- **THEN** 返回 `INTERNAL_ERROR` 且不含堆栈，名称与负责人保持原值
