# backend--customer-liaison Specification

## Purpose

客户对接记录以最小事实保存客户、书写人、对接时间和正文，支持具有客户查看权的人员新增，并通过分页接口供客户详情按时间回看；不引入修改、删除、附件或通知字段。书写人姓名只是读取时对当前用户事实的投影，不是对接记录的作者姓名快照列。

## Requirements

### Requirement: 可查看客户的人员新增对接记录

系统 SHALL 提供 `POST /api/customers/{id}/liaisons`，新增权限完全复用当前客户查看权限：创始人或本人有当前有效 customer_user 的在职人员可新增。员工新增记录 SHALL 进入 `PENDING`，`reviewerUserId/reviewedAt` 为空，仅作者与创始人可见，由创始人显式审核后才进入 `APPROVED` 或 `REJECTED`；创始人自己新增的记录 SHALL 按「免审查」处理：由创始人在同一创建事务内本人审核并 fast-forward 到 `APPROVED`，写入 `reviewerUserId=作者`、`reviewedAt=免审查完成时刻`、`reviewComment=null`，不进入 `PENDING`，不产生 `CUSTOMER_LIAISON_REQUESTED` 请求通知或结果通知。免审查由创始人本人审核，并在创建事务内直接快速推进到 APPROVED，记录真实审核人与审核时刻。

#### Scenario: 有效关联人员新增并读取

- **WHEN** 有当前有效客户授权的员工提交合法对接时刻和正文
- **THEN** 保存所属客户、当前登录作者、UTC 毫秒时刻及 trim 后完整正文，状态为 `PENDING`，reviewerUserId/reviewedAt 为空，返回含状态的记录；作者与创始人可读到该待审记录，其他有客户查看权者不可见；发布一条请求通知给创始人，成功写入只有一条业务审计

#### Scenario: 创始人新增按免审查通过

- **WHEN** 创始人提交合法对接时刻和正文
- **THEN** 保存所属客户、当前登录作者、UTC 毫秒时刻及 trim 后完整正文，状态为 `APPROVED`，reviewerUserId 为该作者、reviewedAt 为本次免审查完成时刻且非空（不以用户填写的 liaisonAt 代替），reviewComment 为空；不产生待审请求或结果通知，所有有客户查看权者均可读；成功写入只有一条 CUSTOMER_LIAISON_CREATE 业务审计，其 after 快照含 status/reviewerUserId/reviewedAt，且没有追加 CUSTOMER_LIAISON_REVIEW

#### Scenario: 失权拒绝与认证作者

- **WHEN** 无授权、授权已撤销或到期的人员提交，或有权人员请求夹带 authorUserId 等未知字段
- **THEN** 失权请求沿客户授权语义拒绝且不新增记录；有权请求按既有未知字段处理语义执行，作者始终取当前认证身份，客户端字段不得覆盖，不因曾是作者而取得权限

#### Scenario: 正文与时间校验

- **WHEN** 正文为空白、超过 4000 码点，或 liaisonAt 缺失或不是有效时刻
- **THEN** 返回 VALIDATION_FAILED 并定位相应字段，整条不写；合法多行正文及 4000 码点正文完整保存

#### Scenario: 补充约束原条款

- **WHEN** 审查该能力的实现与运行结果
- **THEN** 请求只接受 liaisonAt（UTC 毫秒时刻）和 content（trim 后 1–4000 Unicode 码点）；authorUserId SHALL 由认证身份写入，不接受客户端作者、姓名、客户或记录标识。服务端 SHALL 在单事务内校验并新增记录，非创始人新增 SHALL 发布一条 `CUSTOMER_LIAISON_REQUESTED` 通知（投递创始人）；所有新增成功 SHALL 沿通用业务审计追加一条 CUSTOMER_LIAISON_CREATE、CUSTOMER 目标的成功记录，创始人免审查与创建属于同一请求，该 after 快照 SHALL 含 `status`、`reviewerUserId`、`reviewedAt`，且 MUST NOT 再追加 `CUSTOMER_LIAISON_REVIEW`；失败沿既有失败审计处理。不新增权限资源、修改或删除入口。

### Requirement: 对接记录读取沿用客户详情授权

对接记录读取 SHALL 沿用客户详情现有授权并按状态可见性收窄：`cust view=mng`（创始人）可读任意存在客户的全部记录；其他在职人员仅当本人存在当前有效 `customer_user` 关系时可读，且只读 `APPROVED` 记录与本人为作者的 `PENDING/REJECTED` 记录。无关系按客户详情既有语义拒绝；列表与客户详情 MUST 使用同一授权事实和时刻，状态过滤 SHALL 与授权共用同一事实，不按组织层级、任务审核资格、客户管理范围或书写人身份扩大，不提供跨客户或按用户列举入口。

#### Scenario: 创始人与普通关联读取

- **WHEN** 创始人无个人关联读取任意客户对接记录，管理员仅凭本人一条有效 `customer_user` 关系读取同一客户
- **THEN** 创始人可读该客户全部记录（含待审/拒绝）；管理员只能读其有效关联客户的 `APPROVED` 记录及本人书写的待审/拒绝记录；两者都不因客户管理范围、组织层级、任务审核资格或书写人身份扩大到其它客户

