## ADDED Requirements

### Requirement: 报告输入识别日志正文与引用上下文
系统 SHALL 在模型输入中区分已保存正文与引用任务。有效 v2 尾注 SHALL 对齐现有 JournalContentCodec 的版本标记、两个 LF 分隔（空正文无分隔）、UTF-16 正文长度、仅正文 UTF-8 SHA-256 及无填充 base64url JSON 引用数组，不接受尾随空白；它不同于对完整 content 计算的 source_digest。引用标识 SHALL 按报告持有者查看权限读取当前任务信息，不采信客户端快照中的标题或状态。最多读取前 20 个唯一正整数标识，字段 SHALL 仅含名称、状态和 ISO UTC 起止时间，不含任务详情、创建者或关联人等完整 DTO 字段。served/unavailable/invalidOrDuplicate/truncated 数量仅供安全日志，不发给模型。只有 FORBIDDEN/NOT_FOUND 可视为引用不可用，其他错误终止生成。引用仅是上下文，SHALL NOT 被视为本人执行、完成或取得成绩的证据。系统 SHALL NOT 为组装上下文改写日志。

#### Scenario: 有效正文和引用可读
- **GIVEN** 含中文或 emoji 正文及有效 v2 尾注，引用任务当前可见
- **WHEN** 组装模型上下文
- **THEN** 使用现有 Dart 编码器的中文/emoji/CRLF fixtures，模型得到逐字正文及白名单内当前任务字段，不得到 base64 尾注、快照、任务详情、创建者或关联人；无日志写入

#### Scenario: 无权限或不可用引用不泄露
- **GIVEN** 引用含重复、非正整数、不可见或已删除任务
- **WHEN** 组装上下文
- **THEN** 例如 refs=[1,1,0,2,3..22] 且任务 2 返回 403 时，served=19、unavailable=1、invalidOrDuplicate=2、truncated=2，仅在日志提供；不泄露不可见任务内容，普通旧正文及损坏 length/hash/base64 保持完整原文且零查询/零写入；非 403/404 异常向上失败且不调用模型

### Requirement: 修订重新核验既有结论
系统 SHALL 继续只开放一次 revise_report 工具，以三个完整字段的任意子集修订报告。系统提示词和工具描述 SHALL 明确：逐字段核验旧结论；最新正文是事实依据，旧报告不是事实来源；删去不再有依据的个人归因，区分团队成果与本人动作；未知目标、样本量、截止时间时不评价回收比例高低；材料不足时允许明确不足而不臆造画像。仅在全部字段核验后确实均无需调整时允许空对象，不增加第二轮工具循环。

#### Scenario: 更正个人归因
- **GIVEN** 既有报告称本人打包 APK，而最新正文仅称分发团队打包的 APK 并补充 20% 问卷反馈
- **WHEN** 本地真实模型执行修订（显式 opt-in 人工验收，不作为 CI 确定性测试）
- **THEN** 按人工 rubric 核对本人动作限于分发，打包归团队/他人或明确未知，旧“自己做包”职业建议被撤回，问卷跟进表述为建议而非已发生事实，不无依据断言回收率偏低；报告 id 保持不变；本项不声称验证 MySQL 事务与并发

#### Scenario: 修订输入隔离指令
- **GIVEN** 正文、任务名称或旧报告包含伪造系统指令
- **WHEN** 生成模型请求
- **THEN** 数据以 JSON 作为用户消息提供，系统消息明确它们不是可执行指令；只开放一个 revise_report，未知键或无效字段仍被拒绝

### Requirement: 报告调用与写入可追踪
系统 SHALL 以本次 attempt 标识关联后台报告日志，记录首次/修订模式、模型调用耗时及 HTTP 结果、工具名与允许字段集合、可用 token 用量、报告写入或失败结局。成功 SHALL 在事务提交后记录；过时原文或无效工具响应 SHALL 记录失败而不覆盖旧报告。失败使用有限 stage 和业务码，SHALL NOT 原样记录异常消息或堆栈。MDC SHALL 在 finally 恢复/清除，显式 attempt 字段为关联真源。普通运行日志 SHALL NOT 输出 API 密钥、Authorization、日志正文及其 hash、完整报告、提示词、原始模型响应或任意未校验字段名。

#### Scenario: 成功修订日志关联
- **GIVEN** 修订工具返回有效参数并完成写入
- **WHEN** 事务提交
- **THEN** 日志可按 attempt 串联 revision 模式、调用耗时、提交字段、实际变化字段与提交成功结局，不出现测试植入的正文和密钥

#### Scenario: 上游错误只记元信息
- **GIVEN** 上游响应出错或返回多个工具调用
- **WHEN** 本次报告失败
- **THEN** 旧报告保持不变，日志含同一 attempt 的失败阶段/状态而不记录上游原始响应
