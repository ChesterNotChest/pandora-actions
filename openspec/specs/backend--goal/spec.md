# backend--goal Specification

## Purpose

定义目标这一张实体表的业务字段及读取、编辑、归档合同。目标状态只有「进行中」与「已归档」两态；管理端编辑的公司十大动向使用本表内容，选取与顺序保存在独立主页配置中，不写回目标记录。目标模块负责存储、权限和配置有效性，员工主页按有效配置读取。

## Requirements

### Requirement: 目标记录原文创建者编辑时间和状态
系统 SHALL 独立持久化目标，每条目标 SHALL 包含目标 id、目标原文、创建者 id、最近编辑时间和目标状态。创建者 SHALL 对应存在的用户；目标状态 SHALL 只取「进行中」与「已归档」两个取值，SHALL NOT 套用任务的待审核、已驳回或已关闭状态，也 SHALL NOT 新增审批态或其它状态。

#### Scenario: 目标内容可识别
- **WHEN** 读取一条目标
- **THEN** 返回其标识、原文、创建者、最近编辑时间和「进行中」或「已归档」状态

#### Scenario: 创建者不存在
- **WHEN** 创建目标所引用的用户不存在
- **THEN** 写入失败，不生成孤立目标

#### Scenario: 状态取值受两态约束
- **WHEN** 写入「进行中」「已归档」以外的目标状态
- **THEN** 拒绝写入，既有记录不变

### Requirement: 目标编辑保留身份并记录时间
新建目标 SHALL 以经认证的操作者作为创建者，最近编辑时间 SHALL 由服务端在成功保存时记录。修改原文或状态（含归档）SHALL 保留目标 id 及创建者，并更新最近编辑时间；写入失败 SHALL NOT 改变既有内容、状态和编辑时间。

#### Scenario: 修改原文
- **WHEN** 有写权限的用户成功修改目标原文
- **THEN** 更新原文和最近编辑时间，目标标识及创建者保持不变

#### Scenario: 归档目标
- **WHEN** 有写权限的用户成功把进行中的目标置为已归档
- **THEN** 状态变为已归档，目标标识、原文及创建者保持不变，最近编辑时间更新

#### Scenario: 修改失败
- **WHEN** 目标写入被拒绝或未能提交
- **THEN** 原有内容、状态、创建者和最近编辑时间保持不变

### Requirement: 已归档目标退出未结束集合并与展示配置同事务生效
未结束的目标集合 SHALL 只包含状态为「进行中」的目标；已归档目标 SHALL NOT 出现在未结束集合中。归档 SHALL 与目标展示配置的相应变更在同一次提交内生效，SHALL NOT 留下「已归档但仍占进行中展示位」或「已移出展示但状态未改」的中间结果。归档 SHALL NOT 自动选取其它目标补位展示槽，补位与否由显式配置决定。已归档目标 SHALL NOT 恢复为进行中；直接提交恢复状态的请求 SHALL 返回 `STATE_CONFLICT`，原状态、内容、编辑时间和展示配置保持不变。

#### Scenario: 直接请求恢复已归档目标
- **WHEN** 有目标写权限的用户直接请求把已归档目标改回进行中
- **THEN** 返回 `STATE_CONFLICT`，目标状态、内容、编辑时间与展示配置均不变

#### Scenario: 归档后不在未结束集合
- **WHEN** 一个进行中目标被归档后查询未结束目标
- **THEN** 该目标不出现

#### Scenario: 归档与展示配置一致
- **WHEN** 归档一个当前在展示配置中的目标
- **THEN** 状态变更与展示配置的变更同时提交，不出现半完成状态，也不自动补入其它目标

### Requirement: 目标读写采用目标资源权限
目标模块 SHALL 引用 `backend--role-permission` 中 `goal` 的查看和增改配置。所有五种职位 SHALL 可查看（含查看已归档目标）；管理员与创始人 SHALL 可新增、修改、归档或逻辑删除；部门老总、团队长和员工 SHALL 被拦截增改，SHALL NOT 因本人为创建者而获额外写权限。查看已归档 SHALL NOT 授予或隐含增改与恢复能力，增改权限 SHALL NOT 成为查看已归档的前提。

