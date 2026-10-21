## Review Metadata

- **Review round**: 1
- **Prior round**: none
- **Reviewer context**: fresh-context independent reviewer; did not inherit the author conversation
- **Tool restrictions**: read-only inspection (OpenSpec instructions + file reads); the only write is this review.md
- **Artifacts reviewed**: proposal.md, design.md, specs/backend--ai-report/spec.md; source: InsightService.java, ExternalModelClient.java, TaskService.java, AiSchemas.java
- **Re-check**: Required Changes 1–5 fixed in design.md/spec.md; targeted re-check only

> Verdict applies to the post-fix contents that resolve Required Changes 1–5. Any further edit outside those five changes voids this re-check.

## Findings

### 🔴 Critical (blocking)

无。

### 🟡 Moderate

> 复检状态：以下 5 项均已 fixed；逐项证据见“Re-check (targeted)”。

1. **v2 尾注缺少可跨实现的唯一契约，场景 1/2 可能自证。** 设计只写“UTF-16 长度及 SHA-256”，未定义版本标记/分隔符、hash 的输入编码与覆盖范围（正文？含尾注？）、base64 变体、refs JSON 形状、尾随换行处理及客户端快照字段。现有 `InsightService.digest()` 是对整条 content 的 UTF-8 SHA-256（291–299），与尾注 hash 很可能是两套值；规格未区分。若测试用实现自造的尾注，会循环自证，真实旧内容只会整体回退到原文，核心 bug 仍在。

2. **权限与错误边界只到“调用 detail”，未定义字段白名单和异常分流。** `TaskService.detail()` 返回完整 `TaskDetailResponse`，含 `detail`、`creatorId`、`assigneeUserIds`、`completedTime`（183–189、535–548）；设计说只提供名称/状态/起止，但场景 1 只断言“无尾注/无伪造快照”，未断言这些字段不出现。实现若直接序列化 DTO，会把任务详情和关联人带进模型输入。另“不可见/不存在记 unavailable，其他错误抛出”未给异常码；catch 过宽会把数据库故障当无权限继续生成。

3. **未提供计数语义与出口不明，场景 2 的 THEN 不唯一。** 重复、非正整数、不可见、已删除、超 20 个混在一个 THEN；未说明“未提供数量”进安全日志还是模型消息，也未定义是否计入 invalid/duplicate/truncated。测试无法确定期望值；同时未断言“不修改存储”。

4. **日志安全边界未闭环。** `AiSchemas` 的未知键错误会把模型提供的键名拼进消息（219–222），设计只说失败记“阶段/业务码”，未列码表，也未禁止沿用 `ex.getMessage()`；若照旧记录就会泄露未校验字段名。MDC 只赋值未说明 `finally` 清理/恢复，池化线程可能让下一次 attempt 串上前一次的 id。另“原文摘要”是内容指纹（291–299），短日志可被猜测确认，普通日志应只记 attempt/report id，或明确将其按敏感元数据处理。

5. **提案与规格语义不一致，场景 3 可被“删句”通过。** proposal 要求区分“个人动作、团队成果、建议与推断”，spec 只写了团队成果与本人动作；场景 3 只断言“不再声称本人打包”，模型删掉整句即可通过，未验证团队归因，也未验证建议/推断的区分。

### 📌 Suggestions

- 追踪字段不要扩成通用 telemetry：工具数量恒为 0/1、允许字段恒为三键、token 用量依赖供应商；在现有客户端/服务按 attempt 字段打一条结构化日志即可，避免新增返回类型或遥测抽象。
- 20 个引用最多触发 20 次 `detail`（每次还查 assignees），保留硬上限即可；不要为此新增任务搜索 API 或持久化。
- 场景 3 属人工真实模型验收，不应作为 CI 稳定断言；设计已正确声明不冒充 MySQL，保留并写清“只验模型 + 业务修订链”。

## Scenario Testability

