# Spec Delta

## MODIFIED Requirements

### Requirement: 显式授权与四项查看范围

customer_user SHALL 保存 id、customer_id、user_id、四项 bool、granted_by、created_at、updated_at、disabled_at 及可空的 revoke_at（收回时间）；四项 bool 非空且默认 false。revoke_at 为 NULL 表示长期有效。创建省略或显式 NULL 默认 NULL；更新省略保持，显式 NULL 清空；清空 MUST NOT 恢复或改写 disabled_at。非空 revoke_at 不得早于 created_at，可早于当前编辑时刻；now >= revoke_at 即时失权。所有读取 SHALL 使用同一有效谓词：disabled_at 为空且（revoke_at 为空或未到 revoke_at）；查询 MUST NOT 写库。每 customer+user 唯一，创建与更新分离，更新 MUST NOT 插入重复行。仅创始人可授权、改 bool、改收回时间或撤销；名单查询 MUST 仅创始人按客户读取，不得新增跨客户或按用户列举入口。响应 SHALL 批量投影 app_user.real_name，包含当前停用用户；引用缺失时 name 为空。

#### Scenario: 默认只见基本信息

- **WHEN** 创始人新增一条未选择可选范围、未到收回时间的授权
- **THEN** 目标用户只能看到客户 id、名称、类型，四项均 false，不能编辑客户；名单返回该关系

#### Scenario: 撤销重授和组织变化

- **WHEN** 人工撤销后发生调动复职，再由创始人明确重授
- **THEN** 调动复职不补建或恢复授权；明确重授使用同一客户用户关系并按本次四项 bool 生效；若收回时间已过且本次未给出未来时间或 NULL，重授拒绝且不产生第二行

#### Scenario: 普通人与管理员不能授权

- **WHEN** 管理员或关联员工修改 bool、收回时间或为别人建立关系
- **THEN** 均按矩阵拒绝，不产生授权、恢复、改期或代授权副作用

#### Scenario: 受控名单姓名与访问边界

- **WHEN** 创始人分页读取某客户授权名单，其中一名用户已停用、另一条引用缺失姓名；再以仅拥有该客户查看权的员工请求同一名单
- **THEN** 创始人得到该客户范围内的真实姓名（停用用户也显示），缺失引用 name 为空而不伪造“员工{id}”；员工请求被拒绝，不存在按用户列举全部授权或跨客户读取的入口

#### Scenario: 收回时间边界与即时失权

- **WHEN** 一条关系 created_at 为 T0，收回时间被编辑为不早于 T0 的过去时刻或未来时刻，并在 T0、revoke_at 前 1 毫秒、revoke_at 当时及之后读取
- **THEN** revoke_at 早于 created_at 返回 `VALIDATION_FAILED(revokeAt)`；编辑为过去时刻立即失权；revoke_at 前 1 毫秒仍有效，revoke_at 当时及之后按无授权处理；读取不修改行

#### Scenario: 收回时间为空长期有效与显式清空

- **WHEN** 创建时省略或显式提交 `revokeAt=NULL`；更新时省略该字段，或对已有非空收回时间显式提交 `NULL`；其中一条此前已人工撤销
- **THEN** 创建省略/显式 NULL 都保存为 NULL 并长期有效；更新省略保持原值；显式 NULL 清空只改 `revoke_at`，未撤销行清空后为长期有效，已人工撤销行清空后仍被撤销（不恢复/不改写 `disabled_at`）；清空不触发物理删除，已到期的非空值仍按原边界即时失权并等待清理

#### Scenario: 人工撤销动作不删除

- **WHEN** 创始人撤销一条当前有效关系
- **THEN** 只写首次 disabled_at，关系行仍存在，动作本身不调用物理删除；重复撤销保持首次时刻和被撤销事实

## ADDED Requirements

### Requirement: 自动到期清理的窄删除

系统 SHALL 以有界批量、逐行锁和条件删除清理 revoke_at 非空且 now >= revoke_at 的 customer_user 行；清理 MUST NOT 因 disabled_at 非空而跳过。有界批次 MUST 推进扫描位置，单行失败 MUST NOT 让同轮后续到期行永久得不到处理。手工撤销动作本身 MUST NOT 物理删除；查询 MUST NOT 触发删除。物理删除仅限 customer_user 的自动到期行，MUST NOT 扩及 customer_task、task_user 或其它实体。

#### Scenario: 到期清理包含已人工撤销行

