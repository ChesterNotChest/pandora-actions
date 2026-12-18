# backend--admin-audit-log Specification

## Purpose

定义系统内已认证业务写操作的技术审计，覆盖成功与可识别的失败，保存安全的操作前后快照与结果；成功审计与业务同事务，失败在原业务回滚后用独立事务追加。审计只追加，不保存密码、token、证件、电话、原始请求/响应、堆栈或长正文，也不是运维 stdout 或通用监控。

## Requirements

### Requirement: 系统日志记录成功与失败的业务写入

系统 SHALL 为任一已认证用户在现有业务写接口上成功提交的变更各追加一条审计记录，并 SHALL 为已识别且已认证的写操作失败追加一条失败记录，不按 Web/APP 来源或操作者职位排除。记录 SHALL 包含 UTC 毫秒时刻、真实操作者 id/姓名/职位快照、稳定动作码、目标类型、目标 id（创建失败尚无 id、GOAL_HOME 或客户批量导入时可为空，不得伪造 0/负数）、按需关联、成功标志、失败码/安全原因及操作前后快照。操作者 SHALL 取自认证身份；未认证、无操作者、读取、登录/登出、自动 AI 报告生成/重试 SHALL NOT 记录。一次请求 SHALL 只有一个终态，复合写入 SHALL NOT 拆成重复事件。

#### Scenario: 不同职位和入口的成功写入

- **WHEN** 员工在员工端保存日志、团队长在管理端调整成员、管理员创建人员
- **THEN** 分别产生一条带真实操作者、动作、目标、成功标志与可用结构化详情的记录，不因来源或职位被排除

#### Scenario: 已认证失败写入产生失败记录

- **WHEN** 已认证用户对已识别的业务写接口提交被拒绝的请求（403、400、409 或 500）
- **THEN** 原业务不提交，失败审计在原事务回滚后追加一条 success=false 的记录，带稳定错误码/安全原因与可用详情；原始 HTTP 状态不变

#### Scenario: 读取不产生系统日志

- **WHEN** 用户读取任务、日志、标签、评论、人员、审计或系统信息
- **THEN** 不新增系统日志记录

#### Scenario: 登录、未认证与自动 AI 不产生系统日志

- **WHEN** 未认证请求、登录/登出、读取或自动 AI 报告生成/重试发生
- **THEN** 不新增系统日志记录，也不伪造操作者或系统用户

#### Scenario: 创建失败不伪造目标 id

- **WHEN** 创建类写操作在生成业务 id 前失败，或客户批量导入成功但不存在单一客户目标
- **THEN** 失败创建 targetId 为空；CUSTOMER_IMPORT 成功时 targetType=CUSTOMER、targetId 为空，不写 0/负数/UUID；单客户成功创建仍带真实新 id

### Requirement: 成功同事务、失败回滚后独立事务
每条成功审计 SHALL 与对应业务变更在同一数据库事务内提交；审计追加失败 SHALL 使业务变更回滚并返回统一内部失败，SHALL NOT 出现“业务已成功但没有审计”的提交结果。失败审计 SHALL 仅在原业务事务已回滚（或确认没有可回滚的业务事务）后，以独立事务追加；失败审计自身失败 SHALL NOT 覆盖或替换原始 400/403/409/500 响应，SHALL NOT 把已回滚业务记为成功。失败路径 SHALL NOT 在即将回滚的同一事务内写入。审计表 SHALL 只追加，业务层 SHALL NOT 提供编辑、删除、恢复、清空或批量清理入口。

#### Scenario: 审计写入失败
- **WHEN** 业务变更已写入但成功审计追加失败
- **THEN** 整个业务事务回滚，客户端得到内部失败，不留下业务变更或审计残缺

#### Scenario: 失败记录独立事务
- **WHEN** 已认证业务写操作被拒绝并在原事务回滚后
- **THEN** 失败审计使用独立事务追加成功记录之外的一条 success=false 记录；原业务保持回滚

#### Scenario: 失败审计不可用不覆盖原错误
- **WHEN** 失败审计写入本身抛出异常
- **THEN** 客户端仍收到原 400/403/409/500，不收到审计错误或成功；不新增成功记录

#### Scenario: 一次请求一个终态
- **WHEN** 复合写入或嵌套服务在同一请求内产生中间结果
- **THEN** 只追加一条与最终结果一致的审计，不重复写成功和失败

#### Scenario: 审计不可编辑
- **WHEN** 检查系统日志的接口与业务入口
- **THEN** 只有只读查询，没有修改、删除、恢复或清空动作

