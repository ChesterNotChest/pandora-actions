# backend--task Specification

## Purpose

任务表的字段、五状态及上级审核合同：创建按创建者当前职位固定判定进入待审核或进行中（部门老总、团队长与员工须审核，无更高职位的管理员与创始人免审），符合统一下级定义的上级审核接受或驳回，创建者仅对进行中任务申请关闭，由符合统一下级定义的上级审核通过后关闭或驳回后恢复进行中，已关闭是生命周期终点且不可再编辑或重新打开；保留起止时间约束，任务查询先过滤后按已确认口径排序，任务优先级概念与字段已废除；进度以状态表达，完成率按当前自然月统计。

## Scope

- 规格类型：单表。
- 对应对象：任务。
- 实现状态：后端已实现迁移脚本、实体与枚举、仓储、服务层、接口与测试；前端任务页面已接入共享接口。任务权限读 `role_permission` 表，操作者身份由共享会话认证经 `CurrentActorPort` 与 `UserFactsPort` 解析，组织事实读取真实用户、团队与用户—部门模块；凭据缺失或失效统一返回 401。集合读取使用从 0 起的共享 `PageResult`（items/page/size/total/last）。`backend--task-user` 已接入创建与详情，关联人与标签变化按任务编辑重新判定审核；已关闭与待关闭任务不允许关联人变更。

## Requirements

### Requirement: 任务以总体为单位持久化
系统 SHALL 持久化任务，一条任务 SHALL 记录其名称、创建者、开始时间、结束时间、**完成时间**、**全天标记**与状态。

#### Scenario: 一条任务的完整记录
- **WHEN** 一项任务被创建
- **THEN** 其名称、创建者、开始时间、结束时间、全天标记与状态均被记录

#### Scenario: 完成时间
- **WHEN** 一项待关闭任务由严格上级审核通过
- **THEN** 其完成时间被记录为该任务从进行中转为「已关闭」的时刻，审核驳回只记录为已驳回，不记录完成时间

### Requirement: 任务名称与详情按 UTF-16 单元限长
任务名称 SHALL 按提交值的 Java `String.length()`（UTF-16 码元）不超过 200；详情 SHALL 同样不超过 20,000。创建、一般编辑与驳回重提 SHALL 使用同一上限；超限 SHALL 返回 `VALIDATION_FAILED` 并定位 `name`/`detail`，SHALL NOT 截断或部分写入。OpenAPI 元数据与前端计数 SHALL 使用同一单位，不按 Unicode 码点或字素另算。

#### Scenario: 名称 200/201 边界
- **WHEN** 创建、编辑或重提任务的名称按 UTF-16 单元为 200，或为 201
- **THEN** 200 接受，201 返回 `VALIDATION_FAILED(name)` 且不写入任务

#### Scenario: 详情 20,000/20,001 边界
- **WHEN** 创建、编辑或重提任务的详情按 UTF-16 单元为 20,000，或为 20,001
- **THEN** 20,000 接受，20,001 返回 `VALIDATION_FAILED(detail)` 且不写入任务

#### Scenario: 按 UTF-16 单元而非码点计数
- **WHEN** 名称包含 100 个代理对字符（共 200 个 UTF-16 单元），或包含 101 个（共 202 个）
- **THEN** 前者按 200 接受，后者按 201 以上拒绝，不把代理对按单个码点少算

#### Scenario: 三个写入入口一致
- **WHEN** 创建、一般编辑与驳回重提分别收到超限名称或详情
- **THEN** 三个入口都按同一 200/20,000 口径拒绝并指明字段，不出现某入口放宽

### Requirement: 进度不由任务承载
任务 SHALL NOT 持久化「进度」字段。

#### Scenario: 任务无进度存储列
- **WHEN** 检查任务的持久化字段
- **THEN** 其中没有进度字段

### Requirement: 任务状态

任务 SHALL 具有状态，取值 SHALL 为「待审核」、「已驳回」、「进行中」、「待验收」或「已完成」。需要审核的创建 SHALL 进入待审核，无需审核的创建 SHALL 进入进行中。是否需要审核 SHALL 固定按创建者当前职位判定：部门老总、团队长与员工 SHALL 需要上级审核；管理员与创始人没有更高职位，SHALL 无需审核。该判定 SHALL NOT 依赖可调整的审核起始层配置或实际账号集合。一般编辑 SHALL NOT 直接指定状态；内容、关联人集合或标签集合实际变化时，SHALL 按本需求重新判定。已驳回与已完成 SHALL 保持不同语义；已完成 SHALL 是任务生命周期的终点，已完成任务 SHALL NOT 被一般编辑、重新提交、审核、终止、关联人或标签变更重新打开，也 SHALL NOT 改写其内容、完成时间、关联关系或标签关系。逻辑删除 SHALL 仍按既有删除合同适用，SHALL NOT 因已完成的终态约束被禁止。职位变化本身 SHALL NOT 自动改写既有状态。任务 SHALL NOT 具有优先级取值 —— 任务优先级概念与字段已废除。

#### Scenario: 状态转换矩阵

- **WHEN** 创建、一般编辑（内容、关联人或标签）、审核、重新提交或终止任务
- **THEN** 系统仅允许下表所列转换

| 当前状态 | 动作 | 操作者约束 | 目标状态 |
|---|---|---|---|
| 创建 | 创建需要审核的任务 | 职位为部门老总、团队长或员工的公司成员 | 待审核 |
| 创建 | 创建无需审核的任务 | 职位为管理员或创始人的公司成员 | 进行中 |
| 待审核 | 接受 | 符合权限规格下级定义的上级 | 进行中 |
| 待审核 | 驳回 | 符合权限规格下级定义的上级 | 已驳回 |
| 待审核 | 实际编辑内容、关联人或标签 | 有写权限的管理员/创始人 | 进行中 |
| 已驳回 | 修改并重新提交 | 任务创建者 | 按提交时创建者当前职位进入待审核或进行中 |
| 进行中 | 实际编辑，操作者与创建者均非最高层 | 有任务增改权限 | 待审核 |
| 进行中 | 实际编辑，操作者或创建者为最高层 | 有任务增改权限 | 进行中 |
| 进行中 | 申请验收（兼容既有 terminate 路径） | 普通任务创建者 | 待验收 |
| 进行中 | 申请验收 | 管理员/创始人本人创建 | 已完成 |
| 待验收 | 接受验收申请 | 符合权限规格下级定义的上级 | 已完成 |
| 待验收 | 驳回验收申请 | 符合权限规格下级定义的上级 | 进行中 |
| 待验收 | 一般编辑、重新提交、终止、关联人或标签变更 | 不适用 | 拒绝并保持待验收 |
| 已完成 | 一般编辑、重新提交、审核、终止、关联人或标签变更 | 不适用 | 拒绝并保持已完成 |

#### Scenario: 状态取值

- **WHEN** 查看任一任务
- **THEN** 其状态属于上述五种，不将待审核伪装为进行中，也不将已驳回伪装为已完成

#### Scenario: 待审核不能直接完成

- **WHEN** 创建者尝试将待审核任务标记完成
- **THEN** 拒绝该状态转换，审核动作仍须由有资格的上级执行

#### Scenario: 驳回后修改并重新提交

- **WHEN** 创建者修改一项已驳回任务并重新提交
- **THEN** 保留同一任务标识、原文及关联，并按提交时创建者的当前职位判定进入待审核或进行中

#### Scenario: 已通过任务编辑后重新判定

- **WHEN** 已通过任务的内容、关联人集合或标签集合发生实际变化
- **THEN** 按编辑操作者与创建者的当前职位重新判定，最高层操作者免审；其余按创建者职位判断，需要审核则进入待审核，否则保持进行中

#### Scenario: 职位变化不追溯既有状态

- **WHEN** 创建者的职位在其任务创建后发生变化
- **THEN** 该任务既有状态保持不变，只有之后的重新提交或实际编辑按变化后的当前职位判定

#### Scenario: 关联人与标签变更同样重新判定

- **WHEN** 有任务增改权限的操作者使进行中任务的关联人集合或标签集合实际变化
- **THEN** 写入成功后最高层操作者免审；其余按创建者当前职位重新判定，需要审核则回到待审核，否则保持进行中

#### Scenario: 原样重放不触发重新判定

- **WHEN** 提交的内容与关联人集合与库内一致，或标签已处于目标状态
- **THEN** 按幂等成功处理，不触发重新提交判定，也不改变任务状态

