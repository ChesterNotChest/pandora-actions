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

- 日志模块保存原文成功后经 `JournalReportPort` 调用报告模块：原文事务已经提交，报告失败不回滚原文；生成失败的结局由 `JournalSaveResult` 分别反馈。本分支不再自建事件通道，端口是 dev 已定的接缝。
- 「提交报告前核验该输入仍是当前日志原文」被压进**一条 SQL**（`AIReportRepository.writeIfSourceCurrent`）：`INSERT ... SELECT ... WHERE journal.content = cast(:原文 as binary) ON DUPLICATE KEY UPDATE`。核验与写入同时发生，中间没有窗口；影响 0 行即过时，返回 `STATE_CONFLICT`，既有报告保持不动。
- 比较必须是**逐字节**的：库的排序规则是 `utf8mb4_unicode_ci`，直接用 `=` 会忽略大小写、重音与尾随空格 —— 那样「只改了大小写」的旧结果会被当成当前原文写回去。`CAST(... AS BINARY)` 之后这三种改动都算新原文。
- 这条判据同时解决两种情形：**较早分析晚到**（旧原文已被改写，旧结果写不进）与**并发/跨实例**（不依赖进程内锁或时钟）。此前用进程内锁串行化，既不能跨实例，锁对象的回收还会让第三个请求绕过临界区 —— 已随本次改造删除。
- 「本次生成成功」的记录挂在**事务提交之后**（`TransactionSynchronization#afterCommit`）：写库成功不等于提交成功，提交阶段回滚时读取不能把「没生成」说成「已生成」。写入或事务本身抛错时记一次 `FAILED` 并按 `INTERNAL_ERROR` 上抛。
- `ai_report` 的 `source_digest` 列存被分析原文的 SHA-256，回答「这份报告由哪一版原文生成」。日志表没有版本列，内容摘要同样能回答这个问题，且比较不依赖时钟。
- 输入为空（被分析用户在报告日期没有已保存原文）时**不调用模型**，只记一次「无原文」的尝试并如实呈现缺席。

## D4 生成失败与缺席的区分用进程内尝试记录

规格要求读取时能区分「本次生成失败」与「存在既有报告」，而 `ai_report` 只存成功结果。故：

- `ReportAttemptLog` 记录每个「持有者 + 日期」最近一次生成尝试的结果（`SUCCEEDED` / `FAILED` + 原因 / `NO_CONTENT`）。
- 读取响应同时给出「报告（可能为空）」与「最近一次尝试」，从而不把旧报告标成本次结果。
- 放进程内的代价：重启后丢失「上一次失败」这一条。这是已知限制，登记 `QUESTIONS.md` 的 Q-80。

## D5 外部模型调用只有一条路径，且不降级

- 端点形态是 OpenAI 兼容的 `chat/completions`，用 JDK 自带 `HttpClient` 发一次 POST。不引响应式栈。
- 只取 `choices[0].message.content`，**不取** `reasoning_content`（思维链不是规格要的输出）；内容为空时按上游失败抛错并带上 `finish_reason`（推理模型会把思维链计入 `max_tokens`）。
- 未配置端点 / 密钥 / 模型时直接抛 `AI_UPSTREAM_FAILED`。**没有**「关闭 AI」「用模拟数据」一类的开关 —— 那种开关等于把旁路写进配置约定。
- **一次调用、一次校验**：输出不合格即本次生成失败，不重问、不修补内容、不用旧报告顶替。

## D6 接口形状与契约

- 控制器只做请求接入与响应组装：从 `Authorization` 取凭据交给 `PermissionService`，不设拦截器；越权判定在服务层经 `PermissionService`，事务边界在服务层方法上；仓储只做数据访问。
- 表实体放 `schema/`，接口请求与响应形状放 `requests/`，读写形状分离：列表返回分页摘要（含分页结束判据），详情返回该场景的详细字段。分页形状与 dev 的 `PageResult` 统一（`items/page/size/total/last`），本分支不再另立一套。
- 契约由控制器代码派生，刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 两份快照并重生成 Dart 客户端。合并 dev 后契约是**全量**导出：他人的路径与本次改动同时出现在快照里。

## 未决问题

本设计不补规格。实现中暴露的缺口（失败记录的进程内限制、用户资料不含部门团队）登记到仓库根 `QUESTIONS.md` 的 H 组；认证与权限的归属已随 dev 的实现落地，不再是缺口。
