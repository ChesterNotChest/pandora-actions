## ADDED Requirements

### Requirement: 团队接口面

团队模块 SHALL 以 `/api/teams` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/teams` | 分页读取团队集合，支持按团队名过滤 |
| `GET` | `/api/teams/count` | 读取团队数，供管理端首页指标 |
| `GET` | `/api/teams/{teamId}` | 读取单个团队详情 |
| `POST` | `/api/teams` | 在已存在部门下创建团队并任命负责人 |
| `PUT` | `/api/teams/{teamId}` | 修改本团队名称与负责人 |
| `DELETE` | `/api/teams/{teamId}` | 逻辑删除团队 |

创建请求 SHALL 携带所属部门标识与负责人标识；修改请求 SHALL NOT 携带所属部门标识。请求中 SHALL NOT 存在任何可改变已有团队部门归属的字段取值。

#### Scenario: 集合读取
- **WHEN** 请求 `GET /api/teams`
- **THEN** 返回统一结构，数据字段为分页的团队摘要集合

#### Scenario: 按名称过滤
- **WHEN** 请求 `GET /api/teams?name=<片段>`
- **THEN** 只返回团队名包含该片段的团队；无匹配时返回成功的空集合

#### Scenario: 创建必须给出部门
- **WHEN** 请求 `POST /api/teams` 未携带所属部门标识
- **THEN** 返回 `VALIDATION_FAILED` 并指明缺失字段，不创建团队

#### Scenario: 员工创建被拦截
- **WHEN** 职位为员工的用户请求 `POST /api/teams`
- **THEN** 返回 `FORBIDDEN`，不创建团队

### Requirement: 改属请求在接口层被拒绝

修改团队与创建团队 SHALL 在接口层区分：修改请求中出现的所属部门标识 SHALL 被判定为改属请求，SHALL 返回 `FORBIDDEN`，SHALL NOT 静默忽略该字段后按名称与负责人更新成功。团队所属部门 SHALL 只能由创建时指定，此后不再变化。

#### Scenario: 修改请求携带部门标识
- **WHEN** 任意职位用户请求 `PUT /api/teams/{teamId}` 且请求体携带所属部门标识
- **THEN** 返回 `FORBIDDEN`，团队名称、负责人与所属部门均保持原值

#### Scenario: 修改请求不携带部门标识
- **WHEN** 有资格的操作者请求 `PUT /api/teams/{teamId}` 且请求体不含所属部门标识
- **THEN** 按团队名称与负责人更新，所属部门保持原值

#### Scenario: 管理员也不能改属
- **WHEN** 管理员请求将已有团队改属另一个部门
- **THEN** 返回 `FORBIDDEN`，不因完全放行准则而放行

### Requirement: 团队摘要与详情的字段按场景取用

团队集合读取 SHALL 返回识别与选择所需的摘要字段：团队标识、团队名、团队负责人标识与所属部门标识。单团队读取 SHALL 在摘要之外返回该团队的详细内容：负责人姓名、所属部门名称、启用状态与创建时间。两者 SHALL 使用同一对象标识以便对应，SHALL NOT 以负责人自身的用户—部门关系替代团队所属部门。

#### Scenario: 摘要含显式部门
- **WHEN** 读取团队集合
- **THEN** 每个条目带有团队标识、团队名、负责人标识与所属部门标识

#### Scenario: 详情补充名称与状态
- **WHEN** 按团队标识读取详情
- **THEN** 返回负责人姓名、所属部门名称、启用状态与创建时间，团队标识与集合读取中的一致

#### Scenario: 负责人多部门仍按显式归属
- **WHEN** 团队负责人关联多个部门
- **THEN** 详情中的所属部门仍为团队的显式归属，不随负责人的部门关系变化

### Requirement: 团队集合读取与计数的分页判据

团队集合读取 SHALL 支持分页并按稳定键排序，响应 SHALL 明确给出是否还有下一页。团队数 SHALL 由独立的计数端点提供，其值 SHALL 只计未逻辑删除的团队记录，SHALL NOT 因成员关系重复计数，SHALL NOT 使用估算、缓存快照或另建的统计表。

#### Scenario: 客户端可判断末页
- **WHEN** 请求团队集合的最后一页
- **THEN** 响应明示没有下一页，客户端据此停止翻页

#### Scenario: 成员关联不重复计数
- **WHEN** 同一团队关联多名成员
- **THEN** 团队数只计该团队一次

#### Scenario: 计数与集合总数一致
- **WHEN** 在同一查看范围下分别请求团队数与团队集合的分页总数
- **THEN** 两者相等
