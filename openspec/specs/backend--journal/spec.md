# backend--journal Specification

## Purpose

定义逐天日志这一张实体表的身份、原文和创建人，以人和日期确定唯一记录。日志模块负责近三天改写、历史读取、日期区间查询及向报告模块提供已保存原文，日志的页面表现由页面规格负责。

## Requirements

### Requirement: 日志记录标识原文日期和创建人

系统 SHALL 持久化日志，每条日志 SHALL 包含日志 id、日志原文、业务日期、创建人 id 与服务端写入的创建时刻。创建人 id SHALL 指向存在的用户，日期 SHALL 是业务日期而非文本中的日期；创建时刻 SHALL 是 UTC 瞬时，不得由客户端指定。原文 SHALL 保持用户提交的内容，SHALL NOT 用 AI 改写结果替换。

#### Scenario: 读取日志身份与内容

- **WHEN** 读取一条日志
- **THEN** 能确定其标识、原文、业务日期、创建人与创建时刻，原文与已接受的用户输入一致

#### Scenario: 创建人不存在

- **WHEN** 新建日志所指向的用户不存在
- **THEN** 写入失败，不生成孤立日志

### Requirement: 日志以人加日期为单位持久化
日志 SHALL 以「创建人 id、日期」作为逻辑唯一键。同一人同一天重复提交或并发提交 SHALL NOT 产生第二条日志；当天改写 SHALL 更新同一条记录，保留日志 id、创建人和日期。

#### Scenario: 同一人同一天唯一
- **WHEN** 同一创建人在同一天已有日志并再次提交
- **THEN** 当天允许改写时更新已有记录，不产生第二条

#### Scenario: 并发保存
- **WHEN** 同一创建人同一天的两个写入同时到达
- **THEN** 存储仍只有一条该人该日的日志

### Requirement: 日志读写采用日志资源权限
日志模块 SHALL 根据创建人提供资源归属事实，并引用 `backend--role-permission` 的 `jrnl` 查看和增改配置。非管理员 SHALL 只能写自己的日志；请求中的创建人 SHALL NOT 代替经过认证的操作者身份。

#### Scenario: 查看下级日志
- **WHEN** 配置为自己或下级的操作者读取其他用户日志
- **THEN** 创建人须属于 `backend--role-permission` 定义的当前有效下级；团队长限本人负责团队员工，部门老总限本人负责部门团队长和员工，范围外返回 `FORBIDDEN`

#### Scenario: 非管理员写他人日志
- **WHEN** 非管理员请求创建或改写另一名用户的日志
- **THEN** 按日志增改的自己准则拒绝，不保存原文或触发报告

### Requirement: 日志原文保存独立于报告生成
用户提交的日志原文 SHALL 在报告模型调用前保存。原文保存失败 SHALL NOT 触发报告；报告生成或写入失败 SHALL NOT 回滚原文保存。原文独立事务提交成功后，日志模块 SHALL 只投递报告后台任务，HTTP SHALL NOT 等待模型；响应 SHALL 返回 `saved=true` 与 `generation.accepted/state`，`accepted` 或 `IN_PROGRESS` SHALL NOT 表述为已生成。队列拒绝或任务异常 SHALL 记录 `FAILED`，SHALL NOT 回滚原文；后台失败由报告读取的 `lastAttempt` 呈现。

原文已提交而报告生成未完成或失败时，保存响应 SHALL 保持 `success=true`、`saved=true`，并单独返回 `generation`；SHALL NOT 用旧报告冒充本次生成成功。普通原文写入失败 SHALL NOT 返回保存成功载荷。

#### Scenario: 报告失败不丢失输入
- **WHEN** 已保存日志后的后台报告生成失败
- **THEN** 日志原文和日期归属仍可查询，保存响应仍为 `saved=true`，失败由报告读取的 `lastAttempt` 单独呈现

#### Scenario: 原文保存失败
- **WHEN** 日志写入因权限、日期或存储失败而未提交
- **THEN** 不用未保存内容投递报告，不返回原文保存成功

#### Scenario: 保存不等待模型
- **WHEN** 原文已提交且后台任务投递成功
- **THEN** HTTP 在模型调用完成前返回 `saved=true` 与 `generation.accepted=true/state=IN_PROGRESS`，不返回本次报告内容

