## ADDED Requirements

### Requirement: 用户—部门关系接口面

用户—部门关系模块 SHALL 以 `/api/user-departments` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/user-departments?userId={userId}` | 按用户端读取其部门归属集合 |
| `GET` | `/api/user-departments?deptId={deptId}` | 按部门端读取其成员归属集合 |
| `POST` | `/api/user-departments` | 新增一条用户—部门归属关系 |
| `DELETE` | `/api/user-departments?userId={userId}&deptId={deptId}` | 移除一条用户—部门归属关系 |

查询 SHALL 按任一端给出该端的完整关系集合，两个方向对同一条关系 SHALL 给出一致结果。

#### Scenario: 按用户端查询
- **WHEN** 请求 `GET /api/user-departments?userId={userId}`
- **THEN** 返回该用户的全部部门归属，条目含用户标识与部门标识

#### Scenario: 按部门端查询
- **WHEN** 请求 `GET /api/user-departments?deptId={deptId}`
- **THEN** 返回该部门的全部成员归属，与按用户端查询同一条关系时结果一致

#### Scenario: 查询端点必须给出恰好一端
- **WHEN** 请求既未给出用户标识也未给出部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不返回全量关系

### Requirement: 关系维护在接口层的幂等语义

新增与移除关系 SHALL 保持本规格既有的幂等成功语义：同一对「用户标识、部门标识」被重复新增 SHALL 返回成功且存储中仍只有一条关系，SHALL NOT 返回 `STATE_CONFLICT`；重复移除同一条关系 SHALL 返回成功且目标关系保持不存在，其它部门归属不受影响。

#### Scenario: 重复新增
- **WHEN** 同一对用户标识与部门标识被连续提交两次新增
- **THEN** 两次都返回成功，存储中仍只有一条关系

#### Scenario: 重复移除
- **WHEN** 同一对用户标识与部门标识被连续提交两次移除
- **THEN** 两次都返回成功，目标关系保持不存在，其它关系不受影响

#### Scenario: 移除不存在的关系
- **WHEN** 请求移除一对本就不存在的关系
- **THEN** 返回成功，不新增也不改变任何关系

### Requirement: 关系写入失败与一致性冲突在接口层的表达

关系写入 SHALL 按本规格既有的业务异常映射返回：缺少任一端标识或标识格式非法 SHALL 返回 `VALIDATION_FAILED`；写入时任一端记录不存在 SHALL 返回 `NOT_FOUND`；不满足目标部门的增改准则或直接管理对象边界 SHALL 返回 `FORBIDDEN`。移除关系将破坏团队负责人或成员的部门一致性时 SHALL 返回 `VALIDATION_FAILED`，并在字段级说明中指向被破坏的归属，SHALL NOT 以先移除再报错的方式留下已改变的关系。

#### Scenario: 关联端不存在
- **WHEN** 新增关系时用户端或部门端任一记录不存在
- **THEN** 返回 `NOT_FOUND`，不新增关系也不改变已有关系

#### Scenario: 缺少标识
- **WHEN** 新增关系未给出用户标识或部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不写入关系

#### Scenario: 移除破坏团队一致性
- **WHEN** 用户仍负责或加入该部门下属团队，操作者请求移除其对应部门关系
- **THEN** 返回 `VALIDATION_FAILED`，已有部门关系与团队关系均保持不变

#### Scenario: 越权维护被拒绝
- **WHEN** 团队长或员工请求新增或移除用户—部门关系
- **THEN** 返回 `FORBIDDEN`，关系不变，不因与目标用户的关系而放行