### Requirement: 动作覆盖现有业务写接口
审计动作 SHALL 按实际写接口覆盖：个人资料与本人密码、人员生命周期与密码重置、部门/团队及其成员关系、目标与目标首页配置、任务创建/编辑/审核/重提/申请验收/验收/交接申请/交接审核/关联人替换/个人十大任务顺序、日志创建/更新/历史补写、标签定义、任务或日志的标签关系、评论发表。成功与失败 SHALL 共用同一固定动作码；一次请求 SHALL 恰好产生一条对应动作；任务与日志等复合写入 SHALL NOT 拆成重复事件。每个动作 SHALL 声明可解释的详情白名单，详情由统一构造入口生成。交接申请与审核分别使用 TASK_HANDOVER_REQUEST、TASK_HANDOVER_REVIEW，目标为 TASK；白名单仅含申请标识、原/目标负责人、决定及有界安全摘要，保留真实操作者。人工交接不能记为 TASK_RESPONSIBLE_SUCCESSION。

#### Scenario: 人工交接动作准确留痕
- **WHEN** 当前负责人提交交接，或审核人接受/驳回，或请求因权限、候选校验、并发冲突失败，或重复提交同一请求
- **THEN** 每次真实请求恰好有一条对应 TASK_HANDOVER_REQUEST 或 TASK_HANDOVER_REVIEW 审计，目标 TASK 和真实操作者准确；成功时申请及决定可追溯，失败时记录错误原因及实际已知信息，不补造尚未生成的申请或决定；人工交接不记为系统顺延，不重复记录一次请求，不保存正文或完整人员名单

#### Scenario: 个人与组织写入
- **WHEN** 用户修改本人资料、管理员重置密码、新增或移除部门成员、调整团队成员、修改部门或团队
- **THEN** 分别记录个人/用户、部门成员、团队成员、部门、团队动作；成员动作带目标组织与关联用户 id，并按白名单带可用详情

#### Scenario: 任务与个人偏好写入
- **WHEN** 用户创建、编辑、审核、重提任务、申请验收或执行验收，替换关联人，或保存个人十大任务顺序
- **THEN** 分别记录固定任务动作或顺序动作，目标任务/用户准确，详情只保存有界标题/状态/计数/摘要，不保存完整名单或正文

#### Scenario: 日志写入
- **WHEN** 用户成功创建或更新今天日志，或成功补写 D-1/D-2 缺失日志
- **THEN** 记录 JOURNAL_CREATE、JOURNAL_UPDATE 或 JOURNAL_BACKFILL，目标为该日志；详情带业务日与有界内容摘要；初始标签不额外拆成多条事件

#### Scenario: 标签与评论写入
- **WHEN** 创始人创建、改名或删除标签；用户给任务/日志增删标签；用户发表评论
- **THEN** 记录标签、标签关系或评论创建动作，目标为标签、任务/日志或评论，并按需带关联标签或资源 id；详情只保存有界名称/摘要

#### Scenario: 权限拒绝、校验、冲突与服务错误均产生失败动作
- **WHEN** 已认证用户对人员、组织、目标、任务、日志、标签或评论写接口分别触发 403、400、409 或 500
- **THEN** 每次失败按其固定动作码追加一条失败记录，带对应稳定错误族与可用详情，不写成功记录

### Requirement: 系统日志查询仅管理员可读并稳定分页
系统 SHALL 提供 `GET /api/audit-logs`，只允许管理员 `mng:view:audt`。接口 SHALL 接受可选业务日期 `start`/`end`、操作者姓名关键词 `actorKeyword`、动作码 `action`、目标类型 `targetType`、结果 `success`（可选布尔，不提供重复的 `onlyFailed`）、`page`（默认 0）与 `size`（默认 20，1–100）；日期须成对提供，缺省为当前业务日及此前六个业务日，范围最多 31 个业务日。数据、`total` 和 `last` SHALL 使用同一筛选集合，按发生时刻倒序、id 倒序稳定排序。响应 SHALL 包含稳定记录 id、结果、失败码/安全原因、操作前后快照及各自截断标志。只给日期一端、日期逆序、未知动作/目标类型 SHALL 返回 `VALIDATION_FAILED`；无权限 SHALL 返回 `FORBIDDEN`，且不泄露记录数量。