#### Scenario: 待关闭任务拒绝编辑类动作

- **WHEN** 有权限用户对待验收任务请求内容编辑、重新提交、终止、替换关联人、增删标签或逻辑删除
- **THEN** 返回 `STATE_CONFLICT`，任务内容、关联人、标签、状态与完成时间均不变；关闭审核仍可由严格上级接受或驳回

#### Scenario: 已关闭任务是生命周期终点

- **WHEN** 对已完成任务请求一般编辑、重新提交、审核、终止、替换关联人或变更标签
- **THEN** 拒绝该请求并保持已完成，任务内容、完成时间、关联关系及标签关系均不变

#### Scenario: 已关闭任务仍可逻辑删除

- **WHEN** 有任务写权限的操作者对已完成任务执行既有逻辑删除
- **THEN** 任务被标记为已删除并沿用既有删除合同，该操作不被当作编辑或重新打开

#### Scenario: 并发状态变化按锁内当前状态判定

- **WHEN** 编辑写入与审核、关闭或删除等动作并发，且任务状态或逻辑删除有效性在编辑取得任务锁前已被另一事务改变
- **THEN** 编辑按锁内当前状态判定，不复用锁前快照：目标已被逻辑删除则按既有合同返回 `NOT_FOUND`；目标仍存在但状态已不可编辑则返回 `STATE_CONFLICT`；任务仍为进行中则按创建者当前职位重新判定，符合条件时进入待审核

#### Scenario: 重判条件更新失败整体回滚

- **WHEN** 任务状态在重判读取之后、条件更新之前被另一事务改变（逻辑删除不属于该条件更新冲突）
- **THEN** 整次编辑返回 `STATE_CONFLICT`，内容、关联人、标签及同事务成功审计回滚，不留下半写；失败审计仍按 `backend--admin-audit-log` 的独立事务合同追加；已提交的状态动作不被覆盖

#### Scenario: 最高层有权编辑免审
- **WHEN** 管理员或创始人合法修改进行中任务的内容、关联人或标签
- **THEN** 保持进行中并产生自动通过结果，不因创建者职位较低进入待审核；权限、不可编辑状态、无变化幂等规则不变

#### Scenario: 最高层实际编辑待审核任务
- **WHEN** 管理员或创始人对待审核任务进行有权的实际内容、关联或标签编辑
- **THEN** 转为进行中并发布自动通过结果、失效旧开放请求；普通操作者及无变化保存不因此自动通过

### Requirement: 创建者申请关闭进行中的任务
普通任务创建者 SHALL 能够申请验收进行中的任务，使 IN_PROGRESS 转为 TO_BE_CLOSED（待验收），此时 SHALL NOT 记录完成时间。既有 POST /api/tasks/{taskId}/terminate SHALL 承载申请语义，普通创建者不直接完成。待审核、已驳回、待验收或已完成任务 SHALL NOT 重复申请。

待验收 SHALL 仅由符合权限规格下级定义的上级审核：接受后转为 CLOSED 并记录审核通过时的完成时间；驳回后恢复 IN_PROGRESS，完成时间为空。管理员与创始人本人作为创建者申请验收时 SHALL 直接从 IN_PROGRESS 转为 CLOSED，记录当前完成时间，不产生待处理请求；该豁免 SHALL NOT 授予自审接口权限或非创建者验收权限。审批期间 SHALL 保留任务、内容、关联关系及个人名单，禁止内容编辑、关联人变更、标签变更和逻辑删除。状态写入 SHALL 在任务行锁内重新判定并使用条件更新；重复或过期请求 SHALL 返回 STATE_CONFLICT，不覆盖已生效的审核结果。

#### Scenario: 申请后审核通过
- **WHEN** 普通创建者对进行中任务申请验收，严格上级接受申请
- **THEN** 状态按 IN_PROGRESS → TO_BE_CLOSED → CLOSED 流转，只有通过时记录完成时间，任务与关联仍保留

#### Scenario: 申请后审核驳回
- **WHEN** 严格上级驳回待验收申请
- **THEN** 状态恢复 IN_PROGRESS，完成时间为空，内容与关联不变，可再次申请验收

#### Scenario: 禁止越权或重复申请
- **WHEN** 非创建者申请验收、创建者自审或重复处理已结束申请
- **THEN** 越权返回 FORBIDDEN，状态不适用返回 STATE_CONFLICT，不写入数据

#### Scenario: 最高层创建者免审完成
- **WHEN** 管理员或创始人对本人进行中任务申请验收
- **THEN** 直接 CLOSED、记录完成时间并发送自动完成结果；重复操作返回 STATE_CONFLICT，无权操作仍返回 FORBIDDEN

### Requirement: 完成率分子仅统计已关闭任务
任务完成率 SHALL 按部署配置的业务时区（UTC offset，默认 `+08:00`）自然月统计；未提供 `month` 时 SHALL 使用该业务时区的当前年月，并接受合法的 `YYYY-MM` 历史月份。月份边界 SHALL 先按该时区确定，再换算为 UTC 瞬时查询。统计以结束时间归属月份：分子为截止日在该月且关闭审批通过进入已关闭的任务，分母为该月进行中、待关闭与已关闭任务之和；待审核与已驳回 SHALL 同时排除，分母为零时不显示 0%。公司接口 `GET /api/tasks/completion-rate` SHALL 统计全公司未逻辑删除任务，不按调用者可见范围、创建者或关联人收窄，且仍需认证，认证失败不返回统计结果。个人 AI 页只统计本人有效关联且可查看任务，归属 `frontend--field-ai`；两口径相互独立，不新增个人接口。

#### Scenario: 审核驳回不增加完成任务数
- **WHEN** 上级驳回一项待审核任务
- **THEN** 该任务状态为已驳回，不增加完成率分子

#### Scenario: 完成率排除未进入执行的任务
- **WHEN** 统计对象只有待审核或已驳回任务
- **THEN** 分母为零并显示暂无可统计任务，不将这些任务算作未完成

#### Scenario: 完成率按截止月份归属
- **WHEN** 一项任务的截止日在本月而创建时间在上月
- **THEN** 该任务计入本月分母，并按当前状态决定是否计入分子

#### Scenario: 不传月份取配置业务时区当前年月
- **WHEN** 调用方请求公司完成率但未提供 `month`
- **THEN** 统计月为配置业务时区的当前年月，统计范围仍是全公司

#### Scenario: 公司完成率跨创建者且不按可见范围收窄
- **WHEN** 同一统计月内有多名创建者的任务，且调用者只能看到其中一部分
- **THEN** 公司完成率仍统计全部未逻辑删除任务，不按调用者可见范围、创建者或关联人收窄

#### Scenario: 历史月份仍是公司范围
- **WHEN** 调用方传入合法的 `YYYY-MM` 历史月份
- **THEN** 返回该配置业务时区自然月的全公司聚合，不因月份或调用者改变范围

#### Scenario: 公司聚合与个人 AI 任务统计相互独立
- **WHEN** 同一月份同时查看公司完成率与个人 AI 页任务统计
- **THEN** 公司接口统计全公司，个人 AI 页只统计本人有效关联且可查看任务；两者不互相替代，也不新增个人接口

#### Scenario: 非法月份被拒
- **WHEN** `month` 不是合法的 `YYYY-MM`
- **THEN** 返回 `VALIDATION_FAILED` 并指明 `month`，不返回统计结果

### Requirement: 任务具有 UTC 起止时刻
任务 SHALL 具有开始时间与结束时间（截止时间），二者均为绝对时刻；创建时间与完成时间同为绝对时刻。服务端 SHALL 以 UTC 存储并按 `standard--backend-api-contract` 以显式偏移输入、UTC `Z` 毫秒输出；SHALL NOT 依赖 JVM 或数据库会话默认时区。任务业务日/月判断 SHALL 使用配置业务时区，日期字段不因时区换算改变。

#### Scenario: 起止时刻保持同一瞬时
- **WHEN** 客户端以 `2026-10-01T08:00:00.123+08:00` 提交**非全天**任务的开始时间并读回
- **THEN** 服务端按 UTC `2026-10-01T00:00:00.123Z` 返回，读回值与提交值表示同一瞬时

#### Scenario: 完成时间按 UTC 记录
- **WHEN** 严格上级审核通过一项待关闭任务
- **THEN** 完成时间以 UTC 毫秒时刻记录，不由数据库会话时区改写