#### Scenario: 队列拒绝保留原文
- **WHEN** 有界执行器拒绝后台任务
- **THEN** `generation.accepted=false/state=FAILED`，日志原文仍可查询，不回滚保存结果

### Requirement: 日志不产生 AI 拆解的衍生记录
日志模块 SHALL 将已保存的原文直接作为报告输入，SHALL NOT 调用 AI 对原文分条、拆解任务或生成衍生日志表记录。保留用户引用任务的能力 SHALL NOT 依赖 AI 拆解，也 SHALL NOT 使 AI 自动建立任务关联。

#### Scenario: 用户提交包含多个工作事项
- **WHEN** 用户保存含多个工作事项的原文
- **THEN** 原文整体保存并供报告分析，不产生 AI 拆出的日志条

### Requirement: 日志按创建人及日期区间查询
日志模块 SHALL 支持按创建人和业务日期区间查询，并逐条核验查看权限。最近十天查询 SHALL 取当前业务日期及此前九天，按日期倒序返回实际存在的日志；没有日志的日期 SHALL NOT 伪造记录补齐十条。

#### Scenario: 最近十天中有缺席日期
- **WHEN** 查询本人最近十天且只有四个日期保存了日志
- **THEN** 返回这四条及各自日期，不把十天解释为任意最近十条

#### Scenario: 日期区间越界
- **WHEN** 日期区间起点晚于终点
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

### Requirement: 日志按业务日期提供绿墙聚合读数
日志模块 SHALL 为管理端首页绿墙提供只读聚合：按配置业务时区的业务日期统计每日的有效原文日志条数，一个业务日期对应一个聚合值，作为绿墙的真实来源。只计已保存原文的有效日志记录；同一创建人同一业务日期的多次改写 SHALL 只计一次（复用本规格「创建人 id、日期」唯一键），SHALL NOT 因改写增加计数。

聚合 SHALL 只覆盖当前操作者按 `backend--role-permission` 的 `jrnl` 查看准则可见的范围，SHALL NOT 用聚合值绕过或扩大日志查看范围；聚合读数 SHALL NOT 返回单条日志原文、创建人明细或任何可定位到个人的记录，也 SHALL NOT 为此新建统计表、汇总实体或缓存快照。

#### Scenario: 同人同日重写只计一次
- **WHEN** 同一名创建人同一业务日期先保存日志再改写同一篇原文
- **THEN** 该业务日期的聚合值仍为一，不因改写增加

#### Scenario: 只给聚合不给明细
- **WHEN** 调用方读取绿墙聚合
- **THEN** 只得到按业务日期的条数，拿不到单条原文或创建人明细

#### Scenario: 聚合不扩大查看范围
- **WHEN** 操作者按 `jrnl` 查看准则只能看到自己或下级的日志
- **THEN** 聚合值只反映该可见范围，不用公司口径的聚合绕过日志查看范围

### Requirement: 日志业务异常按统一错误族映射

日志模块 SHALL 把本表可预期的失败映射到 `standard--backend-server-foundation` 的稳定错误码；权限不足 SHALL 被拒绝，且 SHALL NOT 通过错误细节枚举无权日志。原文保存成功后的报告失败 SHALL 作为独立的后台结果标识，SHALL NOT 把已提交原文的保存结果改为失败。

#### Scenario: 日志失败按操作条件映射

- **WHEN** 日志操作出现下表所列失败
- **THEN** 返回对应稳定 code 和 HTTP 状态，并保持所列数据效果

| code | HTTP | 触发条件 | 结果约束 |
|---|---|---|---|
| `VALIDATION_FAILED` | 400 | 日期区间起点晚于终点、日期或原文格式非法、创建人标识缺失 | 指明失败字段；不返回无边界的全部日志 |
| `NOT_FOUND` | 404 | 按标识读取不存在的日志；创建人或被查询用户不存在 | 不暴露内部细节；不生成孤立日志 |
| `FORBIDDEN` | 403 | 非管理员请求创建或改写他人日志；查看被拦截 | 拒绝且不保存原文、不触发报告；与不存在相区分，文案不枚举无权日志 |
| `STATE_CONFLICT` | 409 | 已有日志的创建时刻距当前满 24 小时后的改写；补写并发后到；D-3 及更早或未来日期；写入期间目标已不在允许的新建窗口 | 「当前状态不允许」，历史原文与归属不变；窗口内同一日志的再次修改仍是成功更新 |
| `INTERNAL_ERROR` | 500 | 原文保存或事务提交失败 | 不返回堆栈或异常类名；不用未保存内容触发报告，不返回保存成功 |

