## Test Plan

| Requirement | Scenario | Test File | Test Name | 验证状态 |
|---|---|---|---|---|
| 报告输入识别日志正文与引用上下文 | 有效正文和引用可读 | pandora_server/src/com/pandora/server/tests/ReportJournalContextTest.java | decodesFrontendGoldenFixturesWithCurrentTaskAllowlist | 🟢 green（先红后绿；真实 Dart golden） |
| 报告输入识别日志正文与引用上下文 | 无权限或不可用引用不泄露 | pandora_server/src/com/pandora/server/tests/ReportJournalContextTest.java | rejectsUnavailableAndMalformedReferencesWithoutLeaking | 🟢 green（先红后绿） |
| 修订重新核验既有结论 | 更正个人归因 | pandora_server/src/com/pandora/server/tests/ReportRevisionRealModelTest.java | correctsAttributionThroughRealModel | 🟢 green（真实模型先红后绿，人工 rubric 见 local-acceptance.md） |
| 修订重新核验既有结论 | 修订输入隔离指令 | pandora_server/src/com/pandora/server/tests/InsightServiceTest.java | structuredRevisionTreatsInstructionsAsData | 🟢 green（先红后绿） |
| 报告调用与写入可追踪 | 成功修订日志关联 | pandora_server/src/com/pandora/server/tests/InsightServiceTest.java | revisionTraceRecordsFieldsAndRestoresMdc | 🟢 green（先红后绿） |
| 报告调用与写入可追踪 | 上游错误只记元信息 | pandora_server/src/com/pandora/server/tests/ExternalModelClientTraceTest.java | upstreamFailureLogsOnlySafeMetadata | 🟢 green（先红后绿） |

## Coverage Notes

review.md 为 APPROVE_WITH_CHANGES / CHANGES_APPLIED: yes。实现先运行上述新增行为的失败测试再变绿；补充异常传播、超限计数、同值字段、未知字段名 sentinel、无事务/提交/回滚结局等负向回归。

真实模型用 AI_REAL_MODEL_TEST=true 显式启用，凭据由父进程从本地 .env 读取后仅放入子进程的 AI_ACCEPTANCE_* 环境变量，避免其他 Spring 测试上下文意外调用外部模型。它是人工验收而非确定性 CI gate；逐项核对 rubric 与同一报告 id，保存合成输入/报告及安全追踪。最终在本机独立 MySQL 8.4 容器同时启用真实模型执行后端全套测试：771 项、零失败/错误/跳过，详见 verify.md。