- **WHEN** 两条关系都已到 revoke_at，其中一条此前已被人工撤销（disabled_at 非空），另一条未撤销
- **THEN** 到期清理在同轮/后续有界批次中删除两条；不因 disabled_at 非空保留已撤销过期行

#### Scenario: 延期与删除并发

- **WHEN** 清理任务与创始人延期更新并发到达同一到期关系
- **THEN** 更新先提交时清理锁后复核看到未来 revoke_at 而跳过；清理先删除时更新锁后行不存在，统一返回 NOT_FOUND（404）且不重建；不得删除刚延期的记录

#### Scenario: 有界批次、游标推进与失败隔离

- **WHEN** 到期行数超过单批上限，最早一批的每行删除事务都失败，或仅某一行失败
- **THEN** 每轮最多处理配置的批数/批量，不一次全表删除；扫描游标在每行后推进，最早批全失败时同轮后续到期行仍被处理；失败行保留到下一轮重试，其它行仍按各自事务完成，不把失败说成删除成功

### Requirement: 创建、更新与重授分离

创建 SHALL 只新建关系；同一 customer+user 已有任意状态行时 SHALL 返回 409 且不插入第二行。更新 SHALL 只编辑已存在关系，缺失返回 404，MUST NOT 清 disabled_at，不得因迟到或过期提交重建。重授 SHALL 使用独立动作作用于现存行并处理 revoke_at；到期清理后重新授权 SHALL 走创建。任一失败 SHALL 整单回滚。

#### Scenario: 创建重复与更新缺失

- **WHEN** 对已有关系再次创建，或对从未创建/已被到期清理的关系执行更新
- **THEN** 创建返回 409 且关系行数不变；更新返回 404 且不插入；生成客户端看到稳定错误码

#### Scenario: 重授时收回时间已过

- **WHEN** 对一条已人工撤销且 revoke_at 已过的现存关系执行显式重授，未同时给出未来 revoke_at 或 NULL
- **THEN** 返回 409，不清除 disabled_at，不产生有效授权；同次给出未来 revoke_at 或 NULL 时才重授成功

#### Scenario: 迟到更新不重建

- **WHEN** 客户端在关系被到期清理删除后提交更新
- **THEN** 返回 404，关系仍不存在；服务端不得静默重新创建或复用旧标识

### Requirement: 授权维护名单区分三态

创始人维护名单 SHALL 默认只返回当前有效关系；`includeInactive=true` 时 SHALL 返回有效、人工撤销、已到期待清理三类，携带 active、disabledAt、revokeAt，按 userId ASC、id ASC 稳定分页。该三态读取 MUST NOT 向普通读取路径或非创始人开放。

#### Scenario: 有效、撤销与到期待清理分页

- **WHEN** 某客户同时存在有效、人工撤销和 revoke_at 已到期的关系，创始人分别读取默认名单和 includeInactive=true
- **THEN** 默认只返回有效行；includeInactive=true 返回三态并各带 active/disabledAt/revokeAt；分页稳定，total 与筛选一致

#### Scenario: 非创始人不能读取三态名单

- **WHEN** 管理员或普通员工请求同一客户的 includeInactive=true 名单
- **THEN** 返回 403，不返回撤销/到期行；不存在按用户列举或跨客户读取入口

### Requirement: 共用有效授权谓词

客户范围、任务客户候选、任务绑定、创建任务客户字段校验和当前会员读取 SHALL 消费 customer_user 的同一有效谓词；MUST NOT 各自只判断 disabled_at。到期或延期以查询/事务的当前 now 为准，读取 MUST NOT 写库。

#### Scenario: 客户目录与详情即时收束

- **WHEN** 一条授权到达 revoke_at，原用户在客户列表、搜索、详情和 total 中读取
- **THEN** 各入口在同一时刻排除该客户，不等待清理任务；旧缓存或迟到响应不恢复授权

#### Scenario: 任务候选、绑定与创建任务

- **WHEN** 用户授权到期后请求任务客户候选、绑定任务客户，或在创建任务时提交该客户
- **THEN** 候选不返回该客户；绑定拒绝；创建任务返回 `VALIDATION_FAILED(customerIds)`，任务、客户关系和审核/通知事实不部分写入

#### Scenario: 会员读取与过期授权

- **WHEN** 仅有会员权益 bool 的用户授权到达 revoke_at 后读取客户会员列表
- **THEN** 读取按无授权拒绝，不返回会员名称、权益或总数；清理任务尚未运行时也相同
