# Design

## D1 认证不在本分支，权限矩阵按 dev 已就位的实现接线

本分支负责 `backend--user` 与 `backend--ai-report`。登录/凭据/会话/频控归认证模块，本分支不实现，也不提供任何「开发期身份」开关。

权限判定已经由 `backend--role-permission` 在 dev 落地（`V2__role_permissions.sql`、`PermissionService`、`PermissionEvaluator`）。本分支**不再自建空壳接口**，改为直接接这套实现：

- 身份：控制器从 `Authorization` 取凭据，交给 `PermissionService.currentActor(token)`；`CurrentActorPort` 未接线时一律 401，静默放行不可能发生。
- 授权：`PermissionService.require(actor, operation, resource, facts)` 按「职位 × 资源 × 操作」查矩阵，资源事实由调用模块提供。
- 用户模块反向提供 `UserFactsPort` 的真实实现（`UserFactsAdapter`）：把 `app_user` 的职位名与矩阵行名对应起来，供 `allowed`、`hie` 的下级判定使用。这是本分支唯一需要「跨模块供给」的方向。

此前撤回的空壳（`PrincipalResolver`、`DevPrincipalResolver`、`AccessPolicy`、`DevAccessPolicy`、`AuthInterceptor`、`WebConfig`）与 `ApiException` 一并删除：同一语义只留一套实现，异常统一由 `BusinessException` 承载。

`LogicalRepository`（只读写、不继承 `CrudRepository`）仍然保留：它是 `standard--backend-data-access` 的全系统约束，不属于任何单一模块。

## D2 口令散列的唯一入口放在 `UserRepository`

规格把入口定在仓储层（「人员建立、本人改密与管理员重置等全部密码写入路径 SHALL 经同一仓储入口完成散列转换与持久化…服务层 SHALL 调用该仓储入口，不自行先行散列」）。故：

- `UserRepository` 用**接口默认方法**提供 `saveWithPassword(user, rawPassword)`、`passwordMatches(user, rawPassword)`、`passwordNeedsUpgrade(user)`，散列转换只在这一个文件里发生。
- 服务层永远传**明文**过去，从不先行散列，因此不会出现双重散列。
- 算法取 BCrypt（工作因子 12），参数随散列存储。登录已移出本分支，故「登录成功后按新参数重散列」这一步当前没有调用者，`passwordNeedsUpgrade` 留给认证模块使用。

## D3 报告生成由日志端口触发，过时结果靠「提交前核验当前原文」挡掉

- 日志模块保存原文成功后经 `JournalReportPort` 投递后台任务：原文事务已经提交，HTTP 不等待模型；保存响应用 `JournalSaveResult.generation.accepted/state` 区分投递与生成。队列拒绝或任务异常记 `FAILED`，不回滚原文；后台失败由报告读取的 `lastAttempt` 呈现。该调用是软件触发，不存在人为发布者、审核人、发布按钮或持久化 publisher 字段；报告由 AI 生成，不把自动生成表述为发布动作。
- 后台任务由进程内有界执行器执行（单线程、固定容量队列）；队列拒绝在投递处记录 `FAILED`，任务异常在任务内收口，二者都不向已完成的 HTTP 请求抛错。不引入持久化队列、失败审计或推送。
- 「提交报告前核验该输入仍是当前日志原文」被压进**一条 SQL**（`AIReportRepository.writeIfSourceCurrent`）：`INSERT ... SELECT ... WHERE journal.content = cast(:原文 as binary) ON DUPLICATE KEY UPDATE`。核验与写入同时发生，中间没有窗口；影响 0 行即过时，返回 `STATE_CONFLICT`，既有报告保持不动。报告模块按日志 ID 窄读 `journal` 只为这条核验语句；这是已确认的架构例外，只允许按日志 ID 核验原文与按本人当日取当前已保存有效原文用于重试，不扩为通用跨模块存取，也不新增端口或拆开 CAS 原子性。
- 比较必须是**逐字节**的：库的排序规则是 `utf8mb4_unicode_ci`，直接用 `=` 会忽略大小写、重音与尾随空格 —— 那样「只改了大小写」的旧结果会被当成当前原文写回去。`CAST(... AS BINARY)` 之后这三种改动都算新原文。
- 这条判据同时解决两种情形：**较早分析晚到**（旧原文已被改写，旧结果写不进）与**并发/跨实例**（不依赖进程内锁或时钟）。此前用进程内锁串行化，既不能跨实例，锁对象的回收还会让第三个请求绕过临界区 —— 已随本次改造删除。
- 「本次生成成功」的记录挂在**事务完成之后**（`TransactionSynchronization#afterCompletion`）：写库成功不等于提交成功，提交阶段回滚时读取不能把「没生成」说成「已生成」；提交失败记 `FAILED`。写入或事务本身抛错时也记一次 `FAILED` 并按 `INTERNAL_ERROR` 上抛。
- `ai_report` 的 `source_digest` 列存被分析原文的 SHA-256，回答「这份报告由哪一版原文生成」。日志表没有版本列，内容摘要同样能回答这个问题，且比较不依赖时钟。
- 输入为空（被分析用户在报告日期没有已保存原文）时**不调用模型**，只记一次「无原文」的尝试并如实呈现缺席。

## D4 生成失败与缺席的区分用进程内尝试记录

规格要求读取时能区分「本次生成失败」与「存在既有报告」，而 `ai_report` 只存成功结果。故：

