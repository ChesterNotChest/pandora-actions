## Context

当前首页通过 `PendingReviewApiProbe` 读取授权待审核/待关闭任务的 total，`FieldShell.openTaskReviews` 直接打开带状态筛选的 `TaskOverviewPage`。没有通知实体、收件关系、通知 API 或已读持久化。`TaskService` 的创建、编辑、重提、review、terminate 为事务入口，审核及关闭已按任务行锁和状态冲突约束；`TaskPermission.canReview` 与组织下级事实已可用于请求收件判定。

本变更以当前本地 `7bc32666` 为设计基线，`origin/dev` 为 `a345a102`，本地领先一个已推送的权限修正提交；不在规划阶段合并、改代码或追加到既有 PR。已确认的业务决策以六份 delta spec 为合同；正式主规格保留原样，实施完成再同步。

## Goals / Non-Goals

**Goals**

- 一份事件、多人收件；列表归属只依赖关系，不用实时查询的任务集合假装通知。
- 业务转换、请求结案和投递一起提交；所有业务入口均可正确驱动通知。
- 独立表达是否读过、该请求是否已被别人处理、当前是否仍可查看/处理目标。
- 复用原任务详情与处理接口，绑定轮次，避免旧通知误操作新一轮申请。

**Non-Goals**

- 只实施六类任务事件；不实现日志/评论/关联变更通知、邮件、系统推送、WebSocket 或定时轮询。
- 不增加通知删除、清空、批量标读、用户自定义订阅或通知偏好设置。
- 不改任务审核层级、组织范围、创建/重审资格、状态机和五个底部入口；不回填旧请求。
- 本轮只设计，不执行迁移、实现、业务测试、截图或提交。

## Decisions

### 1. 两张通知表分离共享事件和个人状态

采用 `notification` 与 `notification_user`。不为每个收件人复制事件正文或处理结果，否则多人结案容易漂移。沿用当前项目的数值标识、UTC 毫秒时间和 Flyway；事件类型采用 Java ENUM 与数据库可校验的稳定字符串取值。本次扩展后 target_type 仅接受 TASK/JOURNAL；JOURNAL 仅承载日志评论。

`notification` 拟定字段：

| 字段 | 含义及约束 |
| --- | --- |
| id | 通知标识，主键 |
| event_type | 六类枚举之一 |
| target_id / target_type | 目标任务标识及 TASK；是业务关联，不作为通知读取授权 |
| occurred_at | 事件发生 UTC 时间，对应需求中的 time；不因阅读或结案重写 |
| actor_id / actor_name_snapshot | 发起本次事件者及当时显示名；事件操作者不等于所有收件人 |
| title / body_summary / target_name_snapshot | 有界长度的事件文案与目标名称快照，不复制完整任务正文；展示仍须当前目标权限 |
| task_revision | 此任务通知相关转换的单调序号，参与事件唯一键 |
| request_notification_id | 结果指向对应请求通知；请求自身为空，旧任务无历史请求时结果允许为空 |
| resolution_state | 请求 OPEN / APPROVED / REJECTED / SUPERSEDED；结果告知 NOT_REQUIRED |
| processed_by / processor_name_snapshot | 实际处理人及当时显示名；从业务身份取得，不接收前端伪造值 |
| processed_at / resolution_reason | 实际处理时间及结果/失效原因；SUPERSEDED 不假造人工同意或驳回 |
| created_at | 入库时间，按项目生命周期元数据规则取得 |

`notification_user` 拟定字段：

| 字段 | 含义及约束 |
| --- | --- |
| id | 收件关系标识，主键 |
| notification_id / user_id | 通知和接收用户，联合唯一 |
| delivered_at | 建立关系时刻 |
| read_at | 空为未读，非空为本人第一次成功标读时间 |

索引：通知 `(target_type,target_id,task_revision,event_type)` 唯一；收件关系 `(notification_id,user_id)` 唯一；支持 `(user_id,read_at,notification_id)` 未读统计和 `(user_id,notification_id)` 本人收件查询。默认列表按 `occurred_at DESC,id DESC` 排序，在本人关系谓词上分页/count；不按处理或目标权限过滤后再分页。时间排序字段的查询索引与执行计划在实施时用 MySQL 验证。

任务增加通知相关技术元数据 `notification_revision`（存量默认 0）及可空 `active_request_notification_id`，在任务锁内维护。后者指向最新请求，结案后保留以供关联；不存在指针的存量待审核任务可正常处理，不补造旧请求。字段不是新的业务状态，也不改变任务创建时间或既有 DTO 摘要。