#### Scenario: 窗口外改写被拒且与不存在区分

- **WHEN** 分别请求修改一条窗口外（创建满 24 小时）的日志与一条不存在的日志
- **THEN** 前者返回 `STATE_CONFLICT` 并保持原文，后者返回 `NOT_FOUND`，两者 code 不同

#### Scenario: 历史日志改写被拒且与不存在区分

- **WHEN** 分别请求修改一条 D-1 已存在但创建时刻已满 24 小时的日志与一条不存在的日志
- **THEN** 前者返回 `STATE_CONFLICT` 并保持原文，后者返回 `NOT_FOUND`，两者 code 不同

#### Scenario: 当天重写是成功而非冲突

- **WHEN** 创建人在窗口内再次提交同一篇日志
- **THEN** 更新同一条记录并返回成功，不返回 `STATE_CONFLICT`，也不产生第二条日志

#### Scenario: 报告失败不改变原文保存结果

- **WHEN** 原文已保存成功而随后的后台报告生成失败
- **THEN** 保存响应仍为 `saved=true`，报告失败由报告读取的 `lastAttempt=FAILED` 呈现，原文保存结果仍为成功且原文可查询

#### Scenario: 原文保存失败不触发报告

- **WHEN** 日志写入因权限、日期或存储原因未提交
- **THEN** 按对应失败 code 返回，不返回原文保存成功，也不用未保存内容触发 `backend--ai-report` 的生成

### Requirement: 日志按下级范围提供只读列表

日志模块 SHALL 提供只读列表 `GET /api/journals/subordinates`，接受可选 `creatorKeyword`（创建人姓名或账号字面子串）、`start`、`end`（业务日期，缺省为当前业务日期及此前九个业务日）、`page`（默认 0）与 `size`（默认 20，1–100）。

集合 SHALL 只包含当前操作者按 `backend--role-permission` 的 `jrnl` 查看准则可见、且创建人不是本人的日志；即管理员覆盖全部创建人，其余职位只覆盖权限规格定义的当前有效下级，不因职位较低而跨组织放行。准则为无查看权时 SHALL 返回权限拒绝。列表 SHALL 逐条包含日志标识、正文、创建人标识、创建人姓名、创建人职位名称与业务日期；分页与 `total` SHALL 使用同一谓词，排序 SHALL 按业务日期倒序并以日志标识兜底。

本接口 SHALL 始终排除本人，仅提供读取，不扩大权限；查看范围沿用现有矩阵（管理员 `mng`，其他职位 `hie`）。

#### Scenario: 上级读到下级日志

- **WHEN** 职位为团队长的操作者请求 `GET /api/journals/subordinates`
- **THEN** 返回其下属在最近十个业务日的日志，按日期倒序，每条带创建人姓名与职位名称

#### Scenario: 本人日志不在该列表

- **WHEN** 操作者本人在同一日期区间有日志，且其下属也有日志
- **THEN** 结果只包含下属日志，本人日志仍通过按创建人查询的既有接口读取

#### Scenario: 无下属职位得到空集合

- **WHEN** 职位为员工的操作者请求该列表
- **THEN** 返回空集合与 `total=0`，不返回权限拒绝

#### Scenario: 日期区间非法

- **WHEN** `start` 晚于 `end` 或日期无法解析
- **THEN** 返回可识别的参数失败，不返回无边界的全部日志

#### Scenario: 无查看权

- **WHEN** 操作者的 `jrnl` 查看准则为不通过
- **THEN** 返回权限拒绝，不返回任何日志

### Requirement: 下级日志按人员日期筛选
下级日志列表 SHALL 接受可选 creatorKeyword、start、end。人员条件按创建人姓名/账号忽略大小写的字面子串匹配，空串等价未筛选；日期缺省最近十个业务日。数据和 total SHALL 使用相同授权、人员、日期和排除本人条件，按业务日期倒序及 id 倒序分页；逆序日期拒绝，任何筛选均不可扩大权限。
#### Scenario: 人员与日期共同过滤
- **WHEN** 用户设置人员关键词与有效日期范围
- **THEN** 仅返回符合条件的可见非本人日志，total 与分页同源