#### Scenario: 业务日与时区分离
- **WHEN** 配置业务时区为 `+08:00`，任务时刻跨过 UTC 日界但未跨业务日界
- **THEN** 任务业务日归属按配置时区判定，时刻本身仍按 UTC 返回

### Requirement: 任务查询先过滤后排序

任务列表与关联任务查询 SHALL 先按场景状态及可见范围过滤，再排序、分页和统计总数，不得纳入场景外状态。关键字 SHALL 不区分大小写包含匹配名称或详情；日期 SHALL 按闭区间相交过滤；缺省参数保持原行为。排序 SHALL 依次为进行中先于已关闭、对外截止近者先（全天取结束业务日末尾）、创建时间新者先、任务 id 稳定兜底，不使用优先级；创建时刻沿用 `standard--backend-data-model-common`。普通列表显式 personalOrder=true 时 SHALL 在过滤后分页前先比较本人有效置顶，再按四键排序；目标人员和 associatedOnly 视图保持四键。首页公司十大任务的有效关联、业务时区日边界及截止排序 SHALL 沿用 `backend--task-user`，不改变本条集合口径。

#### Scenario: 过滤后再排序
- **WHEN** 调用方先按场景过滤出进行中与已关闭的任务集合
- **THEN** 先得到该集合再排序，待审核与已驳回任务不因排序需要被纳入该集合

#### Scenario: 日历范围只返回相交任务
- **WHEN** 读取某一闭区间内的日历任务
- **THEN** 返回与该区间有任意时间交集的可见任务，完全落在区间外的任务不进入分页与总数

#### Scenario: 关键字过滤后分页
- **WHEN** 以关键字读取任务列表
- **THEN** 名称或详情包含关键字的可见任务进入结果，分页总数与过滤后的集合一致

#### Scenario: 进行中先于已关闭
- **WHEN** 集合中同时存在进行中任务与已关闭任务
- **THEN** 进行中任务排在已关闭任务之前，不因已关闭任务截止时间更近而反转

#### Scenario: 截止时间与创建时间
- **WHEN** 两项任务同属进行中或同属已关闭
- **THEN** 结束时间较早者在前；结束时间相同时创建时间较新者在前

#### Scenario: 混合全天与普通任务按对外截止排序
- **GIVEN** 同日的一条全天任务（原始 08:00–09:00）与一条普通任务（08:00–10:00），状态相同
- **WHEN** 读取任务列表并按 `limit` 分页
- **THEN** 普通任务在前：全天任务对外截止为当日 `23:59:59.999`，晚于 `10:00`；两页顺序与整表一致

#### Scenario: 同日全天任务的有效截止相同
- **WHEN** 两条全天任务属于同一业务日而原始时分不同
- **THEN** 视为同一有效截止，按创建时间新者先、再按 id 兜底，隐藏的原始时分不参与排序

#### Scenario: 稳定兜底
- **WHEN** 两项任务的结束时间与创建时间都相同
- **THEN** 按任务 id 得到确定顺序，两次查询结果一致；该兜底不产生新的业务优先级

#### Scenario: 排序不使用优先级
- **WHEN** 检查任务查询的比较键
- **THEN** 其中没有优先级，任务也不因任何优先级取值改变次序

### Requirement: 对外截止时刻是写入时物化的排序键
对外截止时刻 SHALL 在写入时按业务时区物化为非空派生列，只用于排序与首页「未过期」过滤，SHALL NOT 作为业务输入或对外字段。

#### Scenario: 派生列按业务时区物化
- **GIVEN** 一条全天任务，原始时刻为业务日内的 08:00–09:00
- **WHEN** 创建或编辑该任务
- **THEN** 派生列写为结束业务日末对应的 UTC 瞬时（默认业务时区 `+08:00` 下为 `15:59:59.999Z`），原始结束时刻仍按提交值保存

#### Scenario: 存量回填与运行时同口径
- **WHEN** 数据库升级为存量任务补齐派生列
- **THEN** 回填值与运行时按业务时区算出的对外截止相同，同一结束时刻的存量任务与新建任务得到同一排序键

#### Scenario: 派生列不进入接口契约
- **WHEN** 检查任务创建、编辑请求与任务详情响应
- **THEN** 其中没有该派生列，调用方不能用它覆盖排序与「未过期」判定

### Requirement: 任务集合读取支持关键词过滤
`GET /api/tasks` SHALL 接受可选 `keyword`，并继续接受重复 `status`、`page`（默认 0）与 `size`（默认 20，1–100）。`keyword` SHALL 先 trim；空串 SHALL 等价于不搜索。非空时 SHALL 作为一个关键词，对任务 name、detail 及有效关联人的 realName、username 做 OR 匹配，并包含「关联人扩展关键词匹配」的拼音、错字及电话结果；字面匹配 SHALL 大小写不敏感、按子串处理，`%` 与 `_` SHALL NOT 作为通配符。关联人匹配 SHALL 仅包含未移除的关联及启用账号，SHALL NOT 导致任务重复或绕过任务可见范围。创建人 SHALL NOT 单独成为搜索字段。

#### Scenario: 关键词跨名称与详情 OR
- **WHEN** 请求 `GET /api/tasks?keyword=alpha`
- **THEN** 名称、详情或有效关联人姓名/账号包含 alpha 的任务进入同一集合，同一任务命中多个字段只计一次

#### Scenario: 空关键词不搜索
- **WHEN** keyword 只有空白
- **THEN** 关键词按未提供处理，其它过滤条件照常生效

#### Scenario: 百分号与下划线按字面量
- **WHEN** keyword 为 `%` 或 `_`
- **THEN** 只匹配搜索字段中真的含有该字符的任务，不作为通配符

#### Scenario: 不搜索创建人姓名
- **WHEN** keyword 命中创建人姓名
- **THEN** 仅当名称、详情或有效关联人姓名/账号包含该文本时命中，不因创建人身份本身命中

#### Scenario: 关联人命中仍须符合权限与状态
- **WHEN** keyword 命中有效关联人姓名或账号
- **THEN** 仅返回当前用户有权查看且符合状态、日期条件的未删除任务，total 和分页来自同一集合，停用账号和已移除关联不参与匹配

### Requirement: 任务集合读取支持时刻交集

`GET /api/tasks` SHALL 接受可选 `rangeStart`、`rangeEnd`（带 offset 的 ISO 8601，毫秒精度）。两者 SHALL 成对提供；只给一端、格式非法或 `rangeStart` 晚于 `rangeEnd` SHALL 返回 `VALIDATION_FAILED`（HTTP 400）。都存在时 SHALL 按闭区间交集过滤：`task.startTime <= rangeEnd` 且 `task.endTime >= rangeStart`，边界相等视为相交。全天任务 SHALL 按业务日判断：原始起止落在 `[rangeStart 所在日 00:00, rangeEnd 次日 00:00)` 内即为相交，数据页与 `total` 用同一谓词。

#### Scenario: 时刻闭区间交集

- **WHEN** 请求 `GET /api/tasks?rangeStart=2026-10-01T00:00:00.000%2B08:00&rangeEnd=2026-10-31T23:59:59.999%2B08:00`
- **THEN** 任务开始时间不晚于 `rangeEnd` 且结束时间不早于 `rangeStart` 的任务进入集合，边界相等也视为相交

#### Scenario: 日期参数成对且顺序合法

- **WHEN** 只提供 `rangeStart`、只提供 `rangeEnd`、时间格式非法、缺失 offset、超过毫秒精度，或 `rangeStart` 晚于 `rangeEnd`
- **THEN** 返回 `VALIDATION_FAILED`（HTTP 400）并定位 `rangeStart`/`rangeEnd`，不返回任务集合

#### Scenario: 全天任务按业务日相交

- **GIVEN** 一条全天任务，原始起止为同日 `18:00–09:00`（业务时区 `+08:00`）
- **WHEN** 请求 `rangeStart=rangeEnd=当天 12:00`
- **THEN** 该任务仍在集合内且 `total` 为 1：归整后覆盖整天，不因原始时分倒挂而漏查

### Requirement: 任务筛选、total 与分页使用同一集合