### 2. 公共服务函数统一生成收件人

公共能力为服务端业务模块提供，不建立“任意用户向任意人发通知”的 HTTP 发布 API。建议接口边界：

- `publishTaskEvent(eventContext)`：接收经过业务转换确认的目标、类型、revision、操作者和统一事件时间，生成事件与去重后的收件关系，返回事件标识；不能接收外部随意指定的收件人数组。
- `resolveTaskRequest(taskContext, decision, actor)`：在当前任务事务和锁内核验轮次、记录共享处理结果，并发布对应结果；支持从普通任务详情处理，不要求处理人先是旧通知收件人。
- `supersedeTaskRequest(taskContext, reason)`：旧开放请求被新审核替代或现有规则判定不再需要审核时，标失效而非伪造人工审批。
- `resolveRecipients(eventContext)`：内部集中入口。请求枚举当前在职的合法审核人并复核 task.view 和 canReview；结果取当前创建者与有效关联人并复核 task.view。多组织并集去重，普通个人资料可见性不参与此判断。

收件集合只在首次发布该事件时求值；唯一键重放返回原事件，不因后来权限变化重新计算。新任负责人不收到旧事件，但仍可从合法普通任务入口处理当前任务。用户“有权限就通知”的确认在这里分为请求处理权与结果相关性，不能退回到所有能看任务的人都收到请求。

### 3. 六类事件和请求轮次

| 事件 | 触发点 | 收件集合 | 处理状态 |
| --- | --- | --- | --- |
| TASK_REVIEW_REQUESTED | 合法创建/重提/关键内容变化实际发起新一轮审核 | 所有当前合法处理人 | OPEN |
| TASK_CLOSE_REQUESTED | 合法申请关闭进入 TO_BE_CLOSED | 所有当前合法处理人 | OPEN |
| TASK_REVIEW_APPROVED | 本轮待审核被接受 | 当前创建者和有效关联人中可见者 | NOT_REQUIRED，引用原请求 |
| TASK_REVIEW_REJECTED | 本轮待审核被驳回 | 同上 | NOT_REQUIRED，引用原请求 |
| TASK_CLOSED | 本轮关闭申请被接受 | 同上 | NOT_REQUIRED，引用原请求 |
| TASK_CLOSE_REJECTED | 本轮关闭申请被驳回 | 同上 | NOT_REQUIRED，引用原请求 |

每次产生通知的真实业务转换，在锁内增加 revision，以该 revision 和事件类型作为幂等键。请求通知标识充当客户端轮次令牌；新一轮必须新建，旧请求不重开，read_at 不复用。拒绝旧轮次时不自动替换为最新令牌重试。仅改关联人、无变化编辑、免审创建、失败操作不产生这六类通知。

结果通知可有自己的未读状态。即使某人阅读过原请求，也不能推定其阅读过后来发来的处理结果；处理人自己同时符合结果收件规则时不特别排除。

### 4. 原子事务与并发边界

沿用 `TaskService` 的业务事务和任务锁，统一顺序为：校验操作者/权限 → 锁任务并重读事实 → 核验状态与可选原请求令牌 → 执行任务转换 → 结案旧请求/发布新事件/写收件关系 → 一起提交。创建时在同一事务得到任务 id 后发布请求，任何通知持久化失败都回滚整次业务转换。

两人同时处理由任务锁和当前状态/轮次条件保证只有一人成功，成功者的身份、结果、事件一起落库；重复或过期请求返回 STATE_CONFLICT，不能写入第二份结果。唯一键冲突在同一事件重放路径被识别；其他数据库失败真实上抛并整体回滚。

不使用提交后临时内存回调发通知，避免进程退出造成任务成功但通知丢失；首版不引入消息队列或异步 outbox。组织并发变化按现有当前事实及事务隔离边界判断，收件与读取/动作都复核；不承诺网络客户端在权限变更时实时收到撤权推送。

### 5. API 设计

响应沿用统一 envelope、错误族及标准分页；身份只取认证上下文，不接受 userId 作为查询他人通知的手段。