#### Scenario: 管理员按条件查询
- **WHEN** 管理员按日期、操作者关键词、动作、目标类型和结果查询
- **THEN** 只返回同时满足条件的记录，返回 `items/page/size/total/last`，每条带稳定 id、结果与结构化详情，翻页不重不漏

#### Scenario: 按结果筛选
- **WHEN** 管理员分别选择全部、成功或失败结果并查询
- **THEN** `success` 缺省返回全部，`success=true` 只返回成功，`success=false` 只返回失败；不出现重复的 onlyFailed 语义

#### Scenario: 响应包含稳定记录 id 与结果
- **WHEN** 管理员读取一页同时含成功和失败的记录
- **THEN** 每条带稳定 `id`、`success`、操作前快照 `beforeJson` 和 `beforeTruncated`；有操作后状态时带 `afterJson` 和 `afterTruncated`，失败记录的 `afterJson` 为空并带 `errorCode`/`errorReason`；成功记录失败字段为空

#### Scenario: 非管理员查询
- **WHEN** 创始、部门老总、团队长或员工请求系统日志
- **THEN** 返回 `FORBIDDEN`，响应不含任何记录、总数或目标信息

#### Scenario: 非法日期范围
- **WHEN** 只提供 `start` 或 `end`，或 `start` 晚于 `end`，或范围超过 31 个业务日
- **THEN** 返回 `VALIDATION_FAILED` 并定位日期字段

#### Scenario: 默认范围
- **WHEN** 查询不提供日期
- **THEN** 使用当前业务日及此前六个业务日作为闭区间

### Requirement: 系统日志内容包含结构化详情且保持安全
系统日志 SHALL 由统一审计入口按逐动作白名单分别构造操作前后快照，包含可安全保存的业务字段与有界摘要，使管理员能理解本次改动；SHALL NOT 保存原始请求/响应、堆栈或任意自由文本元数据。创建前状态为空对象；失败记录的操作后快照为空；成功但没有可观察新状态的触发式操作的操作后快照也为空。每个字符串值、快照条目数和整体体积 SHALL 有上限；操作前后发生截断时 SHALL 分别明确标记。系统 SHALL NOT 保存密码、初始密码、token、会话凭据、身份证号、电话号码、日志/评论全文或超长正文；不得以屏蔽全部业务字段使快照成为空壳。快照 SHALL 使用写入路径已确定的值或简短摘要，SHALL NOT 为补齐快照额外泛查目标名称或对象。

#### Scenario: 查询响应字段
- **WHEN** 管理员读取任一系统日志条目
- **THEN** 得到 id、时刻、操作者 id/姓名/职位、动作、目标类型/id、按需关联、success、失败时 errorCode/errorReason、操作前后快照与各自截断标志；不含被禁止字段

#### Scenario: 结构化详情包含有意义的改动内容
- **WHEN** 管理员展开一次任务更新、人员资料更新或日志补写记录
- **THEN** 快照显示动作目标及该动作白名单内的操作前后字段或内容摘要，不是仅重复动作码与目标 id

#### Scenario: 详情截断
- **WHEN** 某动作的详情超过单值、条目或体积上限
- **THEN** 服务端按上限截断并分别设置对应快照的截断标志，不静默丢弃；仍不保存完整长正文

#### Scenario: 不保存原始载荷与敏感字段
- **WHEN** 业务请求携带密码、token、身份证号、电话、日志/评论全文或任意原始表单内容并成功或失败提交
- **THEN** 审计表、详情和查询响应均不保存这些值，也不通过错误或日志接口回显

#### Scenario: 失败原因安全
- **WHEN** 失败审计记录 403、400、409 或 500
- **THEN** errorCode/errorReason 使用稳定安全码与文案，不含 SQL、堆栈、凭据或内部异常原文

#### Scenario: 运维输出不替代审计
- **WHEN** 服务端向 stdout 输出运行排障信息
- **THEN** 该输出不被当作系统日志来源，查询仍以数据库追加记录为准，不读取 stdout

### Requirement: 系统日志提供最近52周按业务日聚合统计
系统 SHALL 提供 `GET /api/audit-logs/stats`，仅管理员 `mng:view:audt`。统计窗口 SHALL 为当前业务日所在周的周一往前 51 周至本周末周日，共 364 个业务日，含本周；SHALL NOT 受列表日期/操作者/动作/目标/结果/页码/页大小影响。服务 SHALL 在数据库按业务日聚合成功/失败计数，总量由分日计数求和，同源；返回 `windowStart`、`windowEnd`、`asOf`、`total`、`succeeded`、`failed`、`days`（364 条，日期升序，含 `date/success/failed/total/future`）。空日归零，未来日期标 `future` 且不计数；窗口外不计。UTC `occurred_at` 按 `BusinessTime` 固定偏移映射业务日。无记录返回全零而非错误；查询失败/无权限如实返回，不静默空统计。