本要求中的原四键顺序及场景默认针对未启用个人排序的请求；显式 personalOrder=true 的普通任务列表 SHALL 在过滤后、分页前先比较本人有效置顶，再按这四键排序。目标人员与 associatedOnly 视图仍按原四键，不应用个人置顶。
权限、逻辑删除、状态、keyword 与日期交集 SHALL 全部 AND；只有同时满足全部条件的任务进入集合。`count` 与取页 SHALL 使用同一谓词，`total` SHALL 是过滤后集合总数，SHALL NOT 是任一单条件计数。结果 SHALL 沿用本规格既有四键排序并以任务 id 兜底，SHALL NOT 按匹配字段数或相关度重排；分页 SHALL 在该集合上执行，SHALL NOT 对 `name`、`detail` 分别分页后拼凑。

#### Scenario: 状态、关键词与日期同时 AND

- **WHEN** 请求同时给出 `status`、`keyword` 和合法日期区间
- **THEN** 只有同时满足查看范围、状态边界、关键词与日期交集的任务进入集合

#### Scenario: total 与分页同一集合

- **WHEN** 对带关键词或日期条件的请求翻页
- **THEN** 各页来自同一过滤后集合，`total` 是该集合总数，跨页不重不漏

### Requirement: 公司成员均可创建任务
任一公司成员 SHALL 能够创建任务，SHALL NOT 因职位高低而被排除。创建成功 SHALL NOT 等同于审核通过；除管理员与创始人外，部门老总、团队长与员工创建任务 SHALL 进入待审核。审核范围 SHALL 固定按创建者当前职位判定，SHALL NOT 使用可调整的起始层配置，也 SHALL NOT 依赖实际账号集合。审核资格 SHALL 引用 `backend--role-permission`。

#### Scenario: 普通员工创建任务
- **WHEN** 职位为员工的用户创建任务
- **THEN** 系统接受并保存为待审核，关联用户可以按查看权限看到真实状态

#### Scenario: 最高层创建任务
- **WHEN** 职位为管理员或创始人的用户创建任务
- **THEN** 因其没有更高职位，任务进入进行中

### Requirement: 上级可向下级无条件派发任务
用户的上级 SHALL 能够向其下级派发任务，且该派发 SHALL NOT 需要下级确认。任务创建者本人需要上级审核时 SHALL 仍保持待审核，向下级派发 SHALL NOT 自动免除创建者的审核义务。

#### Scenario: 上级派发
- **WHEN** 上级向下级派发任务
- **THEN** 保存下级关联且不需要下级确认，任务是否待审核按创建者当前职位判定

### Requirement: 审核范围按创建者当前职位判定
任务创建审核范围 SHALL 固定按创建者当前职位判定，SHALL NOT 作为部署期配置或运行期开关，SHALL NOT 提供调整审核起始层的配置入口。部门老总、团队长与员工创建任务 SHALL 需要上级审核并进入待审核；管理员与创始人 SHALL 因没有更高职位而无需审核并进入进行中。审核判定 SHALL 只看职位层级，SHALL NOT 查询更高职位是否存在实际账号；实际账号集合 SHALL NOT 改变任务去向。该判定 SHALL NOT 用部门成员关系或前端隐藏按钮替代服务端判定。

#### Scenario: 部门老总与团队长创建任务需要审核
- **WHEN** 职位为部门老总或团队长的用户创建任务
- **THEN** 任务进入待审核，不因职位较高而免审

#### Scenario: 顶级职位创建任务免审
- **WHEN** 职位为管理员或创始人的用户创建任务
- **THEN** 因没有更高职位，任务直接进入进行中

#### Scenario: 无实际上级账号不影响判定
- **WHEN** 系统中不存在职位严格更高的实际账号
- **THEN** 部门老总、团队长与员工创建的任务仍按职位层级进入待审核，管理员与创始人的任务仍进入进行中，不因账号集合改变

#### Scenario: 审核范围不可配置
- **WHEN** 检查任务的部署配置与运行期入口
- **THEN** 不存在审核起始层配置或调整入口，每次提交均按创建者当前职位判定

### Requirement: 上级审核是有状态约束的独立动作
审核 SHALL 只作用于待审核任务，并按 `backend--role-permission` 的下级定义复核当前职位、负责人及有效组织归属，不因职位较高而跨组织放行。接受 SHALL 转为进行中，驳回 SHALL 转为已驳回；驳回 SHALL NOT 填写表示实际完成的完成时间。一般编辑 SHALL NOT 直接改写审核状态或绕过审核。多个审核请求 SHALL 对同一待审核状态执行原子转换，已离开待审核后 SHALL NOT 再被审核改变。

已通过任务在内容、关联人或标签变更后 SHALL 按创建者当前职位重新判定（见「任务状态」的编辑场景）；查看、审核、终止与系统记录完成时间 SHALL NOT 触发重新审核。创建、重新提交或实际编辑是否进入待审核 SHALL 仍只按创建者职位判定，SHALL NOT 因实际审核账号或组织负责人缺失而免审，也不生成缺少审核人的提示；具体操作者执行审核则 SHALL 满足统一下级定义的职位与组织范围。创建者职位变化 SHALL 只影响之后的提交与审核资格，不追溯改写已经通过、驳回或关闭的任务。

#### Scenario: 上级通过
- **WHEN** 有审核资格的上级接受待审核任务
- **THEN** 任务原子转为进行中，已有任务—用户关系保持不变

#### Scenario: 上级驳回
- **WHEN** 有审核资格的上级驳回待审核任务
- **THEN** 任务原子转为已驳回，原文及关联保留，不把驳回记录为完成

#### Scenario: 并发通过与驳回
- **WHEN** 两名上级同时审核同一待审核任务
- **THEN** 仅一个状态转换成功，另一请求得到明确状态冲突，不覆盖已完成的决定

#### Scenario: 一般编辑不能代替审核
- **WHEN** 创建者通过一般编辑请求将待审核任务设为进行中
- **THEN** 拒绝该状态变更，不以创建者编辑权限绕过上级审核

#### Scenario: 没有实际上级账号不改变审核状态
- **WHEN** 创建者按当前职位需要审核但系统中没有职位更高的实际账号
- **THEN** 任务仍按职位层级进入或保持待审核，不自动通过、不降级为无审核流程，也不生成缺少审核人的提示

#### Scenario: 已关闭任务不能被审核
- **WHEN** 有审核资格的上级尝试接受或驳回已关闭任务
- **THEN** 拒绝该状态转换，任务保持已关闭且内容与关联关系不变

### Requirement: 任务业务异常按统一错误族映射

任务模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权任务。驳回后修改并重新提交、实际编辑后重新判定审核的状态转换沿用本规格前述合同。

#### Scenario: 任务失败按操作条件映射

- **WHEN** 任务操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 状态取值越界、必填字段缺失、起止时间非法、初始标签无效或停用 | 指明失败字段，不写入任务，既有记录不变 |
| `NOT_FOUND` | 404 | 按标识读取不存在的任务；创建或关联时引用的用户不存在；标记引用不存在的标签或目标；任务在并发中被逻辑删除后仍按标识写入 | 不返回内部细节；不生成孤立任务或悬空关联 |
| `FORBIDDEN` | 403 | 非创建者终止进行中任务；操作者不符合创建者上级的职位或组织范围而请求审核；一般编辑、关联人替换或标签写入被任务修改权限拦截 | 与不存在相区分；message 统一且不枚举无权任务 |
| `STATE_CONFLICT` | 409 | 审核非待审核且非待关闭任务；终止非进行中任务；一般编辑直接指定状态；对已关闭任务的一般编辑、重新提交、审核、终止、关联人或标签变更；对待关闭任务的一般编辑、重新提交、终止、关联人或标签变更；锁内重判读取后条件更新失败；并发审核同一待审核任务 | 说明冲突，不改写数据；并发时仅一个转换成功；逻辑删除分支按 `NOT_FOUND`，不归入本行 |
| `INTERNAL_ERROR` | 500 | 持久化或事务提交失败 | 不返回堆栈或异常类名；多表写入整体回滚，不产生半写任务 |

#### Scenario: 越界取值被拒

- **WHEN** 写入上述五态之外的状态
- **THEN** 返回 `VALIDATION_FAILED` 并指明字段，任务与关联不被写入

#### Scenario: 无权限与不存在相区分

- **WHEN** 分别请求一项不存在的任务与非创建者终止一项存在的进行中任务
- **THEN** 前者返回 `NOT_FOUND`，后者返回 `FORBIDDEN`，两者 code 不同，且无权限文案不透露任务内容

#### Scenario: 已关闭任务的动作按权限与状态分别失败