### Requirement: 下级日志摘要整页携带标签
下级日志分页响应 SHALL 在授权、人员日期筛选及分页后，为整页 JournalScopeView 批量装配有序 tags；无标签返回空数组，不逐条查询。客户端 SHALL 直接使用摘要中的标签，不逐条发出标签请求；真实批量读取失败 SHALL 保留错误，不伪装为空标签。
#### Scenario: 单次批量读取与错误边界
- **WHEN** 一页可见下级日志包含有标签与无标签记录
- **THEN** 服务端只对该页 id 进行一次批量标签查询，客户端只发出一次列表请求；批量查询失败时返回真实错误

### Requirement: 补写创建的并发唯一与跨日复核

D-1 或 D-2 的补写创建 SHALL 依靠既有 `(creator_id, business_date)` 唯一约束和事务内的行状态判断，只允许一个写入成功；并发中的后到请求 SHALL 返回 `STATE_CONFLICT`，SHALL NOT 在首次插入后继续执行覆盖更新。新建 SHALL 在写入前、取得行锁后和提交前复核目标日期仍位于创建窗口；更新 SHALL 在读取后、行锁后和正文变更后复核日志仍处于建后 24 小时窗口，超出窗口即回滚。跨过业务日界本身 SHALL NOT 作为更新回滚的理由。

#### Scenario: 两个并发首次补写

- **WHEN** 两个请求同时为同一人同一 D-1 日期补写不同的缺失日志，且此前没有记录
- **THEN** 至多一条记录成功创建，另一请求返回 `STATE_CONFLICT`，不得覆盖先成功写入的正文

#### Scenario: 新建期间跨日但仍在补写窗口

- **WHEN** 补写 D-1 的缺失日志在业务日 D 开始，写入期间跨到 D+1，目标日期成为新业务日的 D-2 且记录仍未创建
- **THEN** 按新的当前业务日复核后仍可成功创建，创建时刻沿用本次写入的服务端瞬时，之后按 24 小时窗口决定可编辑性

#### Scenario: 新建期间跨出补写窗口

- **WHEN** 新建请求执行期间目标日期已早于当时业务日的 D-2
- **THEN** 事务回滚，不产生日志，返回 `STATE_CONFLICT`

#### Scenario: 更新期间跨日

- **WHEN** 已有日志在修改期间跨过业务日界，且创建时刻距新的当前瞬时仍不足 24 小时
- **THEN** 提交成功，原文按本次修改落库；业务日期与 id 不变，不得把这次修改降级为历史补写

### Requirement: 日志附属写入与评论边界

日志正文、结构化任务引用与普通标签 SHALL 共用同一个可编辑窗口：仅当 `0 ≤ 当前瞬时 - created_at < 24 小时` 时允许修改。标签资格 SHALL 与正文编辑资格同源，超出窗口的历史日志（含补写后超过 24 小时的日志）不得再通过普通标签接口增删。唯一例外是创建请求的 `initialTagIds`，它只在日志尚未创建时随首次保存原子生效。日志评论 SHALL 保持独立：已保存历史日志或只读日志仍按 `backend--comment` 的目标查看权限允许读取及发表评论，评论不得解除正文或标签的只读限制。

#### Scenario: 补写后的标签入口

- **WHEN** 用户对 24 小时内创建的日志请求标签编辑资格或直接增删标签
- **THEN** 资格返回 true，写入成功，正文与业务日期不变；超出窗口时资格为 false 且直接写入返回 `STATE_CONFLICT`

#### Scenario: 历史日志评论

- **WHEN** 有目标查看权限的用户打开一篇只读的历史日志
- **THEN** 仍可按既有评论合同读取及发表评论，正文与标签保持不变

### Requirement: 日志创建可原子设置初始标签

`PUT /api/journals/daily` SHALL 接受可选 `initialTagIds`。它只在该次请求确实创建新日志时应用；标签必须是既有有效标签，标签目录当前对所有已登录用户开放，选择标签不等于获得标签管理或目标日志写入权限，日志创建授权仍须先满足。该字段不允许创建标签。重复 id SHALL 按首次出现去重，无效或已停用标签 SHALL 返回 `VALIDATION_FAILED` 并定位 `initialTagIds`。日志行、引用编码、初始标签关系 SHALL 在同一事务内提交，标签顺序按请求去重后的顺序；任一步失败 SHALL 整体回滚且不投递报告。旧客户端省略或传空数组 SHALL 表示不设置初始标签，不得清空任何既有标签；目标记录已存在时传入非空 `initialTagIds` SHALL 返回 `STATE_CONFLICT`，既有标签不变。

