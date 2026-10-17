## ADDED Requirements

### Requirement: 部门接口面

部门模块 SHALL 以 `/api/departments` 为前缀暴露接口，全部接口 SHALL 返回统一结构的响应体，SHALL NOT 直接返回持久化实体。接口集合为：

| 方法 | 路径 | 用途 |
|---|---|---|
| `GET` | `/api/departments` | 分页读取部门集合，支持按部门名过滤 |
| `GET` | `/api/departments/count` | 读取部门数，供管理端首页指标 |
| `GET` | `/api/departments/{deptId}` | 读取单个部门详情 |
| `POST` | `/api/departments` | 创建部门并任命负责人 |
| `PUT` | `/api/departments/{deptId}` | 修改本部门名称与负责人 |
| `DELETE` | `/api/departments/{deptId}` | 逻辑删除部门并一并逻辑删除下属团队 |

无权限与不存在 SHALL 按本规格既有的部门业务异常映射返回，接口前置于该映射之前 SHALL NOT 有额外的放行分支。

#### Scenario: 集合读取
- **WHEN** 请求 `GET /api/departments`
- **THEN** 返回统一结构，数据字段为分页的部门摘要集合

#### Scenario: 按名称过滤
- **WHEN** 请求 `GET /api/departments?name=<片段>`
- **THEN** 只返回部门名包含该片段的部门；无匹配时返回成功的空集合

#### Scenario: 创建与修改的端点分离
- **WHEN** 部门老总分别请求 `POST /api/departments` 与 `PUT /api/departments/{deptId}`
- **THEN** 前者返回 `FORBIDDEN`，后者在其负责该部门时放行，创建与修改的操作边界在接口层保持分离

#### Scenario: 删除端点
- **WHEN** 有权操作者请求 `DELETE /api/departments/{deptId}`
- **THEN** 返回成功，该部门与其下属团队被标记为已停用，其它部门及团队不受影响

### Requirement: 部门摘要与详情的字段按场景取用

部门集合读取 SHALL 返回识别与选择所需的摘要字段：部门标识、部门名与负责人标识。单部门读取 SHALL 在摘要之外返回该部门的详细内容：负责人姓名、启用状态与创建时间。两者 SHALL 使用同一对象标识以便对应，字段 SHALL NOT 以「列表不得含详情」为由被机械删减，也 SHALL NOT 把存储字段无差别塞入任一形状。

#### Scenario: 摘要足以识别
- **WHEN** 读取部门集合
- **THEN** 每个条目的部门标识、部门名与负责人标识齐备，足以在选择器中区分并选中一个部门

#### Scenario: 详情补充姓名与状态
- **WHEN** 按部门标识读取详情
- **THEN** 返回负责人姓名、启用状态与创建时间，且部门标识与集合读取中的一致

#### Scenario: 负责人姓名为空
- **WHEN** 一个部门尚未任命负责人
- **THEN** 详情中的负责人标识与姓名均为空，不返回占位或虚构的负责人

### Requirement: 部门集合读取与计数的分页判据

部门集合读取 SHALL 支持分页并按稳定键排序，响应 SHALL 明确给出是否还有下一页，使客户端无须猜测条数即可停止翻页。部门数 SHALL 由独立的计数端点提供，其值 SHALL 与同一查看范围下集合的分页总数一致，SHALL NOT 使用估算、缓存快照或另建的统计表。

#### Scenario: 客户端可判断末页
- **WHEN** 请求部门集合的最后一页
- **THEN** 响应明示没有下一页，客户端据此停止翻页

#### Scenario: 跨页不重不漏
- **WHEN** 逐页遍历部门集合
- **THEN** 各页并集无重复、无遗漏，重复请求同一页得到相同顺序

#### Scenario: 计数与集合人数一致
- **WHEN** 在同一查看范围下分别请求部门数与部门集合的分页总数
- **THEN** 两者相等