- **WHEN** 无权用户、请求不存在任务的调用方，以及有权限用户分别对已关闭任务发起编辑、重提、审核、终止、关联人或标签变更
- **THEN** 分别返回 `FORBIDDEN`、`NOT_FOUND`、`STATE_CONFLICT`，状态冲突时任务、关系与标签保持不变

#### Scenario: 待关闭任务的动作按状态失败

- **WHEN** 有权限用户对待关闭任务发起一般编辑、重提、终止、关联人或标签变更
- **THEN** 返回 `STATE_CONFLICT`，任务内容、关联人、标签与状态保持不变；关闭审核接受/驳回仍可用

#### Scenario: 并发审核只有一个成功

- **WHEN** 两名有资格的上级同时审核同一待审核任务
- **THEN** 一个请求成功转换，另一个返回 `STATE_CONFLICT`，已完成决定不被覆盖

#### Scenario: 持久化失败不留半写

- **WHEN** 创建任务在写入任务或关联时提交失败
- **THEN** 返回 `INTERNAL_ERROR`，整体回滚，不留下无关联的半写任务，也不把失败伪装成成功

### Requirement: 任务进度以状态表达
任务 SHALL 保留进度展示位置，但 SHALL 直接以待审核、已驳回、进行中或已关闭表达进度，不换算为百分比。已关闭 SHALL 表示完成；进行中 SHALL 只表示正在执行，不推算完成程度；待审核与已驳回 SHALL 分别如实显示。任务 SHALL NOT 新增进度存储列，也 SHALL NOT 使用日志数量、时间流逝或手动百分比生成进度。

#### Scenario: 进度按状态呈现
- **WHEN** 任务详情展示进度区域
- **THEN** 展示真实任务状态及其文字含义，不生成进度百分比

### Requirement: 任务集合读取支持仅本人关联的过滤

`GET /api/tasks` SHALL 接受可选 `associatedOnly`（布尔，默认 `false`）。为 `true` 时，集合 SHALL 只包含当前操作者在 `task_user` 中存在有效关联（`disabled = false`）的任务，包括操作者本人创建且关联本人的任务；仅由本人创建但未关联本人的任务不纳入。该条件 SHALL 与权限范围、逻辑删除、`status`、`keyword` 及日期交集全部 AND，`count` 与取页 SHALL 使用同一谓词。

`associatedOnly` SHALL NOT 扩大查看范围：既有的权限范围谓词继续生效，本参数只在其中再收窄。不提供该参数或传 `false` 时，集合 SHALL 保持本规格既有的「创建者 ∪ 有效关联人」行为不变。

#### Scenario: 返回我有效关联的任务，包括本人创建

- **WHEN** 请求 `GET /api/tasks?associatedOnly=true`，操作者既是任务 A 的创建者又被关联到任务 A，且被关联到任务 B
- **THEN** 返回任务 A 和任务 B，不返回操作者仅凭创建者身份可见而未关联本人的任务

#### Scenario: 关联关系失效后不再出现

- **WHEN** 操作者与某任务的有效关联被置为失效，再次请求 `associatedOnly=true`
- **THEN** 该任务不再进入集合，集合总数与分页同步减少

#### Scenario: 与状态过滤同时生效

- **WHEN** 请求同时给出 `associatedOnly=true` 与 `status=IN_PROGRESS&status=CLOSED`
- **THEN** 只有我有效关联（包括本人创建）、且状态为进行中或已关闭的任务进入集合，待审核与已驳回任务即使存在有效关联也不出现

#### Scenario: 不传参数时行为不变

- **WHEN** 请求 `GET /api/tasks` 不提供 `associatedOnly`
- **THEN** 集合仍按既有「创建者 ∪ 有效关联人」与权限范围返回，不因本参数新增收窄

### Requirement: 关联人扩展关键词匹配
任务集合搜索 SHALL 在已有字面匹配上增加有效关联人姓名无声调全拼和首字母子串、姓名及账号最多一个 Unicode 字符插入/删除/替换、电话字面子串。错字匹配 SHALL 仅用于至少两个字符且只含文字数字的关键词；单字与 `%`、`_` 保持字面匹配。不搜索身份证、邮箱、生日、MBTI，创建人仅在同时是有效关联人时参与。扩展结果 SHALL 与授权、状态、日期共同过滤后计数分页，失效关联及停用账号不参与。

#### Scenario: 扩展匹配不改变授权分页
- **WHEN** 拼音、首字母、错字或电话命中有效关联人
- **THEN** 只返回当前用户可查看且符合状态日期的任务，数据和 total 使用相同集合

### Requirement: 全天任务以业务日覆盖

任务 SHALL 以非空布尔列 `all_day` 持久化「全天」标记，默认 `false`；存量任务保持 `false`，不回填。

创建时 `allDay` 缺省 SHALL 按 `false`；编辑时缺省（`null`）SHALL 保持原值，SHALL NOT 视为取消全天。

全天任务 SHALL 照常保存提交的原始起止时刻，写入时 SHALL NOT 归整；读取装配 SHALL 按业务时区换算为覆盖整日（开始日 `00:00:00.000`、结束日 `23:59:59.999`），跨日任务覆盖每一天。非全天任务 SHALL 原样返回。

全天任务 SHALL 按业务日比较起止：结束日早于开始日返回 `VALIDATION_FAILED` 并定位 `endTime`，同日不同时分合法。编辑与重提 SHALL 只替换业务日期、时分沿用库内原值，避免回传的归整边界覆盖原始时刻。

详情与提交响应 SHALL 返回 `allDay`；摘要与列表响应 SHALL NOT 新增该字段。

#### Scenario: 创建全天任务
- **GIVEN** 业务时区为 `+08:00`
- **WHEN** 客户端以 `2026-10-24T14:30:00+08:00`、`2026-10-24T15:30:00+08:00` 与 `allDay=true` 创建任务
- **THEN** 存储保持原始时刻且 `all_day=true`，响应返回 `allDay=true`，开始为 `2026-10-23T16:00:00.000Z`、结束为 `2026-10-24T15:59:59.999Z`（即业务 10-24 全天）

#### Scenario: 跨日全天任务覆盖每一天
- **WHEN** 全天任务的开始日为 `2026-10-24`、结束日为 `2026-10-26`
- **THEN** 读取返回的开始为该业务日 `00:00:00.000`，结束为 `2026-10-26` 业务 `23:59:59.999`，覆盖三天

#### Scenario: 编辑不传 allDay 保持原值
- **GIVEN** 一条 `all_day=true` 的任务
- **WHEN** 编辑请求只改名称、不带 `allDay`
- **THEN** 任务仍为全天任务，读取仍返回覆盖整日的时刻

#### Scenario: 只改文本不覆盖库内原始时分
- **GIVEN** 业务时区 `+08:00`，全天任务库内起止为 `2026-10-24T14:30`–`15:30`
- **WHEN** 客户端读取详情后只改名称，并把详情返回的整日边界原样回传
- **THEN** 库内开始仍为 `2026-10-24T06:30:00Z`、结束仍为 `2026-10-24T07:30:00Z`

#### Scenario: 只改日期时沿用隐藏时分
- **WHEN** 编辑把日期从 10-24 改到 10-26，仍传当天 `00:00` 与 `23:59:59.999`
- **THEN** 库内写为业务 10-26 的 `14:30`–`15:30`，时分不变

#### Scenario: 全天任务编辑保留秒和毫秒
- **GIVEN** 全天任务库内的原始业务时间含 `14:30:25.123`
- **WHEN** 编辑或重提将其业务日期改为另一日
- **THEN** 库内写入新日期与原有 `14:30:25.123`，读取时仍按业务日边界归整

#### Scenario: 全天任务拒绝超过毫秒精度
- **WHEN** 创建、编辑或重提全天任务的起止时刻含非零微秒
- **THEN** 返回定位到对应字段的 `VALIDATION_FAILED`，不写入任务

#### Scenario: 全天任务同日不同时分合法
- **WHEN** 全天任务以开始 `2026-10-24T18:00:00+08:00`、结束 `2026-10-24T09:00:00+08:00` 创建
- **THEN** 创建成功（同一业务日），读取按整日归整

#### Scenario: 结束日早于开始日被拒绝
- **WHEN** 全天任务的开始日为 `2026-10-25`、结束日为 `2026-10-24`
- **THEN** 返回 `VALIDATION_FAILED` 并定位 `endTime`，不写入任务