#### Scenario: 授权撤销或到期即时拒绝

- **WHEN** 普通人员的 `customer_user` 关系被人工撤销，或到达 `revoke_at` 后读取对接记录
- **THEN** 读取按客户详情既有失权语义拒绝，不返回记录、总数或客户摘要；清理任务是否已运行不影响结果，作者身份不因历史书写而放行

#### Scenario: 越权与不存在不泄露

- **WHEN** 无关联员工请求某客户记录，或创始人请求不存在客户的记录
- **THEN** 无关联员工在查客户前按客户详情语义拒绝；创始人得到不存在错误；两种路径都不泄露客户是否存在、隐藏名称或跨客户条目

#### Scenario: 作者身份不授予额外权限

- **WHEN** 某在职人员是某客户对接记录的书写人，但没有该客户当前有效 `customer_user` 关系且不是 `cust view=mng`
- **THEN** 读取该客户对接记录仍按客户详情语义拒绝，不返回记录、总数或客户摘要；书写人身份本身不参与授权，也不因是待审作者而放行

### Requirement: 对接记录最小字段与稳定排序

liaison SHALL 持久化 id、customerId、authorUserId、liaisonAt、content、status、reviewerUserId、reviewedAt 八项，另可持久化可空 `reviewComment`（trim 后为空存 NULL，非空最长 2000 码点）；接口在读取时另投影 authorName，响应共 id、customerId、authorUserId、authorName、liaisonAt、content、status、reviewerUserId、reviewedAt 九字段（`reviewComment` 仅在非空时出现、null 键不存在）；authorName 不是持久化列/快照；MUST NOT 增加作者姓名快照、附件、历史、通知、createdAt/updatedAt/deletedAt。

#### Scenario: 最小字段往返

- **WHEN** 由某个用户书写一条对接记录并读取列表
- **THEN** 返回 id、customerId、authorUserId、authorName、liaisonAt、content、status、reviewerUserId、reviewedAt；待审记录 reviewerUserId/reviewedAt 为空；创始人免审查记录 reviewerUserId 为作者本人、reviewedAt 为免审查时刻；显式审核后为审核人与审核时刻；历史迁移行允许 status=APPROVED 且 reviewer 字段为空；authorName 等于当前 `app_user.real_name`，不出现作者姓名快照、附件、历史、通知、创建/更新/删除时间等额外字段或列；liaisonAt 为 UTC `Z` 毫秒

#### Scenario: 作者投影与历史可见性

- **WHEN** 同一客户同页存在多个作者的记录，其中一个作者已离职/停用，一个作者的当前姓名为空白，且某条记录的作者姓名在记录写入后发生变化
- **THEN** 每条记录返回自己的 authorUserId 和当前投影的 authorName；离职作者仍显示姓名、历史记录不被过滤；空白姓名回退为 authorUserId 字符串；姓名变化即时反映在投影中，不读取作者姓名快照，也不按记录逐条请求用户

#### Scenario: 同毫秒排序

- **WHEN** 同一客户存在多条 liaisonAt 相同的记录
- **THEN** 按 id DESC 稳定排序，翻页不重复、不跳过

#### Scenario: 正文完整返回

- **WHEN** 一条记录的正文接近 4000 码点并包含内部换行
- **THEN** 列表返回完整正文，不截断、不转义成 HTML；正文最多 4000 码点的边界由数据合同约束

#### Scenario: 迁移回填与状态约束

- **WHEN** V67.1（`V67_1__customer_liaison_review.sql`）迁移在既有 `liaison` 行上执行，或插入省略 `status` 的新行，或插入非法 `status`
- **THEN** 既有行 `status` 回填为 `APPROVED`、`reviewer_user_id/reviewed_at` 保持空（历史无审核事实，不伪造）；迁移/测试兼容路径直接 JDBC 插入省略 `status` 时落默认 `APPROVED`，但该默认值不代表 API 创建可跳过审核，API 创建必须按创始人免审查/员工待审分流；非法 `status` 被 CHECK 拒绝、整行不写

#### Scenario: 补充约束原条款

- **WHEN** 审查该能力的实现与运行结果
- **THEN** status SHALL 为 `PENDING|APPROVED|REJECTED`，列约束 `NOT NULL DEFAULT 'APPROVED'` 且 `CHECK (status IN ('PENDING','APPROVED','REJECTED'))`；既有行经 V67.1 迁移回填为 `APPROVED`，因没有审核事实而保持 reviewerUserId/reviewedAt 为空。新记录离开 `PENDING` 只有两条路径：员工新增由创始人显式审核后进入 `APPROVED|REJECTED`；创始人自己新增按「免审查」由本人审核并 fast-forward 到 `APPROVED`。免审查和显式审核均写入真实 reviewerUserId、reviewedAt（`reviewedAt` 为审核完成时刻，不是 liaisonAt），`PENDING` 时两者为空，`REJECTED` 时 reviewComment 可取可选理由。authorUserId SHALL 引用写记录的用户（`app_user.user_id`），作者离职/调动不过滤历史，空名回退用户 ID，且不授予客户查看权。liaisonAt SHALL 为 UTC 毫秒，content SHALL 为完整正文（trim 后 1–4000 码点），顺序 SHALL 为 liaisonAt DESC、id DESC。

