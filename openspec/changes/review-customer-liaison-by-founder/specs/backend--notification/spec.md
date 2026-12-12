# Spec Delta

## MODIFIED Requirements

### Requirement: 任务审核与查看型事件具有明确分类

事件类型 SHALL 保留原有六类任务审核事件，以及专用交接请求 `TASK_HANDOVER_REQUESTED`、`TASK_COMMENT_CREATED`、`JOURNAL_COMMENT_CREATED`、`TASK_ASSIGNED`，并新增客户对接审核事件 `CUSTOMER_LIAISON_REQUESTED`、`CUSTOMER_LIAISON_APPROVED`、`CUSTOMER_LIAISON_REJECTED`。历史 `TASK_CONTENT_UPDATED` 可继续读取但 SHALL NOT 新发。目标类型为 TASK、JOURNAL、CUSTOMER_LIAISON；JOURNAL 仅用于日志评论通知，CUSTOMER_LIAISON 仅用于客户对接审核通知。

#### Scenario: 请求与结果配对

- **WHEN** 某轮任务内容审核或关闭申请被接受或驳回，或一条员工新增的客户对接记录由创始人接受或驳回
- **THEN** 产生对应的一条结果事件，引用该轮请求或该对接记录；审核通过不当作成功关闭，关闭驳回不当作审核驳回，对接通过/驳回只结案对接请求、不套用任务审核/验收/交接轮次；创始人免审查通过不产生请求或结果事件

#### Scenario: 结果无需再次处理

- **WHEN** 收件人打开审核通过、关闭成功或客户对接通过/驳回等结果通知
- **THEN** 可阅读结果和访问当前仍可见的目标，没有该结果通知的同意或驳回动作

#### Scenario: 通知 CHECK 容纳 CUSTOMER_LIAISON 目标与事件

- **WHEN** V67.1（`V67_1__customer_liaison_review.sql`）迁移执行后，向 `notification` 表插入 CUSTOMER_LIAISON 目标及 `CUSTOMER_LIAISON_REQUESTED/APPROVED/REJECTED` 事件，或插入非法目标/事件组合（含 `TASK` 目标配 `CUSTOMER_LIAISON_REQUESTED/APPROVED`）
- **THEN** `ck_notification_type`/`ck_notification_event`/`ck_notification_target_event` 放行 CUSTOMER_LIAISON 与三事件组合，历史 TASK/JOURNAL 组合仍被约束；`ck_notification_target_event` 的 TASK 分支使用任务事件显式全集而非 `event_type <> JOURNAL_COMMENT_CREATED`，上述跨目标组合仍被 CHECK 拒绝

#### Scenario: 补充约束原条款

- **WHEN** 审查该能力的实现与运行结果
- **THEN** 原两类审核申请、新增交接申请及员工客户对接审核请求为待处理请求，原四类审核结果与客户对接通过/驳回为结果告知，交接结论只按交接专用合同记录审计而不套用这四类结果，评论和新增关联为查看型告知。结果及查看型 SHALL 使用 NOT_REQUIRED、canProcess=false，不将阅读当作处理；创始人免审查通过不得伪造待处理请求或其他审核人，也不产生客户对接请求/结果通知。评论通知 SHALL 关联 commentId，跳转目标为该评论所属任务或日志。

### Requirement: 接收规则复用权威权限与关系事实

通知收件关系建立/刷新 SHALL 固定分两步：第一步，按 `targetType + targetId` 调用资源共用查看权限，做纯粹的权限判断；第二步，仅在资源查看通过的人员中按 `eventType` 做纯粹的事件相关性细筛。在职、去重、既有评论作者排除与个人删除规则在对应事件内执行。通知模块 MUST NOT 另行维护审核角色白名单、职位层级、组织上下级或任务/日志/客户查看矩阵。

#### Scenario: 权限规则变化与候选完整性

- **WHEN** 当前角色的审核、负责人、查看资格或客户编辑资格由权威权限模块改变
- **THEN** 新事件与刷新按当前判断投递，不被通知层复制的角色名单覆盖；历史事件保留读态，归档不补投

#### Scenario: 四类事件分别细筛且不扩大查看权

- **WHEN** 同一资源存在当前审核人、任务负责人、有效关联人、历史评论者、历史创建人、客户对接创始人、对接作者和仅有查看权的人，另有候选人已失权或离职
- **THEN** 先逐人执行对应资源的纯查看权限判断；通过者再按表中规则建立请求、结果、任务评论、日志评论或客户对接请求/结果收件集合，评论去重并排除本次作者，结果保留自审负责人本人，对接结果仅作者且作者仍看权；仅有查看权者不因可见收到全部事件，失权/离职候选不进入集合，历史创建人不凭历史身份成为任务结果候选，日志评论不套用任务负责人候选，对接请求不广播给全部有查看权者