#### Scenario: 最近52周窗口含本周
- **WHEN** 业务日为 2026-10-28 查询统计
- **THEN** 窗口为 2025-11-03 至 2026-11-01，共 364 个业务日，含本周；未来日期 future=true 且计数为 0

#### Scenario: 按业务日聚合跨UTC日界
- **WHEN** 记录 occurred_at 为 2026-08-16T16:30:00Z（业务时区 +08:00）
- **THEN** 计入 2026-08-17 的业务日桶，不计入 2026-08-16；成功/失败分别计数

#### Scenario: 空日归零且总量同源
- **WHEN** 窗口内只有部分日期有记录
- **THEN** days 仍为 364 条升序，空日 success/failed/total 均为 0；total/succeeded/failed 由 days 求和，等于分日合计，不另做总数查询

#### Scenario: 窗口边界半开
- **WHEN** 记录发生在 windowStart 业务日 00:00 与 windowEnd+1 业务日 00:00
- **THEN** 前者计入、后者不计入；窗口外记录不进入 days 或 total

#### Scenario: 列表筛选不改变统计范围
- **WHEN** 列表请求带日期、操作者、动作、目标类型、结果、页码或页大小
- **THEN** stats 仍固定最近52周全量窗口，不受这些参数影响；墙总量与列表当前筛选总数分别标注，不混时段

#### Scenario: 非管理员查询统计
- **WHEN** 创始、部门老总、团队长或员工请求 stats
- **THEN** 返回 `FORBIDDEN`，不返回 days、total 或任何统计

#### Scenario: 统计查询失败不冒充空
- **WHEN** 数据库聚合或查询失败
- **THEN** 返回稳定内部失败，不返回全零 200；不读 stdout，不把失败伪装成空墙

### Requirement: 前后快照必须反映真实业务状态
系统 SHALL 仅在授权并读取真实旧状态后记录失败操作的 before 快照，不得将请求中的尝试值作为旧状态；未知或无权读取时 SHALL 使用空对象，不得为审计额外读取无权数据。幂等成员加入 SHALL 在现有用户和组织锁内读取有效关系并记录真实 selected。历史审计升级 SHALL 保留记录级与条目级截断事实。

#### Scenario: 标签改名冲突
- **WHEN** 将已有标签 old 改为已占用名称 other 而失败
- **THEN** 业务回滚且 before.name 为 old，不是 other；未获授权的编辑 before 为空

#### Scenario: 人员归属分配与业务关联恢复
- **WHEN** 为人员首次分配组织、重复分配到同一组织或移至另一组织，或恢复已停用的任务关联
- **THEN** 组织命令记录用户单值归属的真实前后标识（首次为空→目标，重复为目标→目标，移动为源→目标）；任务关联恢复记录 false→true；不恢复已退役的人员归属关系行，并发重试在既有锁下读取实际旧状态

#### Scenario: 历史截断详情升级
- **WHEN** 旧审计的 details_truncated 为真或任一条目 truncated 为真
- **THEN** V44 转换后的 after_truncated 为真；完整记录保持假且原 key/value 保留

### Requirement: 客户批量导入一次终态审计

系统 SHALL 为客户 Excel 导入使用固定动作码 `CUSTOMER_IMPORT`，目标类型为 `CUSTOMER`，批量目标无单一客户时 targetId SHALL 为空，动作定义 MUST 标记 targetRequired=false。V66 MUST 删除并重建 `ck_business_audit_target_present`，只额外放行 `action_code='CUSTOMER_IMPORT' AND target_type='CUSTOMER' AND target_id IS NULL AND success=TRUE`；其它非 GOAL_HOME 的成功空 target MUST 继续拒绝。一次请求 MUST 只追加一条终态审计，不得按客户拆成多条；成功与业务同事务，失败在原事务回滚后独立追加。详情只含 created/updated/skipped 计数和 Excel 行号范围等有界摘要，不含姓名、联系方式、地址、完整草稿或自由文本。管理端 Web 展示中文标签“客户批量导入”；历史会员动作标签只读保留。

#### Scenario: 成功导入一条审计