#### Scenario: 非全天任务原样返回
- **WHEN** 创建非全天任务并以 `09:00–10:00` 读回
- **THEN** 返回时刻与提交瞬时一致，不归整到整日

### Requirement: 任务集合按目标人员有效关联过滤
`GET /api/tasks` SHALL 接受可选正整数 `associatedUserId`。提供时，集合 SHALL 只包含该用户存在有效 `task_user` 关联的任务，并继续与查看者权限范围、逻辑删除、`status`、`keyword` 及日期交集全部 AND；`count` 与取页 SHALL 使用同一谓词，排序仍使用既有四键。该参数 SHALL NOT 与 `associatedOnly=true` 同时使用。不提供参数时既有行为不变。

#### Scenario: 上级查看目标人员的月任务
- **WHEN** 部门老总以 `associatedUserId=员工A` 读取某月进行中与已关闭任务
- **THEN** 只返回员工A有效关联且查看者本来可见的任务，分页与 total 同源，状态、时间与排序口径不变

#### Scenario: 未关联的任务不混入
- **WHEN** 目标人员创建了任务但未把自己列入有效关联人，且另一任务有效关联了目标人员
- **THEN** 只返回后者，不因目标人员是创建人而纳入前者

#### Scenario: 目标人员无任务
- **WHEN** 查看者有权查看目标人员，但目标人员在范围内没有有效关联任务
- **THEN** 返回成功的空分页与 `total=0`，不返回他人任务补齐

#### Scenario: 参数冲突
- **WHEN** 请求同时给出 `associatedUserId` 与 `associatedOnly=true`
- **THEN** 返回 `VALIDATION_FAILED`，不读取任务集合

#### Scenario: 旧调用不变
- **WHEN** 请求不提供 `associatedUserId`
- **THEN** 既有 `associatedOnly`、权限范围、状态、日期、排序和分页行为保持不变

### Requirement: 目标人员任务的人员级授权
服务端 SHALL 同时校验查看者与目标人员：目标必须存在且在职；查看者本人目标 SHALL 允许；除本人外，任务查看准则为 `mng` 时放行；为 `hie` 时仅目标属于 `backend--role-permission` 定义的当前有效下级才放行；同级、更高职位、组织范围外或其他不满足准则者 SHALL 返回 `FORBIDDEN`。该判断 SHALL 基于当前任务查看准则、职位与有效组织事实，SHALL NOT 用只接收 `taskId/creatorId` 的单任务查看方法冒充。人员目录可见或客户端候选限制 SHALL NOT 替代授权。

#### Scenario: 本人目标允许
- **WHEN** 任意已认证用户以 `associatedUserId=自己的 id` 读取任务
- **THEN** 人员级校验放行，仍只返回自己有效关联的任务；不因“本人与本人同级”被误拒

#### Scenario: 管理员读取他人目标
- **WHEN** 管理员以 `associatedUserId=下属 id` 读取任务
- **THEN** 人员级校验按 `mng` 放行，只返回目标有效关联的任务，`count/total` 与 `TaskViewScope` 取页同源

#### Scenario: 除本人外的同级或更高职位人员
- **WHEN** 非管理员以 `associatedUserId` 指定本人之外的同级或更高职位人员
- **THEN** 即使人员目录可见该人员，也返回 `FORBIDDEN`，不返回其任务

#### Scenario: 目标不存在或停用
- **WHEN** `associatedUserId` 指向不存在或非在职用户
- **THEN** 返回 `NOT_FOUND`，不返回任务集合

### Requirement: 目标员工月概览与任务计数
服务端 SHALL 提供 `GET /api/people/{personId}/calendar-overview?month=YYYY-MM`，仅用于目标员工月概览。接口 SHALL 以 `canViewPersonCalendar` 校验查看者与目标人员；目标不存在/停用返回 `NOT_FOUND`，无权返回 `FORBIDDEN`，未认证 401。`month` 必须为合法 `YYYY-MM`，缺省当前业务月。响应 SHALL 只包含 `userId`、姓名、电话、邮箱、`month`、`completed`、`executable`、`applicable`；不得返回身份证号、生日、MBTI、`ratePercent` 或其他资料。计数 SHALL 以截止时间落在该业务月、目标人员有效关联且查看者本来可见的任务为集合：`completed` 为已关闭，`executable` 为进行中+已关闭，待审核/已驳回排除；`applicable=executable>0`。SHALL NOT 使用公司全局 completion-rate，SHALL NOT 在服务端计算/舍入百分比。

#### Scenario: 上级读取目标概览
- **WHEN** 有权查看目标员工的下属读取某月的 calendar-overview
- **THEN** 返回姓名/电话/邮箱、月份和 completed/executable/applicable 计数；计数只来自目标有效关联且查看者可见的任务，不返回 ratePercent

#### Scenario: 目标不存在或停用
- **WHEN** calendar-overview 的 personId 指向不存在或非在职用户
- **THEN** 返回 `NOT_FOUND`，不返回资料或计数

#### Scenario: 无权查看目标
- **WHEN** 查看者不能通过 `canViewPersonCalendar` 授权目标人员
- **THEN** 返回 `FORBIDDEN`，不返回资料或计数；人员目录/资料可见不能替代该授权

#### Scenario: 非法月份
- **WHEN** month 不是合法 `YYYY-MM`
- **THEN** 返回 `VALIDATION_FAILED`，不读取统计

#### Scenario: 计数口径与目标关联
- **WHEN** 目标人员同月存在有效关联的已关闭、进行中、待审核、已驳回任务，以及仅他人关联的任务
- **THEN** completed 只计已关闭；executable 只计进行中+已关闭；待审核、已驳回、未关联目标的任务均不进入计数

#### Scenario: 零分母与最小响应
- **WHEN** 目标人员该月没有进行中或已关闭任务
- **THEN** completed=0、executable=0、applicable=false；响应仍只有允许的姓名/电话/邮箱与计数字段，不返回 0% 或 ratePercent

#### Scenario: 响应字段最小化
- **WHEN** 管理员或授权上级读取概览
- **THEN** 响应不包含身份证号、生日、MBTI、其他人员资料或 ratePercent；只返回姓名/电话/邮箱、月份与 completed/executable/applicable

### Requirement: 删除受任务状态约束

任务的逻辑删除 SHALL 受状态约束：状态为待审核、已驳回或待关闭的任务 SHALL NOT 被删除，请求 SHALL 返回状态冲突错误族，且任务状态、内容、完成时间与关联关系均保持不变。进行中与已关闭的任务 SHALL 仍按既有删除合同删除，删除 SHALL 仍是逻辑删除并同时失效关联，SHALL NOT 被当作编辑、审核或重新打开，SHALL NOT 改写状态与完成时间。删除 SHALL 先按任务增改权限判定，权限不足 SHALL 先返回无权，SHALL NOT 用状态判定替代权限判定。

#### Scenario: 待审核任务不能被删除

- **WHEN** 有任务增改权限的操作者对待审核任务请求逻辑删除
- **THEN** 请求以状态冲突失败，任务仍可读取，状态仍为待审核，内容与关联关系不变

#### Scenario: 已驳回任务不能被删除

- **WHEN** 创建者对自己的已驳回任务请求逻辑删除
- **THEN** 请求以状态冲突失败，任务仍为已驳回，不因删除退化为可重新提交之外的状态

#### Scenario: 进行中任务仍可删除

- **WHEN** 有任务增改权限的操作者对进行中任务请求逻辑删除
- **THEN** 任务被标记为已删除并从集合与详情中消失，状态与完成时间保持原值

#### Scenario: 已关闭任务仍可删除

- **WHEN** 有任务增改权限的操作者对已关闭任务请求逻辑删除
- **THEN** 删除成功，终态与完成时间不被改写，该操作不被当作编辑或重新打开

#### Scenario: 无权者先被权限拒绝

- **WHEN** 对任务没有增改权限的用户对任一状态的任务请求逻辑删除
- **THEN** 返回无权，不因目标状态不同而暴露任务状态或是否存在

### Requirement: 创建任务可原子写入初始标签

创建任务请求 SHALL 接受可选 `initialTagIds`：仅引用当前有效标签，重复标识 SHALL 按首次出现保序去重；缺省或空数组 SHALL 表示不选标签。标签校验、任务写入与有序标记关系 SHALL 在同一事务内完成，任一失败 SHALL 整体回滚，不产生无标签任务或悬空关系，也不要求客户端在创建成功后再调用标记接口。初始标签 SHALL NOT 授予标签定义管理权限，也 SHALL NOT 放宽任务创建权限。