| 接口 | 作用 |
| --- | --- |
| GET /api/notifications?page=0&size=20 | 本人通知摘要分页，size 1–100，时间倒序及 id 兜底 |
| GET /api/notifications/unread-count | 本人全部 read_at 为空的关系数，返回实际整数 unreadCount，不做 99 截断 |
| GET /api/notifications/{id} | 本人通知详情及当前目标可见/可处理信息；GET 不标已读 |
| PUT /api/notifications/{id}/read | 显式幂等标本人已读，返回首次 readAt 与权威 unreadCount |
| 既有 POST /api/tasks/{id}/review | 增加可选 requestNotificationId；通知来源必传，旧普通入口仍可省略 |

通知摘要建议包含 `id,eventType,title,summary,occurredAt,readAt,resolutionState,targetAvailability`。详情补充可见目标的 `targetType,targetId,targetName`、处理人/时间/结果、失效原因以及 `canVisitTarget,canProcess,requestNotificationId`；前端仅映射白名单任务路由，不接受任意远程跳转 URL。详情提供事件说明，不直接嵌入完整任务正文，全文仍在任务详情。

没有本人关系的真实通知返回统一 FORBIDDEN，不存在返回 NOT_FOUND，未登录返回 UNAUTHENTICATED；响应不泄露其他收件人名单。无当前目标权时，读取“属于自己的通知”本身仍可成功，目标相关字段服务端置空且给中性文案，不返回之后交给前端隐藏。目标不存在/逻辑删除时也返回本人通知占位并禁用访问。只失去处理权时保持可读，canProcess=false。

`requestNotificationId` 不是授权令牌：审核仍先检查当前目标权限，再校验它确实属于本任务当前开放轮次；错目标、旧轮次或已处理均冲突。通知入口的详情上下文先检查本人收件关系，普通业务入口没有历史通知时继续按原权限处理。

### 6. 已读、处理与当前权限正交

| 个人状态 | 请求状态 | 列表表现 | 是否计入未读 |
| --- | --- | --- | --- |
| 未读 | OPEN | 原色、红点、待处理 | 是 |
| 已读 | OPEN | 原色、无红点、待处理 | 否 |
| 未读 | APPROVED / REJECTED | 灰色、红点、已处理 | 是 |
| 已读 | APPROVED / REJECTED | 灰色、无红点、已处理 | 否 |
| 未读/已读 | SUPERSEDED | 灰色、已失效，红点只跟 read_at | 跟 read_at |
| 未读/已读 | NOT_REQUIRED | 结果通知及结果文本，红点只跟 read_at，不显示待处理 | 跟 read_at |

目标不可见时，上表的敏感标题、正文和处理人替换为中性占位；个人读态与原处理状态仍可保留。未读数只计算关系中的 read_at，不排除被别人处理、已失效或已脱敏的记录。

打开详情：先 GET 成功，再 PUT read；即使是脱敏详情也算用户打开了自己的通知。标读失败保留内容并提示重试，不预减徽标；已读提交使用 `WHERE read_at IS NULL` 保留首次时间，重复请求不重复减数。列表展示、预取和读取失败均不标读。

### 7. 页面与导航

首页增加所有主题一致的顶部通知动作区，至少 48×48 触控区域且避开安全区；四格继续按现有比例占用剩余空间，去掉日志右下旧铃铛占位。铃铛上方的红色徽标 0 隐藏、1–99 原数、100 以上 99+；未知/失败不假装 0，仍可打开列表。

页面链：`/` → `/notifications` → `/notifications/:id` → `/task/:taskId?notificationId=:id`。通知页和任务页都作为根 Navigator 覆盖层，不新增底部入口。通知页眉只提供返回，刷新用下拉；列表标题大于另起一行的简短正文，下方显示时间，红点表示未读，灰色文字和“已处理/已失效”表达共享状态。

通知详情下方一个“前往处理”或“查看任务”按钮；真正同意/驳回复用任务详情操作区。任务详情从通知进入时加简洁的该轮请求状态区；已处理可见处理人和时间，历史轮次不显示新轮次审核按钮。普通任务详情的现有操作不被通知来源限制误伤。

任务返回原通知并刷新，再回列表原位置，最后回首页更新未读。深链没有历史栈时回通知列表/首页，不凭不存在的原栈跳转。账户退出/失效/切换立即清空通知页和计数，并以请求世代隔离旧响应。

未读更新采用进入可见首页、前台恢复、手动刷新、详情成功标读及处理返回时刷新；不新增周期轮询。别人操作的变化在下一次读取体现；若操作提交遇冲突，立即重读显示真实处理人，而非假定本次成功。

