## MODIFIED Requirements

### Requirement: 对接记录单条读取定位

系统 SHALL 提供 `GET /api/customers/{id}/liaisons/{liaisonId}` 单条只读查询，校验与列表同源（客户详情授权加状态可见性），返回与列表一致的完整投影。读取目标 SHALL 与路径客户等值绑定，仅当 `liaison.customer_id == {id}` 时才存在；不匹配一律按不存在处理，不返回该记录任何字段或内容，不泄露记录或客户存在性；查询 MUST NOT 写任何事实。可选查询参数 positionSize 为 1–100 的整数，提供时 SHALL 在单条投影中附加从零开始的 positionPage 和 positionIndex（页内下标），与该用户同一快照的可见分页严格一致。

#### Scenario: 单条定位与状态可见

- **WHEN** 创始人请求任意记录，作者请求本人待审/拒绝记录，或另一关联人员请求他人待审/拒绝记录
- **THEN** 创始人得到任意记录；作者得到本人待审/拒绝记录；另一关联人员按状态可见性拒绝；返回字段与列表元素一致

#### Scenario: 越权或不存在不泄露

- **WHEN** 无关联人员请求记录，或请求不存在的记录
- **THEN** 无关联人员按客户详情语义拒绝，不存在记录得不存在错误，不泄露记录存在性或隐藏内容

#### Scenario: 跨客户记录标识按不存在处理

- **WHEN** 有权读取客户 A 的人员请求 `GET /api/customers/A/liaisons/{客户 B 的记录 id}`
- **THEN** 按不存在处理，不返回该记录任何字段、正文或作者信息；不能因为 A 可见或 B 记录存在而放行，也不泄露 B 记录或客户存在性

#### Scenario: 可见位置与分页一致
- **WHEN** 按 liaisonAt DESC、id DESC 排序后，目标前有 41 条可见记录，另有当前用户不可见的他人待审记录，positionSize=20
- **THEN** 返回 positionPage=2、positionIndex=1，同时间按较大 id 在前；隐藏项不计入，目标不可见或客户不匹配时沿用单条错误且不返回位置

#### Scenario: 定位参数与旧客户端
- **WHEN** 省略 positionSize，或传 1、100、0、101、非整数
- **THEN** 省略时保持原响应且无位置字段，1 和 100 分别按该大小定位，其余返回 VALIDATION_FAILED 指向 positionSize