| 通知事件 | 第二步的收件候选范围，仍须满足第一步的当前资源查看权 |
| --- | --- |
| 审核、验收请求 | 当前符合对应审核规则的人，即当前唯一审核人 |
| 审核、验收结果 | 任务负责人、有效关联人 |
| 任务评论 | 任务负责人、有效关联人、该任务历史评论者 |
| 日志评论 | 日志创建人、该日志历史评论者 |
| 客户对接审核请求 | 当前在职且满足客户 `cust edit=mng` 的创始人 |
| 客户对接审核结果 | 该对接记录作者，且作者仍对客户有查看权 |

#### Scenario: 补充约束原条款

- **WHEN** 审查该能力的实现与运行结果
- **THEN** 任务审核资格 SHALL 只读调用 `backend--role-permission`/`backend--task` 的当前唯一审核人解析；客户对接审核请求候选 SHALL 只读调用客户 `cust edit=mng` 的当前在职创始人，且请求只由员工新增 `PENDING` 发布；结果候选为该记录作者。在职、当前任务负责人、有效任务关联与历史评论者 SHALL 来自既有事实。细筛不能授予资源权限；后续权限规则调整 MUST NOT 需要同步修改通知内的第二套规则。

既有新增关联事件 `TASK_ASSIGNED` SHALL 同样先判断任务查看权，再仅以本次合法新增的关联人为候选，沿用其差异与作者排除合同；不广播给所有可查看任务的人。

### Requirement: 通知组合筛选在分页前执行

本人通知列表 SHALL 支持 filter=ALL/UNREAD/PENDING 与 category=ALL/REVIEW/COMMENT/UPDATE 的交集，缺省 ALL；REVIEW 为原六类审核关闭事件及客户对接审核请求/通过/驳回，COMMENT 为两种评论，UPDATE 为新增关联和内容变更。筛选只作用于**通过资源权限、事件细筛及本人有效收件关系校验的当前集合**：资源失权、事件不相关、关系无效或个人删除均退出 ALL/UNREAD/PENDING 及 total、未读计数；历史行与读态保留但不计入。待处理仅当前开放且当前可处理的请求。筛选、total、last、时间/id 倒序 SHALL 同源并在数据库分页前执行，不扩大本人收件关系或复制组织权限规则。仅「请求已处理但收件资格未变」不得伪造资格失效。GET 不标读。

#### Scenario: 未读与评论跨页组合

- **WHEN** 用户选择未读与评论并翻页
- **THEN** 只返回本人当前有效、未读的评论，total/last 为该交集，重复时间仍按 id 倒序，无漏项或其他收件人内容

#### Scenario: 当前处理权被撤销

- **WHEN** 本人仍有旧请求收件关系，但申请已失效或当前审核/查看权撤销
- **THEN** 当前权限或事件细筛不通过的通知退出 ALL/UNREAD/PENDING 及未读计数；历史行与 readAt 保留，不写资格字段、不自动减少历史处理记录；若仅请求已处理但收件资格未变，仍保留当前可见关系与读态

## ADDED Requirements

### Requirement: 客户对接审核通知投递与处理

客户对接审核请求与结果 SHALL 仅在员工新增进入待审后产生；创始人自己新增的记录 SHALL 按「免审查」处理：由本人在创建事务内完成审核并 fast-forward 到 `APPROVED`，不产生 `CUSTOMER_LIAISON_REQUESTED` 请求通知或结果通知。免审查由创始人本人审核并快速推进到 APPROVED，记录真实审核人与审核时刻。客户对接审核请求 SHALL 仅为当前在职且满足客户 `cust edit=mng` 的全部创始人建立有效收件关系；结果 SHALL 仅为该记录作者建立，且作者当前仍对客户有查看权。作者撤权后不建立结果收件关系，历史请求关系保留但不授予当前访问权。处理 SHALL 由客户对接记录自身的审核入口执行，处理权限由客户当前 `cust edit=mng` 与记录状态判定，不要求先读取通知，个人删除请求通知不得使普通详情审核入口失效；处理后请求对原候选仍可见但 canProcess=false。

#### Scenario: 创始人免审查通过不产生待审或结果通知

- **WHEN** 创始人作为作者新增一条对接记录
- **THEN** 记录直接 `APPROVED` 且 reviewerUserId 为作者本人、reviewedAt 非空，不进入待审；不产生 `CUSTOMER_LIAISON_REQUESTED` 请求通知或 `APPROVED/REJECTED` 结果通知，不建立任何收件关系

#### Scenario: 请求仅全部合资格创始人