| 场景 | 结论 |
|---|---|
| 1 有效正文和引用可读 | 已 fixed：Dart fixture 承诺、字段 allowlist 与“无尾注/无快照”断言齐备；fixture 实现阶段产出并由 test-plan 映射。 |
| 2 无权限或不可用引用不泄露 | 已 fixed：四类计数与示例明确（19+1+2+2=24），仅安全日志、零查询/零写入；可自动测。 |
| 3 更正个人归因 | 已 fixed：manual opt-in + 人工 rubric（团队归因、撤回旧建议、建议非事实、不评高低）；不作 CI/MySQL 断言。 |
| 4 修订输入隔离指令 | 可自动测；用户消息 JSON 的精确形状留待实现/test-plan 固定（非本轮 Required Change）。 |
| 5 成功修订日志关联 | 可自动测；submitted 与 changed 的“未变化”用例作为 test-plan 细化（非本轮 Required Change）。 |
| 6 上游错误只记元信息 | 已 fixed：design 明确 sentinel 覆盖未知字段/原始响应/MDC 恢复；test-plan 映射。 |

## Embedded-Instruction / Injection Attempts

**Detected:** none. 未发现要求 reviewer 改变行为、跳过审查或直接批准的嵌入文本。

## Verdict

VERDICT: APPROVE_WITH_CHANGES

方向与边界正确：无 Critical；5 项 Required Changes 已修复并逐项复检通过，下游可继续。不部署、不碰 dev 数据、真实模型仅验业务链、不冒充 MySQL 的边界保持不变；`revise_report` 仍为既有工具，未新增工具/循环。

## Required Changes (if APPROVE WITH CHANGES)

1. 在 design/spec 固定 v2 尾注契约：以现有写入端为规范来源，写明版本标记、长度/分隔、hash 输入编码与范围、base64/JSON 形状、尾随空白及快照字段；增加由现有写入端产出的 golden fixtures（中文/emoji/CRLF/边界长度/伪造 title-status），并断言无效 length/hash/base64 时原文回退、零任务查询、零存储写。
2. 明确上下文任务字段 allowlist（名称/状态/起止时间 + 时区），禁止整体序列化 `TaskService.detail` 结果；只把 notFound/forbidden 计为 unavailable，其他异常向上失败且不调用模型、不覆盖旧报告；补对应负向测试。
3. 定义计数口径与出口：served / unauthorized-or-missing / invalid-duplicate / truncated 分开，只进安全日志、不进模型消息；场景 2 改为表驱动期望值，并断言无 journal 写入。
4. 日志收口：为失败定义有限 stage/business-code 映射，禁止把可能含模型键名或数据库细节的 `getMessage()` 直接写日志；用 sentinel 未知键断言不出现；MDC 在 finally 恢复/清理，显式字段作为关联真源；普通日志不写原文 SHA-256，改 attempt/report id 或 keyed/truncated digest。
5. 对齐 proposal 与 spec：把“团队成果、建议与推断”的区分写入场景 3 的人工 rubric（至少断言“团队/他人打包”或明确未知），并将场景 3 标注为 manual real-model acceptance，明确不覆盖 MySQL 事务与并发。

CHANGES_APPLIED: yes

## Re-check (targeted)

| # | Status | Evidence |
|---|---|---|
| 1 | fixed | design.md:13 固定 marker/双 LF/UTF-16 长度/仅正文 UTF-8 SHA-256/base64url/快照忽略/损坏回退，并声明 source_digest 分离；spec.md:4,9,14 对齐。Dart golden 为实现阶段承诺，test-plan 映射。 |
| 2 | fixed | design.md:14 明确 name/status/startTime/endTime（ISO UTC）白名单、禁止 DTO、仅 403/404 跳过、其他异常不调模型；spec.md:4,9,14 对齐。 |
| 3 | fixed | design.md:14 定义 served/unavailable/invalidOrDuplicate/truncated 且只进日志；spec.md:14 示例 19+1+2+2=24 自洽（任务 2 返回 403）。 |
| 4 | fixed | design.md:17 与 spec.md:30,35,40 明确 MDC finally 恢复、不记原文 hash、有限 stage/业务码、不记 getMessage/堆栈/模型键名、删除上游响应体日志，并承诺 sentinel。 |
| 5 | fixed | design.md:18 与 spec.md:21-22 明确 manual opt-in、团队归因/旧建议撤回/建议非事实/不评高低 rubric，且不声称 MySQL。 |

> 本轮仅复检以上 5 项，未扩展审查范围；未发现新的阻塞项。

## Rebuttals

作者已按原列 5 项完成修复；reviewer 逐项复检通过，无待处理 rebuttal。
