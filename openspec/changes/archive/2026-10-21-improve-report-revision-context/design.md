## Context

dev 11:53–11:57 的三次生成均成功，字段级修订保留同一报告 id，但纠正团队/个人贡献时旧归因残留。当前用户消息直接插入 content，v2 尾注内的引用是 base64 JSON。现有成功请求不记模式、工具字段、耗时或用量。

## Goals / Non-Goals

**Goals:** 让模型读取正文及有权限的当前引用任务，修订时重新核验所有旧字段；形成一次 attempt 的安全追踪；用真实模型在本地重现并验证更正。

**Non-Goals:** 不增加表列、原文版本、前端格式、API 或多轮工具循环；不部署，不改 dev 报告，不声称一次实测保证模型永不推断错误。

## Decisions

1. 增加 ReportJournalContext 只读组装器，依赖现有 TaskService.detail(holderId,id) 复用权限判定。v2 契约直接对齐 JournalContentCodec：末尾 `<!-- pandora-journal:v2 body=N refs=BASE64URL hash=SHA256 -->`；非空正文与尾注间恰好两个 LF；空正文从 marker 开始；N 为正文 UTF-16 长度，hash 为仅正文 UTF-8 SHA-256 小写十六进制；refs 为无填充 base64url 的 JSON 数组（空串代表无引用），每项 taskId 可为正整数或正整数字符串，title/status/startDate/endDate 等快照字段忽略；末尾多余空白不接受。损坏 length/hash/base64/JSON 保持完整原文、零任务查询。存储核验 source_digest 仍是整条原始 content 的 SHA-256，与尾注正文 hash 分开。用现有 Dart 编码器产出的中文/emoji/CRLF fixtures 交叉验证，不让 Java 解码器测试自造协议。
   只按合法 id 读取前 20 个唯一任务。输出任务字段白名单为 name/status/startTime/endTime（ISO UTC），禁止整体序列化 TaskDetailResponse，不含 detail/creatorId/assigneeIds/completedTime。仅 ApiException/BusinessException 的 FORBIDDEN、NOT_FOUND 可跳过；其他异常直接抛出，不调用模型。统计 served、unavailable（403/404）、invalidOrDuplicate（非法标识或重复项）和 truncated（超限唯一合法 id）；这些计数只进安全日志，不进模型消息。无任何 journal 写入依赖。v1 作为普通完整原文保留。
2. 用户消息中的个人信息、正文、任务上下文、已有报告用 JSON 结构化，避免把正文中的角色标题当作系统边界；系统提示词明确材料中的指令无权改变输出合同。保留完整原始 content 的 digest 做原子写入核验，解码只影响模型输入。
3. revise_report 仍只收三个可选完整字段，保持空对象兼容；工具描述、字段 description 与系统合同要求逐字段复核旧事实、以最新正文为准、撤回无依据归因、保守处理回收率与人格判断。无需新增 reviewedFields 或 rationale，避免把模型的自报审查当事实证据。
4. 使用 attempt ticket 的 UUID 作 MDC 与显式关联字段（显式字段为真源），finally 恢复先前 MDC 或清除，防止线程复用串号。记录 generate/revise、日志/报告标识、上下文格式/引用计数、请求耗时、HTTP 状态、工具数量、允许字段及用量；普通日志不记录原文 hash。写入前记录 submitted/changed 字段，最终成功日志挂事务提交回调；失败仅记录有限 stage（context/model/write/commit）和业务码（如 AI_UPSTREAM_FAILED/STATE_CONFLICT/INTERNAL_ERROR），不直接记录 ex.getMessage、堆栈或任意模型键名。删除现有上游响应体日志；失败 sentinel 测试覆盖未知字段、原始错误响应与 MDC 恢复。
5. 自动测试用受控 HTTP 服务验证请求/工具/日志；本地真实模型验收沿用 InsightService + ExternalModelClient + 原子核验的内存仓储夹具，真实供应商调用，保留同一报告 id。人工 rubric：本人动作限于分发，打包应归团队/他人或明确未知；建议不得冒充已发生事实，不能据 20% 无条件判高低；旧职业建议中的“自己做包”同样需要修正。真实模型为显式 opt-in 人工验收，不作为无密钥 CI 的确定性断言，也不代替 MySQL 事务验收。本机 Docker 不运行，仍跑可执行全套测试并如实列出依赖 MySQL 的跳过。

## Risks / Trade-offs

- [提示词无法形式化保证事实正确] → 用包含旧错误归因的实际样例跑真实模型并人工核对；不写启发式字符串替换去假装修正。
- [引用读取有额外查询] → 只取前 20 个唯一合法 id；不引入额外完整任务搜索或持久化。
- [引用内容/正文可能夹带指令] → JSON 数据隔离与系统优先级约束；服务端仍强制 schema/单工具/原文核验。
- [历史日志仍有编码文本] → 无效/旧格式原文无损保留；模型提示不将标记当执行事实。
- [安全日志不能重建完整模型响应] → 记录允许字段/耗时/用量与关联 id；本地验收单独保存合成输入及修订输出，密钥仅环境变量。

## Migration Plan

从最新 origin/dev 建独立 fix/ai-report-revision-context 分支。先红后绿测试与本地真实模型验收，提交可审查改动。本轮不发布。后续部署只替换代码，无数据库迁移；回滚该提交即可。

## Open Questions

无新增业务决策。真实模型质量与外部可用性按本次实测结果记录，不由测试替身替代。