#### Scenario: 创建时带初始标签

- **WHEN** 用户创建今天日志或确认补写 D-1/D-2 缺失日志，并选择两个既有有效标签
- **THEN** 正文、引用、日志行和两条有序标签关系一起提交；返回标签，后续增删按该日志的 24 小时窗口判定

#### Scenario: 无效初始标签整体回滚

- **WHEN** 创建请求携带不存在或已停用的标签 id
- **THEN** 返回 `VALIDATION_FAILED`，日志行和标签关系均不写入，不投递报告

#### Scenario: 更新传入初始标签

- **WHEN** 目标日志已存在，请求再次携带非空 `initialTagIds`
- **THEN** 返回 `STATE_CONFLICT`，不修改正文、引用或既有标签

#### Scenario: 旧客户端不误清标签

- **WHEN** 旧客户端更新今天已有日志时省略 `initialTagIds`
- **THEN** 保存成功且既有标签保持不变，标签不被清空或重排

#### Scenario: 并发补写不写标签覆盖

- **WHEN** 两个请求并发补写同一历史日期且都携带不同初始标签
- **THEN** 只有一个创建成功并写入自己的标签；后到请求返回 `STATE_CONFLICT`，不得替换首份日志的标签

#### Scenario: 初始标签不绕过日志创建权限

- **WHEN** 用户没有目标创建人/日期的日志创建或写入资格，却携带合法 `initialTagIds` 请求创建他人日志
- **THEN** 返回 `FORBIDDEN`，不创建日志或标签关系，不投递报告；合法标签不能提升日志写权限

### Requirement: 日志创建窗口与建后 24 小时编辑窗口

日志模块 SHALL 以部署业务时区的当前业务日 D 决定创建资格，以服务端记录的创建时刻决定编辑资格：新建仅允许 T 等于 D，或 T 为 D-1/D-2 且该人该日尚无有效日志；更新 SHALL 只在 `0 ≤ 当前瞬时 - created_at < 24 小时` 时允许改写正文与引用，与 T 是否为 D、是否补写无关。创建时刻 SHALL 由服务端时钟在首次持久化时写入 UTC，此后 SHALL NOT 被正文、引用、状态或标签变更改写；迁移产生的历史行 SHALL 以业务日 00:00（业务时区）反推，使早于当前业务日的历史行落在窗口外，当前业务日的行仍与升级前一样可编辑。T 早于 D-2 或晚于 D 时新建 SHALL 被拒绝；更新超出窗口时 SHALL 返回 `STATE_CONFLICT` 并保留既有原文。补写的「确认」仍由客户端完成，服务端 SHALL NOT 信任客户端自称已确认，只按业务日期、现有记录状态与创建时刻判定。任何更新 SHALL 保留日志 id、创建人和业务日期，任何职位均不得绕过。

#### Scenario: 今天新建或更新

- **WHEN** 操作者在业务日 D 提交本人今天缺失的日志，或修改本人今天已有且仍在 24 小时窗口内的日志
- **THEN** 缺失时新建一条，已有时更新同一条；id、创建人和日期保持不变

#### Scenario: 补写昨天或前天

- **WHEN** 操作者确认补写 D-1 或 D-2 且该日期尚无有效日志
- **THEN** 创建一条该日期的日志，返回保存成功，创建时刻为本次写入的服务端瞬时

#### Scenario: 补写成功后仍在窗口内

- **WHEN** 操作者在补写成功后 24 小时内再次提交该 D-1/D-2 日志的正文或引用
- **THEN** 更新成功并保留原 id、创建人和业务日期，不产生第二条记录

#### Scenario: 超过建后 24 小时

- **WHEN** 操作者提交一条创建时刻早于 24 小时的日志更新，包括管理员或创始人
- **THEN** 返回 `STATE_CONFLICT`，原文、引用、id、创建人和日期均不变，不触发报告

#### Scenario: 窗口外与未来日期