#### Scenario: 普通员工读取
- **WHEN** 员工读取已有目标或已归档目标
- **THEN** 按完全放行的查看配置返回内容

#### Scenario: 创始人编辑
- **WHEN** 创始人编辑已有目标或执行归档
- **THEN** 按目标增改的完全放行配置允许保存

#### Scenario: 老总编辑
- **WHEN** 部门老总请求修改或归档目标
- **THEN** 按目标增改的拦截配置拒绝，记录保持不变

#### Scenario: 查看与增改分开判定
- **WHEN** 只有查看放行的操作者读取已归档目标
- **THEN** 可以查看，但不因此获得编辑、归档或恢复能力

### Requirement: 公司十大动向使用目标记录
管理端编辑和公司十大动向的数据 SHALL 使用目标表。目标模块 SHALL 提供目标读取与受权限约束的写入，SHALL NOT 将这些内容保存为任务或另建相同内容的公告实体表。

管理员与创始人 SHALL 能维护一份独立于目标记录的主页配置：从进行中目标中手动选择最多十条互不重复的目标并指定顺序。其他职位 SHALL 只能按既有目标查看权限读取有效配置，不能修改配置。目标被归档、删除或从配置中移除后 SHALL 从主页列表消失，后续条目整体前移并保持相对顺序；系统 SHALL NOT 留下中间空位，也 SHALL NOT 自动选择其他目标补足十条。选择与顺序 SHALL NOT 作为字段写回目标记录。

#### Scenario: 编辑大动向内容
- **WHEN** 管理员成功编辑公司十大动向对应的内容
- **THEN** 变动落在目标记录，任务表和任务—用户关系不被改写

#### Scenario: 设置公司十大目标
- **WHEN** 管理员或创始人选定并排列不超过十条进行中目标
- **THEN** 保存独立的有序配置，目标记录本身不新增首页标记或顺序字段

#### Scenario: 已归档或删除目标不自动补位
- **WHEN** 已配置目标被归档或逻辑删除
- **THEN** 主页列表移除该目标，其后条目整体前移，不留空位且不自动选择其他目标补足十条

### Requirement: 目标集合读取与目标数计数
目标模块 SHALL 为管理端首页「目标数」提供真实计数，并 SHALL 提供分页的目标集合读取，作为该指标的真实来源：计数 SHALL 只计未逻辑删除的目标记录，已归档目标 SHALL 仍计入 —— 「已归档」是状态而不是逻辑删除；SHALL NOT 使用估算、缓存快照，也 SHALL NOT 另建统计表把计数责任移出本表。

集合读取 SHALL 按 `standard--api-read-pattern` 返回识别与选择所需的摘要（目标标识、原文、状态、创建者与最近编辑时间），支持按进行中或已归档过滤，并按稳定键排序；空结果 SHALL 是成功的空集合。查看权限按本规格的目标资源查看配置判定，计数与集合 SHALL NOT 绕过该查看范围。

#### Scenario: 归档仍计入目标数
- **WHEN** 一条目标被从进行中改为已归档
- **THEN** 目标数不减少，因为它仍是一条未被逻辑删除的目标记录

#### Scenario: 逻辑删除与空集合
- **WHEN** 目标被逻辑删除，或公司尚无目标
- **THEN** 计数不含被逻辑删除者；无目标时返回零与成功空集合，不返回占位或虚构数据

#### Scenario: 集合分页稳定
- **WHEN** 连续两次读取同一批目标
- **THEN** 顺序一致，跨页不重不漏，分页结束判据见 `standard--api-read-pattern`

### Requirement: 目标业务异常按统一错误族映射
目标模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权目标。

#### Scenario: 目标失败按操作条件映射
- **WHEN** 目标操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 目标状态取值非「进行中/已归档」、原文缺失、主页配置超过十条或包含重复目标 | 指明失败字段，不写入，既有内容、状态、编辑时间与配置不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的目标；创建者或引用用户不存在 | 写入失败且不生成孤立目标；不暴露内部细节 |
| `FORBIDDEN` | 403 | 部门老总、团队长或员工请求修改、归档或逻辑删除目标 | 与不存在相区分；不因本人为创建者而放行，文案不枚举无权目标 |
| `STATE_CONFLICT` | 409 | 归档与主页配置的并发提交冲突，或请求将已归档目标恢复进行中 | 说明冲突，不改写数据，不出现「已归档仍占位」或「已移出展示但状态未改」 |
| `INTERNAL_ERROR` | 500 | 写入或事务提交失败 | 不返回堆栈或异常类名；内容、状态、创建者与最近编辑时间整体保持原值 |