### 8. 旧合同替换与验证分阶段

旧首页“首页独立待审核入口”整条移除，替换成新通知入口；同步修改 SVG-2 规则中的右下位置及资格探针引用。`TaskOverviewPage` 仍保留普通任务浏览能力，不冒充通知列表。新增任务详情的通知来源 delta，避免把上下文校验遗漏为仅有服务端设计。

实施先完成实体、服务端事务接入和必要 API 契约，再生成客户端接线页面；实际 Flutter 页面截图交用户审阅，随后按授权完成正式测试。测试任务预先覆盖边界，截图不能证明数据库权限或并发正确，SQLite 不能替代 MySQL 并发和方言验证。用户现已授权扩展规格与实现，本轮明确不执行测试；不提交、不推送、不归档。

## Risks / Trade-offs

- [请求可能有很多处理人] → 先按有效角色/组织缩小候选，再由现有统一权限判定复核，批量写关系；用真实 MySQL 检查索引、分页和查询数，不能为了性能漏掉有处理权者。
- [通知强一致写入使任务事务更长] → 同事务只做数据库写入和有界文案，无网络发送或模型调用；保留原子性优先，不静默降级为“业务成功、通知丢失”。
- [旧通知标题或处理人泄露目标] → 服务端 DTO 脱敏并清理前端旧缓存；查询本人通知与查询目标是两层授权，个人资料完全可见也不等于任务正文可见。
- [多端、多人处理期间数字暂时不同] → read_at 持久化、幂等已读及生命周期刷新；不以本地列表长度作总数，不承诺首版实时推送。
- [既有首页铃铛测试固化旧导航] → 更新受影响断言并保留四格、错误态、会话、普通总表和详情返回覆盖，不能删除有效测试来获得通过。

## Migration Plan

1. 新增两张通知表、唯一键/索引及任务通知技术列；不改动历史任务状态、角色权限和已有业务数据，不扫描存量数据补发请求。
2. 服务端先上线通知 API、公共发布能力与任务接入；无关系的用户初始列表为空，已有待处理任务仍能从普通业务入口处理。
3. 按仓库脚本生成 API 客户端，发布新首页及通知页面，去掉首页旧资格探针接线；旧任务详情未传轮次仍按原业务入口工作。
4. 确认真实数据场景下并发处理、事务回滚、撤权脱敏及读态后交付。回退时先回退前端入口，再回退服务端通知调用；保留已产生的通知与关系，不通过删除生产历史表回滚。

## 2026-11-03 已确认的第二批事件（扩展并取代前文首版范围限制）

新增 TASK_COMMENT_CREATED、JOURNAL_COMMENT_CREATED、TASK_ASSIGNED、TASK_CONTENT_UPDATED，均 NOT_REQUIRED/canProcess=false，仅已读，无共享处理动作。此前“评论/日志/关联变更不在首版”等文字是首版历史范围；本节与对应 delta 为当前扩展的权威范围。日志创建/正文变更、移除关联、评论回复/@/附件仍不做。

| 事件 | 候选收件人（去重，排除操作者；最终在职且当前可查看） | 事件键/目标 |
| --- | --- | --- |
| 任务评论 | 创建者 + 当前有效关联人 + 本任务有效评论作者 | TASK / taskId / commentId / eventType |
| 日志评论 | 日志创建者 + 本日志有效评论作者 | JOURNAL / journalId / commentId / eventType |
| 新增关联 | 创建时初始关联或替换后相对锁内旧名单新增者 | TASK / taskId / 新 revision / eventType |
| 关键内容变更 | 创建者 + 保存后有效关联人 | TASK / taskId / 新 revision / eventType |

评论摘要限制为 160 个 Unicode 码点，不复制百万字正文；完整评论留在原评论区。新增 comment_id 可空列及索引；保留原 V39，通过新增 V40 扩展 enum CHECK/目标 CHECK 与 comment_id，避免改写已应用迁移。通知通用工厂支持类型、目标名、revision 和 commentId；公共服务复核目标当前可见性。任务评论不递增任务业务通知 revision，不改请求指针；关联/内容变化递增技术 revision 但不替代请求。

CommentService 在目标锁内保存评论后发布，获取匹配目标的去重有效作者。TaskService.create 在初始关联保存后发布新增关联；TaskUserService.replaceAssignees 在原有锁序和任务锁内比较有效名单再发布新增关联。TaskService.edit/resubmit 对规范化后的关键字段比较后发布内容变更；重审同时发布独立请求。公共发布不接受客户端收件人，不重复补发。