- **WHEN** 请求新建 D-3 及更早、或 D 之后的日志
- **THEN** 返回 `STATE_CONFLICT`，不写入、不覆盖既有日志，也不触发报告

#### Scenario: 升级回填历史创建时刻

- **WHEN** 升级到含 `created_at` 的版本并执行迁移回填
- **THEN** 既有日志的创建时刻取业务日 00:00（业务时区）对应的 UTC 瞬时，早于当前业务日的历史行落在 24 小时窗口外，当前业务日的行仍与升级前一样可编辑

## 边界与依赖

用户身份和职位来自 `backend--user`，权限来自 `backend--role-permission`，已保存原文供 `backend--ai-report` 使用。共用数据约束及多公司预留引用 `standard--backend-data-model-common`；物理字段、实体和仓储拆分遵循 `standard--backend-data-access`。业务时区须由部署显式配置（默认 `+08:00`）并由服务端统一使用，客户端本地日期不作为写入判据。日志引用任务保留需求，本轮不新增或迁移其独立关系表。绿墙按业务日期聚合的读取口径由本规格负责，管理端首页 `frontend--admin-home` 只引用该读数，聚合与分页判据引用 `standard--api-read-pattern`，不在日志表另建统计表。

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 日志 | Epic | [71163459 日志管理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163459) | 下级日志按人员日期筛选、下级日志摘要整页携带标签、日志不产生 AI 拆解的衍生记录、日志业务异常按统一错误族映射、日志以人加日期为单位持久化、日志创建可原子设置初始标签、日志创建窗口与建后 24 小时编辑窗口、日志原文保存独立于报告生成、日志按下级范围提供只读列表、日志按业务日期提供绿墙聚合读数、日志按创建人及日期区间查询、日志记录标识原文日期和创建人、日志读写采用日志资源权限、日志附属写入与评论边界、补写创建的并发唯一与跨日复核 |
| 日志 | Feature | [71163462 逐日日志写入与保护](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163462) | 日志不产生 AI 拆解的衍生记录、日志以人加日期为单位持久化、日志创建可原子设置初始标签、日志创建窗口与建后 24 小时编辑窗口、日志原文保存独立于报告生成、日志记录标识原文日期和创建人、日志附属写入与评论边界、补写创建的并发唯一与跨日复核 |
| 日志 | Story | [71163466 记录日志原文、业务日期与创建人](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163466) | 日志记录标识原文日期和创建人 |
| 日志 | Story | [71163470 日志人日唯一、创建与编辑窗口](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163470) | 日志以人加日期为单位持久化、日志创建窗口与建后 24 小时编辑窗口、补写创建的并发唯一与跨日复核、日志附属写入与评论边界、日志创建可原子设置初始标签 |
| 日志 | Story | [71163475 先保存原文再触发报告，报告失败不回滚](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163475) | 日志原文保存独立于报告生成 |
| 日志 | Story | [71163478 原文整体保存不做 AI 拆解](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163478) | 日志不产生 AI 拆解的衍生记录 |
| 日志 | Feature | [71163484 日志访问权限与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163484) | 下级日志按人员日期筛选、下级日志摘要整页携带标签、日志业务异常按统一错误族映射、日志按下级范围提供只读列表、日志按业务日期提供绿墙聚合读数、日志按创建人及日期区间查询、日志读写采用日志资源权限 |
| 日志 | Story | [71163487 日志读写权限与资源归属](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163487) | 日志读写采用日志资源权限 |
| 日志 | Story | [71163490 日志范围查询、下级筛选与绿墙统计](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163490) | 日志按业务日期提供绿墙聚合读数、日志按创建人及日期区间查询、日志按下级范围提供只读列表、下级日志按人员日期筛选、下级日志摘要整页携带标签 |
| 公共能力 | Epic | [71163317 &#91;非功能性需求&#93;公共基础与工程规范](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163317) | 日志业务异常按统一错误族映射 |
| 公共能力 | Feature | [71163320 服务端基础与公共数据约束](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163320) | 日志业务异常按统一错误族映射 |
| 公共能力 | Story | [71163326 统一响应体与集中异常处理](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163326) | 日志业务异常按统一错误族映射 |
| 日志 | Story | [71306130 日志业务错误映射](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71306130) | 日志业务异常按统一错误族映射 |
