## ADDED Requirements

### Requirement: 任务详情提供审核资格投影
任务详情响应 SHALL 包含布尔字段 `reviewEligible`，由服务端按当前查看者、创建者、任务状态以及当前有效职位和组织关系实时计算。仅当任务为待审核或待关闭、查看者不是创建者且通过统一下级审核资格判定时 SHALL 为 true；本人、已关闭、进行中、已驳回、创建者与查看者同级或高于查看者、组织范围外 SHALL 为 false。该字段 SHALL NOT 作为审核授权，审核写入仍须重新校验；每次详情读取 SHALL 重新计算，不复用旧响应或组织缓存。

#### Scenario: 待审核任务对合格上级可审核
- **GIVEN** 员工创建了一项待审核任务，团队长是其在当前有效组织内的严格上级
- **WHEN** 团队长读取该任务详情
- **THEN** `reviewEligible` 为 true，且不需要客户端扫描部门、团队或成员目录

#### Scenario: 本人不能审核自己的任务
- **WHEN** 创建者读取自己创建的待审核任务详情
- **THEN** `reviewEligible` 为 false，不显示或授予自审资格

#### Scenario: 不可审核状态一律为 false
- **WHEN** 合格上级读取进行中、已驳回或已关闭任务详情
- **THEN** `reviewEligible` 为 false，不因职位或历史审核关系放行

#### Scenario: 待关闭任务对合格上级可审核
- **GIVEN** 员工已申请关闭进行中任务，团队长是其在当前有效组织内的严格上级
- **WHEN** 团队长读取待关闭任务详情
- **THEN** `reviewEligible` 为 true

#### Scenario: 组织范围外或创建者同级更高不授予审核
- **WHEN** 查看者职位更高但不在创建者当前有效组织范围，或创建者与查看者同级/更高
- **THEN** `reviewEligible` 为 false，投影不扩大审核范围

#### Scenario: 权限变化后实时重算
- **WHEN** 负责人、成员关系、职位或账号状态发生变化后再次读取同一任务
- **THEN** `reviewEligible` 反映新的当前权限，不复用上次响应或组织缓存

#### Scenario: 投影不是审核授权
- **WHEN** 客户端在 `reviewEligible` 为 false 时直接调用审核接口
- **THEN** 服务端仍按既有审核合同拒绝，投影不改变实际授权