- `ReportAttemptLog` 记录每个「持有者 + 日期」最近一次生成尝试的结果（`IN_PROGRESS` / `SUCCEEDED` / `FAILED` + 原因 / `NO_CONTENT`）。
- 每次投递分配进程内 ticket；`generate(journal, ticket)` 不再 begin，完成/失败/事务回调/队列拒绝/运行异常都只对仍为最新的 ticket 生效。旧任务晚到不能把新任务的 `IN_PROGRESS` 改成失败/成功，也不能抹掉较新的失败；ticket 只存在进程内。
- 读取响应同时给出「报告（可能为空）」与「最近一次尝试」，从而不把旧报告标成本次结果。
- 放进程内的代价：重启后丢失「上一次失败」这一条。该限制已确认接受：重启后允许丢失，读取退化为「有报告 / 无报告」，不为失败建立持久化审计，也不新增失败表或列。

## D5 外部模型调用只有一条路径，且不降级

- 端点形态是 OpenAI 兼容的 `chat/completions`，用 JDK 自带 `HttpClient` 发一次 POST。不引响应式栈。
- **首次生成与已有内容修订分成两种受控输出**：该持有者该日期尚无报告内容时，要求模型一次返回完整三字段 JSON；已有报告内容时，只提供 `revise_report` 一个工具，模型只提交需要修改的字段，省略字段保留。服务端合并后按同一套三字段判据全量校验，再以整份 JSON 写入。
- 修订只接受一个工具调用；多个工具、其它工具、空白参数、未知字段、`null`、空串、纯空白或非字符串均判不合格；空对象 `{}` 允许，表示无需修改、保留三字段。不做工具循环、不做多轮自主编排。服务端不把修订参数当差异补丁，提交字段的值就是完整的新字段文本。
- 只取首次生成的 `choices[0].message.content`，**不取** `reasoning_content`（思维链不是规格要的输出）；修订只取唯一工具调用的 `function.arguments`。内容为空时按上游失败抛错并带上 `finish_reason`（推理模型会把思维链计入 `max_tokens`）。
- 未配置端点 / 密钥 / 模型时直接抛 `AI_UPSTREAM_FAILED`。**没有**「关闭 AI」「用模拟数据」一类的开关 —— 那种开关等于把旁路写进配置约定。启动时对三项配置做自检：缺失只告警并在健康检查中列出缺项，不阻止服务启动，也不设默认模型。
- **每次调用、同一套校验**：输出不合格即本次生成失败，不修补内容、不用旧报告顶替；规格允许至多一次判据不变的重采样，重采样仍不改变判据，也不变成工具循环。

## D6 接口形状与契约

- 控制器只做请求接入与响应组装：从 `Authorization` 取凭据交给 `PermissionService`，不设拦截器；越权判定在服务层经 `PermissionService`，事务边界在服务层方法上；仓储只做数据访问。
- 表实体放 `schema/`，接口请求与响应形状放 `requests/`，读写形状分离：列表返回分页摘要（含分页结束判据），详情返回该场景的详细字段。分页形状与 dev 的 `PageResult` 统一（`items/page/size/total/last`），本分支不再另立一套。
- 契约由控制器代码派生，刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 两份快照并重生成 Dart 客户端。合并 dev 后契约是**全量**导出：他人的路径与本次改动同时出现在快照里。

## D7 受限重试只重跑自动生成链路

- `POST /api/ai/reports/retry` 没有请求体、路径参数或查询参数；持有者来自已认证本人，日期来自服务端东八区业务当天，客户端不能改目标。
- 资格由进程内 `ReportAttemptLog` 的最新状态派生：只有真实 `FAILED` 才可重试；`SUCCEEDED`、`NO_CONTENT`、`IN_PROGRESS`、无记录（含重启后丢失）都不可重试。`canRetry` 只读返回，并额外要求当前仍有已保存且未停用的日志原文。
- `ReportAttemptLog.beginRetry` 用一次原子 CAS 把 `FAILED` 换成 `IN_PROGRESS`；重复点击或并发请求只有一个能投递任务，其余得到 `STATE_CONFLICT`。重试失败后最新状态是新的 `FAILED`，可再次重试；成功后为 `SUCCEEDED`。
- 重试只原子 claim 资格、读取当前原文并投递后台任务，随后立即返回读取快照（`lastAttempt=IN_PROGRESS`、`canRetry=false`），不在 HTTP 内等待模型。后台任务复用自动生成的 `InsightService.generate`：首次完整 JSON 或已有内容单工具修订；当前已保存原文是唯一输入，原文核验与整份写入仍走既有原子机制，客户端不能借重试写报告字段，也不扩大 `airp.edit`。重试读取本人当日当前原文使用 `CurrentJournalReader` 的窄读，只服务该入口，不扩为通用日志读取。
- 队列拒绝记录 `FAILED` 并返回投递失败；重试失败不回滚日志原文，旧报告保持可读；本模块不持久化失败记录，不新增失败表或列，也不提供通用手动生成。
- `ai_report.status` 按全局逻辑删除约定：读取与已有内容修订只取 `ENABLED`；本轮不新增用户删除报告端点，同一人日再次生成成功后把该行置回 `ENABLED`，不产生第二份。

## 未决问题

本设计不补规格。已知限制：失败记录仅在进程内，重启后允许丢失（Q80 已确认接受）；用户资料不含部门团队仍登记到仓库根 `QUESTIONS.md`；认证与权限的归属已随 dev 的实现落地，不再是缺口。报告核验与重试的日志窄读已确认为架构例外，不是未决产品需求。