#### Scenario: 展示配置重复或超量
- **WHEN** 主页配置包含重复目标或超过十条
- **THEN** 返回 `VALIDATION_FAILED`，名单与目标记录均保持不变

#### Scenario: 归档事务失败整体回滚
- **WHEN** 归档与展示配置的同一次提交失败
- **THEN** 返回 `INTERNAL_ERROR`，状态与展示配置都保持原值，不留下半完成状态

#### Scenario: 无权与不存在相区分
- **WHEN** 分别读取一个不存在的目标与请求修改一个存在但无权编辑的目标
- **THEN** 前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且不透露目标原文

## 边界与依赖

创建者身份引用 `backend--user`，读写与归档判定引用 `backend--role-permission` 的 `goal` 列，逻辑删除和多公司预留引用 `standard--backend-data-model-common`。目标集合读取与目标数计数作为管理端首页「目标数」的真实来源，被 `frontend--admin-home` 引用，聚合与分页按 `standard--api-read-pattern` 与 `standard--backend-data-access`；计数只计未逻辑删除记录、已归档仍计的本表口径由本规格负责，首页不得另建统计表。目标状态不定义审批、驳回或恢复动作，不新增期限、紧急度等字段。主页选取与顺序属于独立配置，不扩充目标业务字段；配置只引用有效进行中目标，并在归档或删除时同步移除引用。物理实体和仓储按 `standard--backend-data-access` 的一表一文件约定拆分。管理端页面见 `frontend--admin-goal` 与 `frontend--admin-goal-archive`；员工主页接入见 `frontend--field-home`。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 目标 | Epic | [71163304 目标管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163304) | 公司十大动向使用目标记录、已归档目标退出未结束集合并与展示配置同事务生效、目标业务异常按统一错误族映射、目标编辑保留身份并记录时间、目标记录原文创建者编辑时间和状态、目标读写采用目标资源权限、目标集合读取与目标数计数 |
| 目标 | Feature | [71163305 目标信息与编辑](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163305) | 目标业务异常按统一错误族映射、目标编辑保留身份并记录时间、目标记录原文创建者编辑时间和状态、目标集合读取与目标数计数 |
| 目标 | Story | [71163306 持久化目标标识原文创建者时间与状态](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163306) | 目标记录原文创建者编辑时间和状态 |
| 目标 | Story | [71163307 新建与修改目标保留标识和创建者](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163307) | 目标编辑保留身份并记录时间 |
| 目标 | Feature | [71163308 目标读写权限](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163308) | 目标读写采用目标资源权限 |
| 目标 | Story | [71163309 目标读写按 goal 资源配置判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163309) | 目标读写采用目标资源权限 |
| 目标 | Feature | [71163311 公司目标配置与数据来源](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163311) | 公司十大动向使用目标记录 |
| 目标 | Story | [71163312 独立保存公司目标主页配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163312) | 公司十大动向使用目标记录 |
| 目标 | Feature | [71163946 管理端目标展示配置与归档](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163946) | 已归档目标退出未结束集合并与展示配置同事务生效 |
| 目标 | Story | [71163955 目标配置、编辑与草稿恢复](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163955) | 已归档目标退出未结束集合并与展示配置同事务生效 |
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 目标业务异常按统一错误族映射、目标集合读取与目标数计数 |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 目标业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 目标业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163944 管理端首页跨模块指标](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163944) | 目标集合读取与目标数计数 |
| 公共能力 | Story | [71163947 管理端首页五项指标取自各表真实计数](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163947) | 目标集合读取与目标数计数 |
| 目标 | Story | [71306036 目标集合计数与错误映射](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71306036) | 目标集合读取与目标数计数、目标业务异常按统一错误族映射 |