### Requirement: 客户对接记录只读分页

系统 SHALL 提供 `GET /api/customers/{id}/liaisons` 只读分页查询，使用 `page`、`size`、`items`、`total`、`last` 统一分页约定；默认 size 20、合法范围 1–100；无匹配时 items 为空数组。集合 SHALL 按状态可见性过滤：创始人返回该客户全部记录；其他有权人员返回 `APPROVED` 记录与本人书写的 `PENDING/REJECTED` 记录。items 元素 SHALL 含 id、customerId、authorUserId、authorName、liaisonAt、content、status、reviewerUserId、reviewedAt，`reviewComment` 仅在非空时出现、null 键不存在（与最小字段往返、单条读取同源一致）。查询 MUST NOT 写客户、授权、对接记录或任何其它事实，count 与 page SHALL 使用同一套状态可见谓词。

#### Scenario: 分页与排序

- **WHEN** 某客户有 21 条本人可见记录，分别读取第 0 页和第 1 页
- **THEN** 每页最多 20 条，顺序为 liaisonAt DESC、id DESC；total 为 21，last 正确表示是否还有下一页；每项保留自己的 authorUserId 和 authorName

#### Scenario: 空集合与末页

- **WHEN** 客户没有本人可见的对接记录，或请求 page*size 已不小于 total
- **THEN** 返回 items 为空数组，page/size 回显实际采用值，total/last 正确；不返回其它客户或本人不可见状态的记录

#### Scenario: 只读查询

- **WHEN** 读取成功、失败或在没有记录时重复请求
- **THEN** 不新增/修改/删除任何行，不补建授权或客户关系；失败可重试且不留下部分数据

#### Scenario: 状态可见过滤同源

- **WHEN** 同一客户存在待审、已通过与已驳回三类记录，创始人、作者与另一有客户查看权的关联人员分别读取
- **THEN** 创始人读全三类；作者读已通过及本人待审/已驳回，不读他人待审/已驳回；他人只读已通过；total 与 items 使用同一过滤，不出现他人待审/驳回记录或总数泄漏

### Requirement: 创始人审核对接记录

系统 SHALL 提供 `POST /api/customers/{id}/liaisons/{liaisonId}/review`，仅创始人（`cust edit=mng`）可执行，且只接受员工新增的 `PENDING` 记录；创始人免审查记录已终态，不能再次审核。审核目标 SHALL 与路径客户等值绑定，不匹配按不存在处理，不返回内容、不改状态/通知、不写审核审计。请求只接受 `decision=ACCEPT|REJECT` 与可选 `reviewComment`（trim 后空存 NULL，最长 2000 码点）。服务端 SHALL 在单事务内复核 `PENDING`，写入 `APPROVED|REJECTED`、reviewerUserId、reviewedAt 及理由，结案请求通知并向仍看权的作者发布结果通知，同时追加一条 `CUSTOMER_LIAISON_REVIEW` 成功审计。失败整单回滚并沿既有失败审计处理；非待审、已免审查或重复审核返回 `STATE_CONFLICT`，并发至多一次成功。不提供编辑、重提或撤回入口。

#### Scenario: 创始人接受与驳回

- **WHEN** 创始人对待审记录提交 ACCEPT 或 REJECT（可带可选 reviewComment）
- **THEN** 记录分别转为 `APPROVED` 或 `REJECTED` 并写入 reviewerUserId、reviewedAt；对应请求通知结案，作者收到一条结果通知；成功写入只有一条业务审计

#### Scenario: 非创始人被拒

- **WHEN** 管理员、员工或仅客户查看者调用审核
- **THEN** 返回 FORBIDDEN，记录状态与通知不变，沿既有失败审计追加一条 success=false 的 CUSTOMER_LIAISON_REVIEW 失败审计，不泄露记录是否存在

#### Scenario: 重复与并发审核至多一次

- **WHEN** 对已审核或非 PENDING 的记录再次审核，或两名创始人并发审核同一条待审记录
- **THEN** 至多一次成功、成功审计至多一条，不重复结案或发布结果通知；每个失败请求仍按既有失败审计追加 success=false 记录，记录状态唯一

#### Scenario: 作者撤权不再收结果

- **WHEN** 作者在待审期间失去该客户查看权，创始人随后审核
- **THEN** 记录状态与审计正常写入；作者不建立结果收件关系、不收到结果通知，历史请求关系保留但不授予当前访问权

#### Scenario: 跨客户记录标识不审核

- **WHEN** 创始人在客户 A 路径下提交客户 B 一条存在且待审记录的 id
- **THEN** 按不存在处理，不读取或返回该记录内容；B 记录状态保持 PENDING，请求/结果通知与审核审计均不改变，不泄露 B 记录或客户存在性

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