DTO detail 增加可空 commentId；既有 targetType/targetId 决定白名单路由。任务通知来源复核 targetType=TASK；日志来源在既有只读全文外加通知上下文门，校验 JOURNAL/id/commentId，并复用现有正文、标签、评论组件。评论区允许按页定位 commentId，提供明确的该评论标记；返回链保留通知。查看型不显示处理状态，原任务详情的当前审核角色不用于该来源升级权限。

用户已明确“依旧不需要测试”：不运行 Maven/Flutter 测试或用测试命令做截图。采用独立本地 Flutter Web 预览入口、真实组件/适配器/路由和样例 HTTP，浏览器截屏。预览代码只留 outputs，不进入生产。允许构建、analyze、规格校验与差异检查；根目录 NOTIFICATION_UI_REVIEW.md 内嵌所有首版与扩展界面截图并列出未验证项。

## dev 合并衔接（2026-11-03）

保留 dev 的 reviewEligible 投影、TaskReviewReopener 重审入口与任务/用户/关联锁序。任务关键内容、关联人或标签实际令进行中任务重新待审核时，由同一重审入口发布新请求；无变化、已待审核或免审不创建新轮次。仅关联人和标签变更不发送 TASK_CONTENT_UPDATED；测试夹具使用统一 manage/subordinate 组织事实，不以角色高低替代真实下级范围。

## 2026-11-03 PR 接收规则审查与并发已读修复

接收规则不保存第二套审核角色、职位高低或组织上下级判断。审核候选通过 UserFactsPort.idsWithRoles(EnumSet.allOf(Role.class)) 取得当前用户全集，再调用 TaskPermission.canReview / canView；角色是否有审核资格完全由权限模块决定。结果与内容更新共用 related(task)，仅从 TaskUserRepository 的有效关系方法取事实；评论参与者继续使用 CommentRepository.participantIds 的目标类型/id/有效过滤。四类查看型仍排除操作者，结果通知保持原规则，不扩大广播。

查看型/结果投递及历史脱敏统一调用 TargetAccess.canView。该无异常读投影沿用 TaskPermission.canView 与 JournalAccess.can、当前创建人事实及目标有效性；通知服务不再拼装日志权限规则。当前在职事实仍由 UserFactsPort.findFresh 提供，不在通知中判断职位或部门。

远程 CI 的并发标读失败源于 MySQL REPEATABLE READ：竞争失败的 UPDATE 未改变行，之后普通 SELECT 可能仍使用首次关系查询建立的未读快照。仅把显式标读事务设为 READ_COMMITTED，继续调用既有 NotificationUserRepository.markRead 的 read_at IS NULL 原子更新及 clearAutomatically，保证后续读取首次时间与未读数能看到赢家提交；不改变全局隔离级别、不覆盖首次时间。用屏障强制竞争者先读关系、另一请求先提交后再更新，验证返回时间、计数及他人独立未读。

## 已确认的收件箱排版与服务端筛选

顶部状态胶囊全部/未读/待处理与类型下拉组合为交集，默认全部，按 occurredAt/id 倒序。filter=ALL|UNREAD|PENDING，category=ALL|REVIEW|COMMENT|UPDATE；旧参数缺省不变。REVIEW 包含原六类审核/关闭事件，COMMENT 为任务/日志评论，UPDATE 为新增关联和内容变更。待处理必须为当前开放请求、对应任务当前指针/状态且查看者当前有审核及查看权；复用 TaskPermission 提供的可审核创建者集合和 viewScope，仓储以事实集合过滤再分页，不在前端或取页后剔除。无当前处理权、已失效或脱敏历史仍在全部/未读中保留，未读数独立且不受筛选影响。

列表采用单一纸面分隔行，左侧类型图标和独立红点，上方小字类别与右侧距今时间，中间较大标题、下方两行摘要与处理状态。小于一分钟刚刚、分钟/小时/天/月/年前显示相对时间；详情继续精确业务时间。顶部筛选固定，窄屏胶囊横向滚动，字号放大不裁剪。筛选切换重置分页及滚动并隔离旧响应；刷新/详情返回保留当前筛选。未读只由后端 read_at 决定；GET 与切换筛选不标读。

本轮先实现并提供真实 Flutter 页面浅深截图审阅，再按用户授权运行正式测试；不自动提交/推送。