#### Scenario: 选中已有标签随创建保存并保序

- **GIVEN** 用户有任务创建权限，标签 A、B 均为有效标签
- **WHEN** 用户创建任务并提交 `initialTagIds=[B, A]`
- **THEN** 创建响应与随后读取均按 B、A 返回标签，任务首标签颜色由 B 决定，任务与两条标记关系同时存在

#### Scenario: 重复标识去重且保持首次出现顺序

- **GIVEN** 用户提交 `initialTagIds=[B, A, B]`
- **WHEN** 服务端校验并写入初始标签
- **THEN** 只建立 B、A 两条有效关系，顺序为 B、A，不因重复标识报错或重排

#### Scenario: 未选标签不建立关系

- **WHEN** 创建任务省略 `initialTagIds` 或提交空数组
- **THEN** 任务按既有规则创建成功，不建立任何标签关系，也不读取或创建标签定义

#### Scenario: 未知或停用标签整体失败

- **GIVEN** 用户选择的标签不存在、已停用或标识不是正整数
- **WHEN** 用户提交创建任务请求
- **THEN** 返回 `VALIDATION_FAILED` 并定位 `initialTagIds`，任务与标记关系都不写入

#### Scenario: 创建权限不因初始标签放宽

- **GIVEN** 用户没有任务创建权限
- **WHEN** 用户携带有效 `initialTagIds` 请求创建任务
- **THEN** 仍返回 `FORBIDDEN`，不创建任务、不建立标记关系，也不以标签目录可读代替创建授权

#### Scenario: 标签写入失败不留半写任务

- **GIVEN** 任务行已写入，但标记关系持久化失败
- **WHEN** 创建事务提交
- **THEN** 整次创建回滚，任务、关联人与标记关系都不留下，客户端得到真实失败而不是创建成功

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

### Requirement: 任务审核流转原子产生通知事件
任务模块 SHALL 在合法发起/重新发起审核、申请关闭、审核通过或驳回、关闭通过或驳回时调用 `backend--notification` 公共能力，并将通知与业务转换原子持久化。免审创建、进行中任务实际编辑及已驳回任务免审重提 SHALL 产生即时审核通过结果而不产生待处理请求；无变化保存不通知。是否免审仍由既有审核政策决定，不因有无收件人改变状态机、创建资格、审核范围、关联关系或关闭规则。

#### Scenario: 六种业务事件映射
- **WHEN** 任务完成下表的合法业务变化
- **THEN** 生成下表对应事件并按通知规格确定收件人；免审使用审核通过结果，同次初始或新增关联可独立产生关联通知，不另发内容更新

| 成功的业务变化 | 通知类型 |
| --- | --- |
| 创建、重提或实际编辑发起新一轮待审核 | TASK_REVIEW_REQUESTED |
| 进行中任务合法申请关闭，进入待关闭 | TASK_CLOSE_REQUESTED |
| 接受待审核申请，或免审创建、实际编辑及重新提交即时通过 | TASK_REVIEW_APPROVED |
| 驳回待审核申请，进入已驳回 | TASK_REVIEW_REJECTED |
| 接受待关闭申请，进入已关闭并记录完成时间 | TASK_CLOSED |
| 驳回待关闭申请，恢复进行中 | TASK_CLOSE_REJECTED |

#### Scenario: 失败和无变化不产生通知
- **WHEN** 操作因无权、状态冲突、校验失败或事务回滚未发生业务变化，或重复保存未改变内容、关联和标签
- **THEN** 不留下新通知、收件关系或虚假的处理记录；合法新增关联按查看型事件规则单独通知，不能误生成审核请求

### Requirement: 每轮请求独立且全部入口处理统一结案
新发起的审核或关闭请求 SHALL 取得独立轮次，关联当轮请求通知。同一轮仅能处理一次，结案写实际处理人、时间及结果，并原子产生结果通知；从普通任务入口或通知入口处理均遵守该规则。重提和重审不得复活旧通知；被新请求替代的旧开放请求 SHALL 标为已失效并说明原因，不伪装为某人同意或驳回。

#### Scenario: 驳回后重新提交
- **WHEN** 旧请求已驳回，创建者修改后合法重新提交且仍需审核
- **THEN** 新建一轮审核请求并按当前权限投递，旧请求保留原处理人、结果和所有人的独立读态，不重复激活旧收件关系

#### Scenario: 从普通详情处理
- **WHEN** 审核人未经过通知入口而在普通任务详情处理当前请求
- **THEN** 同一轮请求通知也统一显示已处理，实际处理人据实记录，不遗漏结果通知

#### Scenario: 无历史请求记录的存量任务
- **WHEN** 上线前已待审核或待关闭的存量任务后来被合法处理
- **THEN** 按当前相关性发送结果通知，允许没有关联请求通知；不补造历史请求或给新负责人补发旧事件

### Requirement: 通知来源处理必须匹配当前开放轮次
从请求通知发起的任务审核 SHALL 携带该请求的轮次标识；服务端仍先校验当前目标权限，再核验其对应本任务当前开放请求。无权返回权限错误；已处理、已失效或对应其他任务/旧轮次时返回冲突，不处理新请求。普通业务入口继续支持现有处理方式，同样在任务锁内复核当前状态并统一结案通知。

#### Scenario: 两名收件人同时处理
- **WHEN** 两名合法审核人对同一开放轮次分别同意与驳回
- **THEN** 仅一个成功，另一项得到状态冲突；任务、共享通知结案及结果事件只采用成功者的处理结果

#### Scenario: 旧链接不能审核新请求
- **WHEN** 用户从旧请求通知停留的页面提交审核，而目标已被驳回并重新提交为新轮次
- **THEN** 旧轮次操作以状态冲突失败，不因任务再次处于待审核而通过，重取显示旧请求的历史结果

### Requirement: 查看型任务变化不替代审核状态机
任务创建的初始关联、合法新增关联及评论 SHALL 按 backend--notification 的差异和接收规则发布查看型事件；不再将关键内容编辑或修改重提发布为 TASK_CONTENT_UPDATED。查看型通知的 revision 可递增，但 SHALL NOT 改写任务状态、完成时间或活动请求指针。内容、关联和标签实际编辑的重审或即时通过由既有审核政策决定，审核/关闭请求流程独立生成请求令牌。

#### Scenario: 审核期间新增关联或评论
- **WHEN** 待审核任务被合法新增关联或发表评论
- **THEN** 查看型通知不使原审核请求失效，不创建新审核轮次；原令牌仍需通过当前权限与状态校验才能处理

#### Scenario: 沿用 dev 的关联人及标签实际重审
- **WHEN** 进行中任务合法修改关联人或标签并实际触发既有重审转换
- **THEN** 同事务产生新的 TASK_REVIEW_REQUESTED，请求按当前审核/查看权投递；仅关联人或标签变化不产生 TASK_CONTENT_UPDATED，无变化与已待审核时不重复建立请求

### Requirement: 任务集合读取支持我的任务过滤

本要求中的原四键顺序及场景默认针对未启用个人排序的请求；显式 personalOrder=true 的普通任务列表 SHALL 在过滤后、分页前先比较本人有效置顶，再按这四键排序。目标人员与 associatedOnly 视图仍按原四键，不应用个人置顶。
`GET /api/tasks` SHALL 接受可选布尔 `mineOnly`（默认 `false`）。`mineOnly=true` 时集合 SHALL 只含当前操作者创建的任务或当前操作者在 `task_user` 存在有效关联的任务。该条件 SHALL 与权限范围、逻辑删除、`status`、`keyword`、日期交集全部 AND，`count` 与取页 SHALL 使用同一谓词和既有排序。参数 SHALL NOT 扩大查看范围；不提供参数时既有行为不变。

任务总表已清退事件类型分类，公开契约 SHALL NOT 再声明 `eventType`，服务端 SHALL NOT 以该查询参数收窄集合；客户端发送历史参数也不得改变读取结果。

#### Scenario: 我的任务只含我创建或我关联

- **WHEN** 操作者被关联到任务 A、创建了未关联自己的任务 B、并且下级创建了既未关联操作者又不是操作者创建的任务 C，请求 `GET /api/tasks?mineOnly=true`
- **THEN** 集合只返回 A 和 B，C 不出现，`total` 与取页同源

