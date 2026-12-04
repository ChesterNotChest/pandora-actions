# Spec Delta

## MODIFIED Requirements

### Requirement: 部门集合读取与部门数计数
部门模块 SHALL 为管理端首页「部门数」提供真实计数，并 SHALL 提供分页的部门集合读取，作为该指标的真实来源：计数 SHALL 只计未逻辑删除的部门记录，SHALL NOT 使用估算、缓存快照，也 SHALL NOT 另建统计表把计数责任移出本表。

集合读取 SHALL 按 `standard--api-read-pattern` 返回识别与选择所需的摘要（部门标识、名称、负责人与必填布尔 `restrictedBusiness`），支持按名称过滤，并按稳定键排序；空结果 SHALL 是成功的空集合。读取权限按本规格引用的部门查看配置判定，计数与集合 SHALL NOT 绕过该查看范围。

#### Scenario: 逻辑删除不计
- **WHEN** 一个部门被逻辑删除
- **THEN** 部门数不含该记录，其成员关系事实不被物理删除

#### Scenario: 空集合返回零
- **WHEN** 公司尚无部门
- **THEN** 部门数返回零并给出成功空集合，不返回占位或虚构数据

#### Scenario: 集合分页稳定
- **WHEN** 连续两次读取同一批部门
- **THEN** 顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`

## ADDED Requirements

### Requirement: 部门业务可见性提示批量计算

`GET /api/departments` 的每条摘要 SHALL 返回当前操作者的 `restrictedBusiness`：该部门存在至少一名在职、目录可见、非管理员/创始人的成员，当前操作者不能同时通过人员级任务与日志业务查看判定时，值为 true；否则为 false；无此类成员时为 false。计算 SHALL 复用现有权限矩阵、有效组织树和单次请求内的有界人员/部门/团队快照，一次批量得出本页所有部门的值；SHALL NOT 按职位或目录可见性由客户端猜测，SHALL NOT 为每个部门或每人发起额外 HTTP/数据库查询。该字段只作目录提示，SHALL NOT 改变部门读取、人员业务、员工视图或日历授权。快照或权限准则读取失败时整次部门读取 SHALL 失败，SHALL NOT 返回 false 伪装为全部可见。

#### Scenario: 部门负责人与普通成员看到不同提示
- **WHEN** 部门负责人读取本部门摘要，普通成员读取同一含其他成员的部门摘要
- **THEN** 前者 `restrictedBusiness=false`，后者为 true；两者都仍可读取该部门，字段不改变部门 CRUD 或人员权限

#### Scenario: 空部门与批量边界
- **WHEN** 部门没有可见普通成员，或一页返回多个部门
- **THEN** 空部门返回 false；本次请求只使用一次有界快照批量计算本页所有部门，不为任何部门或人员逐条查询

#### Scenario: 提示为 true 不扩大业务权限
- **WHEN** 普通成员读取 `restrictedBusiness=true` 的部门并进入该部门人员层
- **THEN** 相关人员的任务、日志、员工视图和日历请求仍按各自权限独立判定并拒绝无权项；该字段不被当作访问凭据

#### Scenario: 快照失败不伪装全可见
- **WHEN** 部门集合读取期间人员/部门/团队快照或权限准则读取失败
- **THEN** 整次部门读取按现有错误返回，不返回 `restrictedBusiness=false` 或省略部门来伪装为全部可见

### Requirement: 部门集合提示字段契约

`GET /api/departments` 的每个集合项 MUST 返回布尔 `restrictedBusiness`，不得为 null 或缺失。缺失、null 或非布尔 SHALL 按现有响应契约错误处理，SHALL NOT 由客户端补成 false。非集合摘要（如用户详情的部门归属）SHALL 使用不含该提示的独立上下文/解析路径，SHALL NOT 读取或要求该字段。该字段不改变集合分页、排序或读取权限。

#### Scenario: 集合响应缺少或类型错误

- **WHEN** 部门集合响应某项缺少 `restrictedBusiness`、为 null 或不是布尔
- **THEN** 客户端按格式错误展示可重试失败，不把该项当作 `false`、不显示正常部门列表或灰度猜测

#### Scenario: 非集合摘要不读取提示

- **WHEN** 用户详情返回部门归属摘要，该摘要不含 `restrictedBusiness`
- **THEN** 用户详情按既有归属摘要正常解析，不要求该字段、不读取它，也不影响部门集合路径