- **WHEN** 一次 CUSTOMER_IMPORT 成功创建、更新和跳过多个客户
- **THEN** 只新增一条成功审计，targetType=CUSTOMER、targetId 为空，详情含 created/updated/skipped 有界计数；不按客户拆成多条；数据库 CHECK 放行

#### Scenario: 其它成功空目标仍拒绝

- **WHEN** 非 CUSTOMER_IMPORT 的成功审计写入 CUSTOMER 空 targetId，或其它非 GOAL_HOME 成功空 target
- **THEN** CHECK/审计入口拒绝，不因批量例外放宽其它动作

#### Scenario: 失败导入独立留痕

- **WHEN** 导入因字段、歧义、预览变化或数据库失败整体回滚
- **THEN** 业务无部分写入；失败审计在原业务回滚后独立追加一条，安全错误码不被审计错误覆盖

### Requirement: 客户对接审核动作审计

系统 SHALL 为创始人显式审核员工新增的待审记录使用固定动作码 `CUSTOMER_LIAISON_REVIEW`，目标类型 `CUSTOMER`、目标 id 为客户 id。成功审计与业务同事务，失败在原事务回滚后独立追加；一次成功请求恰好一条成功审计，每个失败请求各一条 success=false。详情白名单仅保存 `liaisonId`、`decision`、`reviewerUserId`；MUST NOT 保存正文、`contentSummary`、作者、`reviewComment` 或自由文本，也 MUST NOT 复用 `AuditSnapshots.liaison`。路径客户与记录不匹配按不存在处理，不写审核审计。非创始人被拒按既有失败审计处理。创始人免审查与创建属于同一请求，MUST NOT 追加 `CUSTOMER_LIAISON_REVIEW`，只追加一条 `CUSTOMER_LIAISON_CREATE`，其 after 含 `status`、`reviewerUserId`、`reviewedAt`。

#### Scenario: 成功一次一条终态审计

- **WHEN** 创始人接受或驳回一条待审对接记录
- **THEN** 只新增一条 `CUSTOMER_LIAISON_REVIEW` 成功审计，targetType=CUSTOMER、targetId 为客户 id，详情键仅为 `liaisonId`、`decision`、`reviewerUserId`，不含正文、`contentSummary`、作者姓名、`authorUserId`、`reviewComment` 或自由文本；不按通知或记录拆多条

#### Scenario: 创始人免审查随创建一次留痕

- **WHEN** 创始人新增一条对接记录并由本人在同一请求内完成免审查
- **THEN** 只新增一条 `CUSTOMER_LIAISON_CREATE` 成功审计，after 快照含 `status=APPROVED`、`reviewerUserId=作者` 与非空 `reviewedAt`；不新增 `CUSTOMER_LIAISON_REVIEW`，不因创建与免审查拆成两条审计

#### Scenario: 每个失败请求各留痕

- **WHEN** 非创始人审核被拒，或审核因记录已处理/并发冲突失败，且多个失败请求先后到达
- **THEN** 业务均不写入，每个失败请求在原事务回滚后各独立追加一条 success=false 记录，安全错误码不被审计错误覆盖；不写成功记录，也不因已有失败审计合并或省略后续失败审计

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| 操作审计 | Epic | [71302830 操作审计与系统日志](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302830) | 系统日志记录成功与失败的业务写入、成功同事务、失败回滚后独立事务、动作覆盖现有业务写接口、系统日志查询仅管理员可读并稳定分页、系统日志内容包含结构化详情且保持安全、系统日志提供最近52周按业务日聚合统计、前后快照必须反映真实业务状态 |
| 操作审计 | Feature | [71302831 操作审计记录与查询](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302831) | 系统日志记录成功与失败的业务写入、成功同事务、失败回滚后独立事务、动作覆盖现有业务写接口、系统日志查询仅管理员可读并稳定分页、系统日志内容包含结构化详情且保持安全、系统日志提供最近52周按业务日聚合统计、前后快照必须反映真实业务状态 |
| 操作审计 | Story | [71302832 审计记录、事务与真实快照](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302832) | 系统日志记录成功与失败的业务写入、成功同事务、失败回滚后独立事务、动作覆盖现有业务写接口、前后快照必须反映真实业务状态 |
| 操作审计 | Story | [71302833 审计日志安全查询与详情](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302833) | 系统日志查询仅管理员可读并稳定分页、系统日志内容包含结构化详情且保持安全 |
| 操作审计 | Story | [71302834 审计结果业务日统计与热力图](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71302834) | 系统日志提供最近52周按业务日聚合统计 |