#### Scenario: 组合条件与总数同源

- **WHEN** 请求同时给出 `mineOnly=true`、部分 `status`、`keyword` 与日期交集
- **THEN** 每页与 `count` 使用同一谓词，排序仍为既有四键，分页不因先取回再筛而错位

#### Scenario: 不提供参数时行为不变

- **WHEN** 请求 `GET /api/tasks` 不提供 `mineOnly`
- **THEN** 集合仍按既有权限范围、`associatedOnly`、`associatedUserId`、状态、关键词、日期与排序返回

#### Scenario: 历史事件类型参数不再生效

- **WHEN** 请求携带历史 `eventType=PERSONAL` 或 `COMPANY`
- **THEN** 公开契约不声明该参数，服务端不按事件类型收窄；集合仍按权限范围、`mineOnly`、状态、关键词、日期与排序返回，且结果与该参数不存在时一致

### Requirement: 创建任务请求必须包含关联人

`POST /api/tasks` 的请求体 SHALL 要求 `assigneeUserIds` 非空：缺省、`null` 或空数组 SHALL 返回 400 `VALIDATION_FAILED`，并在 `error.fields.assigneeUserIds` 给出「请至少选择一个关联人」，且不得进入服务层创建逻辑。

导出的 OpenAPI 契约 SHALL 同步表达该约束：`TaskCreateRequest.required` 包含 `assigneeUserIds`，且该属性带 `minItems: 1`；`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与生成客户端 SHALL 保持一致。

关联人存在性校验、初始标签校验与任务创建仍 SHALL 在同一事务内完成；编辑（`PUT /api/tasks/{id}`）、驳回后重提与关联人整组替换接口 SHALL NOT 受此约束影响。

#### Scenario: 缺省关联人

- **GIVEN** 用户具备任务创建权限
- **WHEN** 用户提交不含 `assigneeUserIds` 的创建请求
- **THEN** 返回 400 `VALIDATION_FAILED`，`error.fields.assigneeUserIds` 为「请至少选择一个关联人」，任务不被创建

#### Scenario: 空关联人数组

- **GIVEN** 用户具备任务创建权限
- **WHEN** 用户提交 `assigneeUserIds: []`
- **THEN** 返回同样的 400 校验失败，任务不被创建

#### Scenario: 至少一个关联人

- **GIVEN** 用户提交一个存在的用户标识
- **WHEN** 其余字段校验通过
- **THEN** 任务按既有规则创建并写入该关联关系

#### Scenario: 契约表达必填与数量下限

- **GIVEN** 从当前代码导出的 OpenAPI 文档
- **WHEN** 读取 `components.schemas.TaskCreateRequest`
- **THEN** `required` 包含 `assigneeUserIds`，该属性带 `minItems: 1`，两份快照与生成客户端同形

#### Scenario: 编辑与重提不受影响

- **GIVEN** 已存在任务的编辑请求或驳回重提请求
- **WHEN** 用户提交内容修改
- **THEN** 请求体不含关联人字段也能成功，既有关系保持不变

### Requirement: 当前用户独立任务置顶
受认证用户 SHALL 可通过 PUT /api/tasks/{taskId}/pin 的 pinned 布尔字段保存本人偏好，不接收其他用户标识。置顶及取消 SHALL 复用当前查看权限和未删除校验，重复写幂等，取消为逻辑停用。偏好独立持久化并跨设备读取，SHALL NOT 修改任务、关联、十大任务、通知或其他用户的偏好。

#### Scenario: 隔离与幂等持久化
- **WHEN** 用户A重复置顶再取消置顶同一可见任务，用户B同时读取
- **THEN** A的同一用户任务对仅一行偏好，取消为逻辑停用；新会话可读到A最终状态，B顺序及任务状态、关联、十大任务保持不变

#### Scenario: 授权与非法请求
- **WHEN** 匿名、无查看权限或已删除任务收到置顶请求，或请求缺少pinned、提供null或未知用户字段
- **THEN** 按既有认证、权限、不存在、校验错误合同拒绝，不写偏好或业务数据

### Requirement: 显式个人排序先于分页
GET /api/tasks SHALL 支持 personalOrder（默认false）；普通任务列表显式true时，在既有授权及所有过滤之后、分页之前，先本人有效置顶，再按原四键排序，摘要返回本人pinned状态。非个人请求、目标人员或associatedOnly视图 SHALL 保持原排序且pinned=false。置顶 SHALL NOT 绕过权限、删除、状态、关键词、日期或mineOnly过滤，total口径不变。

#### Scenario: 跨页置顶与过滤
- **WHEN** 本人置顶原在后续页的任务，带personalOrder=true及组合筛选读取第一页
- **THEN** 符合全部筛选的置顶任务出现在未置顶任务之前，组内原四键稳定；不符合筛选或失权/删除的任务不返回，total与分页不重不漏

#### Scenario: 其他视图不变
- **WHEN** 不传personalOrder、另一用户读取，或读取目标人员/associatedOnly视图
- **THEN** 原四键与原授权集合不受A置顶影响，不伪造其他用户置顶状态；个人十大任务的顺序不变

## Related Specifications

- [关联用户](../backend--task-user/spec.md)
- [权限与审核资格](../backend--role-permission/spec.md)
- [员工端 AI 任务统计](../frontend--field-ai/spec.md)（个人任务统计与公司完成率相互独立）
- [全局数据约定](../standard--backend-data-model-common/spec.md)（任务创建时刻按该规格的生命周期元数据约定取得，本规格不新增任务业务列）

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 任务 | Epic | [71163452 任务管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163452) | 任务以总体为单位持久化、进度不由任务承载、任务状态、创建者终止进行中的任务、完成率分子仅统计已关闭任务、任务具有 UTC 起止时刻、任务查询先过滤后排序、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按创建者当前职位判定、上级审核是有状态约束的独立动作、任务进度以状态表达（任务 段） |
| 任务 | Feature | [71163454 任务记录与受限取值](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163454) | 任务以总体为单位持久化、任务具有 UTC 起止时刻 |
| 任务 | Story | [71163456 任务完整记录与起止时间](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163456) | 任务以总体为单位持久化、任务具有 UTC 起止时刻 |
| 任务 | Story | [71163460 限定任务来源与状态取值](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163460) | 任务状态（来源分类已清退） |
| 任务 | Story | [71163464 来源由创建者与当前用户判定](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163464) | 已清退：来源分类不再作为任务合同 |
| 任务 | Feature | [71163468 创建与审核状态机](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163468) | 任务状态、公司成员均可创建任务、上级可向下级无条件派发任务、审核范围按创建者当前职位判定、上级审核是有状态约束的独立动作 |
| 任务 | Story | [71163473 公司成员创建与向下级派发任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163473) | 公司成员均可创建任务、上级可向下级无条件派发任务 |
| 任务 | Story | [71163477 审核起始层集中配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163477) | 已废除：不再提供集中配置；审核范围改由「审核范围按创建者当前职位判定」固定 |
| 任务 | Story | [71163481 任务审核、驳回重提与变更重审](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163481) | 任务状态、上级审核是有状态约束的独立动作 |
| 任务 | Feature | [71163485 任务终止与自然月完成率](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163485) | 创建者终止进行中的任务、完成率分子仅统计已关闭任务 |
| 任务 | Story | [71163489 创建者终止进行中的任务](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163489) | 创建者终止进行中的任务 |
| 任务 | Story | [71163493 按自然月统计任务完成率](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163493) | 完成率分子仅统计已关闭任务 |
| 任务 | Feature | [71163497 任务状态型进度展示](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163497) | 进度不由任务承载、任务进度以状态表达 |
| 任务 | Story | [71163501 以任务状态展示进度](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163501) | 进度不由任务承载、任务进度以状态表达 |
| 任务 | Feature | [71163504 管理端任务管理与公司十大任务配置](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163504) | 任务查询先过滤后排序 |
| 任务 | Story | [71163506 管理端任务完整增删改查](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163506) | 任务查询先过滤后排序 |
| 任务 | Feature | [71163512 个人十大任务列表与任务详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163512) | 任务查询先过滤后排序 |
| 任务 | Story | [71163514 展示个人十大任务列表并打开详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163514) | 任务查询先过滤后排序 |
| 公共能力 | Epic | [71163317 公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 任务业务异常按统一错误族映射（公共能力 段） |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 任务业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 任务业务异常按统一错误族映射 |