- **WHEN** 员工新增一条待审对接记录，存在多名在职创始人、作者与另一有客户查看权的关联人员
- **THEN** 全部当前在职且满足 `cust edit=mng` 的创始人各建立一条请求收件关系；作者与关联人员不因可见或书写身份收到请求，不向全部有查看权者广播

#### Scenario: 结果仅作者且按当前查看权

- **WHEN** 创始人审核后，作者仍对客户有查看权，另一关联人员也有查看权
- **THEN** 仅作者建立结果收件关系；另一关联人员不收到结果，作者经各自请求读取结果及共享处理信息

#### Scenario: 作者撤权不收结果

- **WHEN** 作者在待审期间失去客户查看权，创始人随后审核
- **THEN** 不为其建立结果收件关系；其历史请求关系保留但不进入列表、未读或处理入口，不返回目标内容或处理详情

#### Scenario: 普通详情可审不依赖通知关系

- **WHEN** 创始人个人删除了该请求通知，仍从客户详情的对接记录入口执行审核
- **THEN** 审核正常完成、状态与结果通知正确写入；不因个人删除关系而失去审核能力，也不因审核动作人为授予历史通知访问权

#### Scenario: 处理后请求仍可见但不可处理

- **WHEN** 一名创始人处理请求后，另一名仍合资格的创始人查看该请求
- **THEN** 请求仍进入其列表/未读（按本人 readAt），显示已处理结果，但 canProcess=false 且不可再次处理

#### Scenario: 评论与标签不接受对接目标

- **WHEN** 调用方以 `CUSTOMER_LIAISON` 作为评论或标签的目标类型
- **THEN** 评论/标签入口按既有 TASK/JOURNAL 合同拒绝，不把对接记录当作任务或日志处理，不写入评论或标签关系

### Requirement: 客户对接审核请求不参与任务刷新

客户对接审核请求 SHALL NOT 参与 `NotificationDeliveryCorrectionService` 的任务请求收件关系补建。权威 `backend--notification` 的刷新范围仅为开放审核/验收/交接请求；客户对接请求不是任务审核/验收/交接类型。其请求收件关系 SHALL 仅在发布时按当时在职且 `cust edit=mng` 的创始人一次性建立；之后资格/人事变化只由读取时当前资格谓词动态过滤，不补建、不删除历史关系、不重置读态。

#### Scenario: 对接请求不随人事任务刷新补建

- **WHEN** 存在开放的 `CUSTOMER_LIAISON_REQUESTED`，随后发生创始人任职/客户编辑资格变化或任务变化并触发收件关系修正
- **THEN** 修正服务仅处理开放任务审核/验收/交接请求，不遍历、不补建该客户对接请求的收件关系，不产生新事件、不重置读态/个人删除/处理结果

### Requirement: 客户对接审核通知沿用统一读取与筛选

客户对接审核通知 SHALL 进入本人通知列表、total、未读、详情与标读的同一资格谓词，归类到 REVIEW 分类；列表默认按发生时间倒序、同时间按标识倒序，提供标准分页与同源总数。集合与单项访问一致：目标资源按当前客户查看权与事件候选校验，不满足即排除或拒绝，不返回脱敏详情或历史读态作为回退；详情成功标读沿用既有幂等首次已读规则。通知详情 DTO SHALL 对 CUSTOMER_LIAISON 目标暴露 `customerId`（等于 `liaison.customer_id`）且 `targetId` 等于 `liaison.id`；其他目标类型该字段为 null。该字段 SHALL 进入服务端 OpenAPI schema，并重新生成全部客户端 OpenAPI snapshot 与 Flutter 生成模型。

#### Scenario: 读取按当前创始人资格过滤

- **WHEN** 请求发布后某创始人离职或失去客户 `cust edit=mng` 资格，或另一名发布时未建关系的当前合格创始人查询通知列表
- **THEN** 前者虽有历史关系也退出列表/未读/待处理且不可处理；后者因无有效收件关系不出现，且不会因查询被补建关系；历史关系、读态与共享处理事实保留，不新增事件或修正关系

#### Scenario: 列表与详情一致

- **WHEN** 创始人分别查询通知列表与直接请求一条客户对接审核请求详情，或请求非 CUSTOMER_LIAISON 目标的通知详情
- **THEN** 请求进入 REVIEW 分类、列表与 total 与详情一致；未读按本人 `readAt` 计算，详情成功后仅本人首次已读时间写入；客户对接详情 `customerId` 等于 `liaison.customer_id`、`targetId` 等于 `liaison.id`，非 CUSTOMER_LIAISON 详情的 `customerId` 为 null

#### Scenario: 目标客户无权时排除

- **WHEN** 收件人历史收到客户对接审核通知，但已失去该客户查看权
- **THEN** 列表、total 与未读排除该条，详情与标读按同一权限条件拒绝，不返回目标内容、处理详情或本人读态
