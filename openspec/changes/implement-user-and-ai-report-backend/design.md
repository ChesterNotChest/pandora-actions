# Design

## D1 认证与权限矩阵不在本分支：两个模块只接空壳

本分支负责 `backend--user` 与 `backend--ai-report`。两者规格上确实依赖认证与权限判定，但那两件事**各有其主**：登录/凭据/会话/频控归认证模块，`role_permission` 的建表、种子与管理归 `backend--role-permission`。本分支实现整套 auth 属于越界，已整体撤回。

替代方案是两个只有一个实现的空壳接口，把「判定发生在哪」先钉在服务层的调用点上：

- `PrincipalResolver` —— 回答「这是谁」；`DevPrincipalResolver` 读请求头 `X-Dev-Username`，缺省取 `pandora.dev-principal.username`，解析不到（或目标已离职）即 401，**不自动建账号**。
- `AccessPolicy` —— 回答「能不能做」；`DevAccessPolicy` **一律放行**。
- `AuthInterceptor` 只做两件事：换身份、塞请求属性；从 55 行降到 40 行，不再解析凭据、不再查会话、不再重校验准入。

代价写在明处：在本分支的默认实现下，**没有认证，也没有授权** —— 请求头写谁就是谁，且任何人都能改他人资料、办理离职、重置他人口令。它只在两个模块联调时成立，认证与权限模块就位后各自替换实现，服务层一行不用改。

`LogicalRepository`（只读写、不继承 `CrudRepository`）仍然保留：它是 `standard--backend-data-access` 的全系统约束，不属于任何单一模块。

## D2 口令散列的唯一入口放在 `UserRepository`

规格把入口定在仓储层（「人员建立、本人改密与管理员重置等全部密码写入路径 SHALL 经同一仓储入口完成散列转换与持久化…服务层 SHALL 调用该仓储入口，不自行先行散列」）。故：

- `UserRepository` 用**接口默认方法**提供 `saveWithPassword(user, rawPassword)`、`passwordMatches(user, rawPassword)`、`passwordNeedsUpgrade(user)`，散列转换只在这一个文件里发生。
- 服务层永远传**明文**过去，从不先行散列，因此不会出现双重散列。
- 算法取 BCrypt（工作因子 12），参数随散列存储。登录已移出本分支，故「登录成功后按新参数重散列」这一步当前没有调用者，`passwordNeedsUpgrade` 留给认证模块使用。

## D3 报告生成由事件触发，过时结果靠「输入版本」挡掉

- 日志模块保存原文成功后发布 `JournalContentSavedEvent`（持有者、业务日期、原文、输入版本）。报告模块用 `@TransactionalEventListener(AFTER_COMMIT)` 接收：**原文事务提交后**才调用模型，报告失败不回滚原文。
- 「报告更新只采用当前已保存原文」不靠回查日志表实现（规格明说报告模块**只消费合同提供的已保存输入**，不回读日志表）。改为：`ai_report` 增加 `source_version` 列，写入前与库中已有报告的版本比较 —— 版本更旧的结果判为**过时**，返回 `STATE_CONFLICT` 且不覆盖，与成功更新可区分。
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

- 控制器只做请求接入与响应组装；身份解析在拦截器，越权判定在服务层经 `AccessPolicy`，事务边界在服务层方法上；仓储只做数据访问。
- 表实体放 `schema/`，接口请求与响应形状放 `requests/`，读写形状分离：列表返回分页摘要（含分页结束判据），详情返回该场景的详细字段。
- 契约由控制器代码派生，刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json` 两份快照并重生成 Dart 客户端。

## 未决问题

本设计不补规格。实现中暴露的缺口（auth 与权限的归属、`source_version` 列、失败记录的进程内限制、用户资料不含部门团队、报告生成在本分支没有发布者）全部登记到仓库根 `QUESTIONS.md` 的 H 组。
