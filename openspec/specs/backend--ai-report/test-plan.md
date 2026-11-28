# backend--ai-report Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: AI 分析报告记录内容与持有者

#### Scenario: 报告归属可识别
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::合格输出：写入报告，读取时可还原三个板块
- Assertion scope: `view.holderId()` 等于被分析用户 id；读回 `reportDate=DAY`、`report=ReportContent("- 认真","- 保持","- 学习")`，`lastAttempt=SUCCEEDED`。

### Requirement: AI 分析报告以用户加日期为粒度

#### Scenario: 每人每天一份
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::同一天重复生成：仍只有一份报告
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::同一人同一天：并发写入收敛为一行
- Assertion scope: `InsightServiceTest` 使用内存仓储，`同一天重复生成` 断言其全局 `reports.count()==1`；`ReportWriteMysqlTest` 的并发用例在真实 MySQL 中只断言当前 `HOLDER_ID+DAY` 条数为 1，其他持有人记录不参与该计数。SQL 层 `affected` 为 1 再 2（走更新）且当前键行数仍为 1。

#### Scenario: 当天首次分析
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::首次生成不调用修订工具
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::ticketPathWritesReportForCurrentTicket
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::原文已被改写：晚到的旧结果影响 0 行，报告保持不动
- Assertion scope: 首次生成 `model.calls==1 && revisionCalls==0` 且插入 1 行；直接 ticket 路径首次写入 1 份报告、模型调用 1 次、最近尝试为 SUCCEEDED；该直接用例未断言修订工具次数，修订工具次数由 `首次生成不调用修订工具` 覆盖；`writeIfSourceCurrent` 首次 `assertEquals(1, first)`。

#### Scenario: 当天再次分析
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::已有报告：只走单工具修订，省略字段保留
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::同一人同一天：并发写入收敛为一行
- Assertion scope: `InsightServiceTest` 的 `已有报告：只走单工具修订` 断言其内存仓储全局 `reports.count()==1`；`ReportWriteMysqlTest` 的并发用例只断言当前 `HOLDER_ID+DAY` 仍只有 1 份。第二次 `revisionCalls==1`，`portrait`/`careerAdvice` 保持原值，只有 `recentAdvice` 变化。

### Requirement: 分析结果的可见范围由权限矩阵决定

#### Scenario: 本人可见
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::矩阵：管理员完全放行，创始人放行下级，部门老总只看自己
- Assertion scope: `insight.read(actor(holder), holder.id, DAY).status()=="AVAILABLE"`（self 放行）。

#### Scenario: 依矩阵放行
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::矩阵：管理员完全放行，创始人放行下级，部门老总只看自己
- Assertion scope: ADMIN 与 FOUNDER 读他人报告均为 `AVAILABLE`，不是一律拒绝。

#### Scenario: 上级不因上下级关系自动可见
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::矩阵：管理员完全放行，创始人放行下级，部门老总只看自己
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::读取报告按矩阵判定：同级同事互相看不到
- Assertion scope: DEPT_HEAD 读下级抛 `FORBIDDEN`；同级 STAFF 互读也抛 `FORBIDDEN`。

### Requirement: 由日志与个人信息生成画像与建议

#### Scenario: 生成画像与建议
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::合格输出：写入报告，读取时可还原三个板块
- Assertion scope: 写入并读回三个板块（portrait/recentAdvice/careerAdvice）内容逐字一致。

#### Scenario: MBTI 作为上下文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::上下文含日志原文与个人信息（年龄、职位、MBTI）
- Assertion scope: user prompt 含原文、`30 岁`、`部门老总`、`INFP`、`2026-10-16`。

#### Scenario: 只依据日志原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::上下文含日志原文与个人信息（年龄、职位、MBTI）
  - [ ] 覆盖缺口：未断言生成前后日志原文逐字不变，也未断言输入不含日志条/拆解结果/职称与晋升通道类信息。
- Assertion scope: 仅断言 prompt 含已保存正文与年龄/职位/MBTI，未覆盖「不使用替代输入」与「原文不变」。

#### Scenario: 建议随近期数据调整
- Test/check:
  - [ ] 覆盖缺口：缺「改写近期原文后再次生成，报告内容随之改变」的断言；现有用例只验证 stale 分支被拒（T/InsightServiceTest.java::较早分析晚到）与同值修订，未验证新原文产生新内容。
- Assertion scope: 无。

### Requirement: 触发时机为日志变动之后

#### Scenario: 新增日志
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::原文提交发生在投递后台任务之前
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
- Assertion scope: 投递回调执行时原文已在库（`/api/journals/{id}` 可读回「已提交原文」），返回 `saved=true`。

#### Scenario: 编辑日志
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
- Assertion scope: `rewrite` 后 `saved=true`、`generation.accepted=true`，`reader.get` 读到新正文。

#### Scenario: HTTP 不等待模型
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::保存立即返回 accepted/IN_PROGRESS，后台任务尚未调用模型
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::saveReturnsBeforeModelAndOriginalIsAlreadyCommitted
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AsyncReportGenerationServiceTest.java::acceptedSubmissionQueuesWithoutCallingModel
- Assertion scope: 响应 `saved=true`、`generation.accepted=true`、`state=IN_PROGRESS`、`generation.report` 为空，此时 `model.calls==0`。直接投递层 `submit` 只登记 `IN_PROGRESS` 并排队，未调用模型；运行捕获的任务后才调用 `generate(journal,ticket)`。

#### Scenario: 队列拒绝不回滚原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::队列拒绝：记录 FAILED，保存仍成功，原文不回滚
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::submitRunsOutsideOriginalTransactionAndFailureIsContained
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AsyncReportGenerationServiceTest.java::rejectedSubmissionRecordsFailedWithoutThrowing
- Assertion scope: 拒绝分支 `saved=true`、`accepted=false`、`state=FAILED`，`reader.get` 仍读到原文。直接投递层拒绝返回 `accepted=false/FAILED/INTERNAL_ERROR`，记录“队列已满”且不向保存请求抛异常；原文不回滚仍由既有 `JournalServiceTest` 覆盖。

#### Scenario: 后台异常收口
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::后台任务异常：任务内收口为 FAILED，不抛回请求线程
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::投递实现抛错：保存仍成功，generation 为 FAILED
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AsyncReportGenerationServiceTest.java::runtimeSubmissionFailureIsContained
- Assertion scope: 异常不外抛，`generation.state=FAILED`、`code=INTERNAL_ERROR`、`report=null`，原文可读。直接投递层执行器抛 `IllegalStateException` 时返回 `accepted=false/FAILED/INTERNAL_ERROR`，记录“投递失败”；worker 内部的失败收口仍由 `JournalServiceTest` 覆盖。

#### Scenario: 软件触发不是人为发布
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalServiceTest.java::原文提交发生在投递后台任务之前
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AIReportControllerTest.java::POST /api/ai/reports/retry：只凭认证身份重试，返回 canRetry
  - [ ] 覆盖缺口：缺「请求/响应/存储中不存在 publisher、发布者、审核人字段」的字段白名单或序列化断言；仅有「无通用生成入口」的结构性断言。
- Assertion scope: 自动投递路径与唯一 `POST /retry` 入口的形状；未断言字段集合。

### Requirement: 报告生成读取已保存的日志原文

#### Scenario: 原文保存先于模型调用
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::submitRunsOutsideOriginalTransactionAndFailureIsContained
- Assertion scope: 回调内 `isActualTransactionActive()==false`，且独立 JDBC 连接 `select content` 等于 `saved.content()`。

#### Scenario: 模型失败保留原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/JournalTest/JournalReportBoundaryTest.java::reportFailureKeepsSavedBodyAndStatus
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::外部模型不可用：不降级、不用旧报告顶替
- Assertion scope: 模型抛错时 `saved=true`、`state=FAILED`、原文可读；服务层 `AI_UPSTREAM_FAILED` 且 `reports.count()==0`。

#### Scenario: 无原文不生成
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::没有已保存的原文：不调用模型、不生成报告，如实呈现缺席
- Assertion scope: 空白正文下 `model.calls==0`、`count()==0`，读回 `status=ABSENT`、`report=null`、`lastAttempt=NO_CONTENT`。

#### Scenario: 持有者来自被分析用户
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::合格输出：写入报告，读取时可还原三个板块
- Assertion scope: `view.holderId()==holder.getId()`，读回内容归属被分析用户。

### Requirement: 首次生成完整 JSON，已有内容只经单一修订工具、修订参数合并后按完整三字段统一校验、报告 JSON 的固定三字段、报告字段按要点组织且有长度上界

#### Scenario: 首次生成使用完整 JSON
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::首次生成不调用修订工具
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::首次生成请求不提供工具，保留 JSON 输出模式
- Assertion scope: 首轮 `revisionCalls==0`；请求体无 tools、`response_format` 为 json_object。

#### Scenario: 已有内容只提交变更字段
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::已有报告：只走单工具修订，省略字段保留
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::修订只提交变更字段：省略字段逐字保留
- Assertion scope: 仅提交 `recentAdvice` 时 `portrait`/`careerAdvice` 逐字保留；`lastRevisionPrompt` 含 `existingReport`。

#### Scenario: 只允许一个受控工具
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::修订请求只提供一个 revise_report 工具并强制选择
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::没有工具调用、多个工具调用、其它工具与空白参数都拒绝
- Assertion scope: tools 恰好 1 个且 `tool_choice` 强制；多调用/其它工具/空白参数均判不合格，不执行工具循环。

#### Scenario: 单次请求与单次工具调用
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::已有报告：只走单工具修订，省略字段保留
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::没有工具调用、多个工具调用、其它工具与空白参数都拒绝
- Assertion scope: `calls==1 && revisionCalls==1`；两个工具调用直接拒绝，无第二轮拼装。

### Requirement: 修订参数合并后按完整三字段统一校验

#### Scenario: 合并后全字段校验
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::修订合并后的字段不合格：整次拒绝，不部分写入
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::修订字段为 null、空白或无效要点：整次失败，不部分写入
- Assertion scope: 合并后任一字段不合格即整次失败，旧报告内容逐字不变。

#### Scenario: 未知字段与无效值拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::修订包含未知字段：整次拒绝
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::修订字段为 null、空串、纯空白或非字符串：整次拒绝
- Assertion scope: 未知键与 null/空串/纯空白/非字符串均抛错，不写入任何字段；服务层同样 `AI_UPSTREAM_FAILED` 且旧报告不变。

#### Scenario: 空修订表示无需修改
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::空修订表示无需修改：保留三字段，仍通过全量校验
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::空修订 {}：保留三字段，仍核验当前原文并更新 source_digest
- Assertion scope: `{}` 后三字段保留、仍过全量校验；服务层核验原文并刷新 `source_digest`。

### Requirement: 报告 JSON 的固定三字段

#### Scenario: 键在固定集合内
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::集合之外的键：拒绝
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::关键键缺失：拒绝，不补默认值
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::写入的 JSON 恰好三个键，取值逐字保留
- Assertion scope: 多键拒绝、缺键拒绝（不补默认值）；序列化后 `propertyNames().size()==3` 且取值逐字保留。

#### Scenario: 模式在调用前按供应商能力确认
- Test/check:
  - [ ] 覆盖缺口：`ExternalModelClient` 有 json_object / json_schema / none 三模式（`AI_REQUEST_MODE` 解析），但测试只断言首次生成用 json_object；无 json_schema/none 分支断言，也无「请求失败时不改换模式或替换模型」的断言。
- Assertion scope: 无（仅 T/ExternalModelClientTest.java::首次生成请求不提供工具，保留 JSON 输出模式 间接覆盖 json_object 固定）。

#### Scenario: 模式不改变判据
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::提示词合同与 schema 都给出同一套判据
  - [ ] 覆盖缺口：未断言提示词逐字给出 80/500 字符上限与 1–6 条要点（`OUTPUT_CONTRACT` 用 `%d` 模板），也未在 json_schema 模式下复用同一校验。
- Assertion scope: `OUTPUT_CONTRACT` 含三键与 `- `；`JSON_SCHEMA`/`REVISION_TOOL_SCHEMA` 含 `additionalProperties` 与 `minProperties: 0`。

### Requirement: 报告字段按要点组织且有长度上界

#### Scenario: 内容紧扣原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportRevisionRealModelTest.java::correctsAttributionThroughRealModel
  - [ ] 覆盖缺口：无 CI 内可确定断言的「紧扣原文/不写套话」判据，仅人工 rubric。
- Assertion scope: 真实模型人工核对归因与话术，非自动化断言。
- Coverage note: `correctsAttributionThroughRealModel` 由 `AI_REAL_MODEL_TEST` 开关驱动，默认不在 CI 执行。

#### Scenario: 空值与越界判不合格
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::取值是 null 或空串：拒绝 + ::要点条数超出 1 至 6 条：拒绝 + ::单条要点超过 80 个字符：拒绝（按 Unicode 码点计）+ ::含 Markdown 标题或表格：拒绝 + ::空要点：拒绝
  - [ ] 覆盖缺口：字段级 500 码点上限（`MAX_FIELD_CODE_POINTS`）无任何用例触及。
- Assertion scope: null/空串、条数、单条 80 码点、Markdown 标题/表格、空要点均拒绝。

#### Scenario: 判据不变的重采样
- Test/check:
  - [ ] 覆盖缺口：`InsightService` 无重采样路径，测试也无「首轮不合格再请求至多一次、仍不合格即失败、不修补/不用旧报告顶替」的调用次数与二级失败断言。
- Assertion scope: 无。

### Requirement: 分析由外部大模型服务完成

#### Scenario: 分析调用外部服务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::successfulToolCallLogsUsageWithoutArguments
- Assertion scope: 通过真实本地 HTTP 服务完成调用并记录 usage，非本地规则模拟。

### Requirement: 外部模型配置缺失在启动时暴露

#### Scenario: 缺配置启动时告警
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiConfigurationHealthIndicatorTest.java::缺配置：DEGRADED，列出缺项，不输出配置值
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::缺配置时启动自检列出缺项，不泄露配置值
  - [ ] 覆盖缺口：无启动日志捕获断言（未验证启动日志列明缺项并告警）。
- Assertion scope: `missingConfiguration()` 为 `[AI_BASE_URL, AI_API_KEY, AI_MODEL]`，健康状态 DEGRADED，输出不含配置值。

#### Scenario: 配置完整时健康
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiConfigurationHealthIndicatorTest.java::配置完整：UP
  - [ ] 覆盖缺口：未断言健康检查通过后生成仍按真实调用结果成功或失败（不伪造结果）。
- Assertion scope: 三项齐备时健康状态为 UP。

#### Scenario: 不设默认模型
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [ ] 覆盖缺口：仅间接断言 `status=ABSENT`、`lastAttempt.outcome=FAILED`、`reason` 非空、`canRetry=true`；未断言错误码为 `AI_UPSTREAM_FAILED`，也未断言未采用内置默认模型。
- Assertion scope: 模型名置空后生成失败且可重试。

### Requirement: 不降级，禁止旁路

#### Scenario: 服务不可用
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::外部模型不可用：不降级、不用旧报告顶替
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::输出不合格：AI_UPSTREAM_FAILED，且不留部分结果
- Assertion scope: 抛 `AI_UPSTREAM_FAILED`（502），`reports.count()==0`，`lastAttempt=FAILED`，不返回替代结果。

#### Scenario: 不存在模拟实现
- Test/check:
  - [ ] 覆盖缺口：缺「审查实现无规则匹配/模板拼装/本地兜底」的自动化审计（scripts/ci 无源码扫描断言）。
- Assertion scope: 无。

### Requirement: 报告内容经校验后整体写入

#### Scenario: 不合格输出不写入
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::输出不合格：AI_UPSTREAM_FAILED，且不留部分结果
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::无法解析为 JSON：拒绝
- Assertion scope: 不合格 JSON 抛 502，`count()==0`，尝试记 FAILED；解析失败直接拒绝。

#### Scenario: 写入内容还原三板块
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::合格输出：写入报告，读取时可还原三个板块
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AiSchemasTest.java::写入的 JSON 恰好三个键，取值逐字保留
- Assertion scope: 三键各还原一个板块，无第四键，取值逐字保留。

#### Scenario: 修订省略字段保留
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::已有报告：只走单工具修订，省略字段保留
- Assertion scope: `portrait="- 认真"`、`careerAdvice="- 学习"` 逐字保留，仅 `recentAdvice` 采用提交值。

#### Scenario: 修订失败不部分写入
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::修订含未知字段：整次失败，旧报告不变
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::修订遇到已改写原文：STATE_CONFLICT，旧报告不被旧结果覆盖
- Assertion scope: 失败后 `reportContent` 与旧值逐字相等；过时修订抛 `STATE_CONFLICT`（409）不覆盖。

#### Scenario: 当天更新保留身份
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::更新保留报告标识、持有者与日期，只换内容
- Assertion scope: `id`、`holderId`、`reportDate` 不变，内容更新，`sourceDigest` 非空，`count()==1`。

#### Scenario: 并发分析保持人日唯一
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::同一人同一天：并发写入收敛为一行
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::只改大小写、重音或尾随空格：也算新原文，旧结果不得写入
- Assertion scope: 两次写入 affected 为 1/2 且 `count()==1`；排序规则等价内容视为新原文，旧结果 affected 为 0。

### Requirement: 报告读取显式区分缺席与失败

#### Scenario: 当天没有报告
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::缺席是成功的读取结果：不是 404，也不生成默认画像
- Assertion scope: `status=ABSENT`、`report=null`、`reportDate=DAY`，无默认画像。

#### Scenario: 访问被拦截
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::读取报告按矩阵判定：同级同事互相看不到
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::矩阵：管理员完全放行，创始人放行下级，部门老总只看自己
- Assertion scope: 无权读取抛 `FORBIDDEN`，不返回目标报告内容。

#### Scenario: 省略读取参数
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::省略日期按东八区业务当天读取，不随机器 UTC 日期偏移
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportReadRecoveryMysqlTest.java::authenticatedReadRecoversInterruptedAttemptWithSingleConnection
- Assertion scope: `read(actor,null,null)` 返回业务当天 `DAY` 且不报 VALIDATION_FAILED；真实 HTTP 读取 holderId/date 均缺省仍成功恢复。

#### Scenario: 既有报告带报告日期与生成时间
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::合格输出：写入报告，读取时可还原三个板块
- Assertion scope: `reportDate=DAY` 且 `generatedAt` 非空。

#### Scenario: 缺席时报告日期是查询日期
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::显式报告日期不被业务当天覆盖
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::逻辑停用报告：读取按缺席、修订不使用其内容，再次生成置回 ENABLED
- Assertion scope: 查询 `DAY-1` 时 `reportDate=DAY-1`、`status=ABSENT`、`lastAttempt=null`；停用分支 `generatedAt=null`。

#### Scenario: 逻辑停用报告不参与读取与修订
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::逻辑停用报告：读取按缺席、修订不使用其内容，再次生成置回 ENABLED
- Assertion scope: 停用后读取 ABSENT 且查询为空；再次生成 `calls==2 && revisionCalls==0`，落库 status 为 ENABLED。

#### Scenario: 生成失败不顶替
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::旧报告与本次生成失败可区分：旧报告不被标成本次结果
- Assertion scope: 失败后仍 `status=AVAILABLE`、内容为旧画像、`lastAttempt=FAILED`，实例重建后失败仍可读。

### Requirement: 最近生成尝试独立持久化

#### Scenario: 重启与多实例仍能读取失败
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::真实独立事务：外层回滚后失败仍持久化，另一门面读取同一数据库状态
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::重启后最近 FAILED 仍可读取并取得重试资格
- Assertion scope: 外层回滚后失败仍落库，另一门面读到同一状态；重启后 `last()` 仍为 FAILED 且可重试，旧报告可读。

#### Scenario: 较早尝试晚到不覆盖较新状态
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::较早生成尝试晚到：不能覆盖后来开始并成功的尝试状态
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::旧 ticket 的失败/成功不能覆盖新 ticket 的 IN_PROGRESS
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::ticketPathOlderTicketCannotOverwriteNewerAttempt
- Assertion scope: 旧 token 的 `record` 返回 false，最近尝试保持 SUCCEEDED/IN_PROGRESS。直接 `generate(journal,ticket)` 用较旧 ticket 完成时，报告可写入但不会把较新的 IN_PROGRESS 尝试改成 SUCCEEDED。

### Requirement: 中断的生成尝试按租约恢复

#### Scenario: 生成中重启后可恢复重试
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::生成中实例重建：数据库时钟过期恢复，健康任务保留，旧令牌永久失效
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::中途实例重建：未过期任务保留，过期任务可重试且旧令牌失效
- Assertion scope: 数据库时钟判定过期后置 FAILED、旧令牌 `record` 失败；未过期任务保持 IN_PROGRESS。

#### Scenario: 健康实例与晚到回调
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::真实并发过期回收与重试：只有一个赢家，健康新租约不被另一个实例回收
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::旧 ticket 的完成不能抹掉较新的失败
  - 新 ticket 失败后才可重试
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::租约随队列超时预算增长，非法或过短配置必须启动失败
- Assertion scope: 并发回收/领取恰好一个赢家，健康新租约不被回收，旧令牌不能覆盖；租约按队列预算增长，非法/过短配置启动失败。

### Requirement: 仅本人当日最近失败可重试

#### Scenario: 本人当日失败可重试
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::失败后重试：只入队并返回 IN_PROGRESS 快照，后台成功后可读
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportReadRecoveryMysqlTest.java::authenticatedReadRecoversInterruptedAttemptWithSingleConnection
- Assertion scope: `retry` 返回 `lastAttempt=IN_PROGRESS`、`canRetry=false`，返回时 `model.calls` 未增加。

#### Scenario: 后台重试成功后可读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::失败后重试：只入队并返回 IN_PROGRESS 快照，后台成功后可读
- Assertion scope: 后台执行后读回 `status=AVAILABLE`、`lastAttempt=SUCCEEDED`、`canRetry=false`。

#### Scenario: 重试队列拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::重试队列拒绝：记录 FAILED，原文不回滚，canRetry 恢复
- Assertion scope: 拒绝后 `outcome=FAILED`、`canRetry=true`、原文与旧报告仍可读，不等待模型。

#### Scenario: 无失败或成功、无内容不可重试
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::没有最近失败时重试：STATE_CONFLICT，不调用模型
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::没有当前原文时重试：STATE_CONFLICT，不调用模型
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportAttemptLogTest.java::只有真实 FAILED 可进入重试，且只能进入一次
- Assertion scope: 无失败/无原文均抛 `STATE_CONFLICT` 且 `model.calls==0`；非 FAILED 状态不能 claim。

#### Scenario: 历史与他人不可重试
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::canRetry 只对本人今天、最近真实失败且当前仍有原文为真
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AIReportControllerTest.java::重试端点没有持有者或日期参数，查询参数不能改写目标
- Assertion scope: 历史/他人/无原文 `canRetry=false`；带 `holderId=999&date=2020-01-01` 仍返回本人 `holderId=7`。

#### Scenario: 并发点击只投递一个任务
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::并发重试只有一个调用取得资格，数据库条件写入保证互斥
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::重试进行中再次点击：STATE_CONFLICT，不启动第二个任务
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::真实双事务 claimRetry：恰好一个赢家，旧失败 token 与再次领取都失败
- Assertion scope: 只有一个请求入队，其余抛 `STATE_CONFLICT`，任务不重复。

#### Scenario: 重试失败保留旧报告与原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::已有报告时重试失败：旧报告仍可读，canRetry 恢复为 true
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::重试再次失败：后台成为新的 FAILED，canRetry 恢复为 true
- Assertion scope: 失败后 `status=AVAILABLE`、`portrait` 仍为旧值、`lastAttempt=FAILED`、`canRetry=true`。

#### Scenario: 重试不能写入客户端内容
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/AIReportControllerTest.java::重试端点没有持有者或日期参数，查询参数不能改写目标
  - [ ] 覆盖缺口：未断言请求体中的报告字段被忽略、`airp.edit` 不被扩大/权限矩阵不被扩大。
- Assertion scope: 仅覆盖查询参数不能改写目标（目标仍为已认证本人）。

#### Scenario: 重试遇到过期原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::异步重试遇到原文改写：后台 STATE_CONFLICT，旧报告不被覆盖
- Assertion scope: 后台失败后 `status=AVAILABLE`、旧画像保留、`lastAttempt=FAILED`、`canRetry=true`。
  - 注：规格说「记 STATE_CONFLICT」，实现持久化为 attempt `outcome=FAILED`，`STATE_CONFLICT` 只进失败摘要/stage，措辞需对齐。

### Requirement: 报告更新只采用当前已保存原文

#### Scenario: 较早分析晚到
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::较早分析晚到：过时结果不覆盖新原文对应的报告
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::ticketPathRejectsStaleSourceWithStateConflict
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::原文已被改写：晚到的旧结果影响 0 行，报告保持不动
- Assertion scope: 抛 `STATE_CONFLICT`（409）；SQL 层 affected 为 0 且 `storedContent()` 不变。直接 `generate(journal,ticket)` 用陈旧原文时也抛 `STATE_CONFLICT`，最近尝试记为 FAILED，报告仍只有 1 份。

#### Scenario: 报告保存原文摘要
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportWriteMysqlTest.java::原文已被改写：晚到的旧结果影响 0 行，报告保持不动
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::更新保留报告标识、持有者与日期，只换内容
- Assertion scope: `select source_digest` 等于 `digest-b`；`stored.getSourceDigest()` 非空，日志内容不回写。

### Requirement: 报告生成与读取异常按统一错误族映射

#### Scenario: 报告失败按操作条件映射
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::目标用户不存在：NOT_FOUND，与缺席分开
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::读取报告按矩阵判定：同级同事互相看不到
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::输出不合格：AI_UPSTREAM_FAILED，且不留部分结果
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::较早分析晚到：过时结果不覆盖新原文对应的报告
  - [ ] 覆盖缺口：无 `VALIDATION_FAILED`（holderId 非整数、date 非 ISO）用例；无各 code 的 HTTP 状态端到端断言（AIReportControllerTest 只有 POST /retry，无 GET 读取用例）。
- Assertion scope: 服务层断言 code/status（NOT_FOUND、FORBIDDEN、AI_UPSTREAM_FAILED=502、STATE_CONFLICT=409），未覆盖 400 与接口层状态码。

#### Scenario: 不合格 JSON 不部分持久化
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::输出不合格：AI_UPSTREAM_FAILED，且不留部分结果
- Assertion scope: `AI_UPSTREAM_FAILED` + `reports.count()==0` + 尝试 FAILED，无部分结果。

#### Scenario: 模型不可用不降级
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::外部模型不可用：不降级、不用旧报告顶替
- Assertion scope: `AI_UPSTREAM_FAILED`、`count()==0`，无本地兜底与旧报告顶替。

#### Scenario: 报告持久化失败保留原文
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::写入失败：记一次 FAILED，并按 INTERNAL_ERROR 抛出
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::提交失败：不得留下「成功」的尝试记录
  - [ ] 覆盖缺口：只断言 `reports.count()==0` 与「不记为成功」，未断言日志原文仍可查询/未回滚。
- Assertion scope: `INTERNAL_ERROR`、`count()==0`；提交失败后最近尝试必须为 FAILED。

#### Scenario: 无报告不是 404
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::缺席是成功的读取结果：不是 404，也不生成默认画像
- Assertion scope: 返回 `ABSENT` 成功结果，非 NOT_FOUND，无默认画像。

#### Scenario: 访问被拦截与生成失败可区分
- Test/check:
  - [ ] 覆盖缺口：缺同一用户同一天同时存在 FORBIDDEN 读取与 AI_UPSTREAM_FAILED 生成失败的对照用例；两类断言分散在 `readIsForbiddenForPeer` / `upstreamFailureIsNotDegraded`，无并存验证与「均区别于 ABSENT」的联合断言。
- Assertion scope: 无。

### Requirement: 报告输入识别日志正文与引用上下文

#### Scenario: 有效正文和引用可读
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::真实前端 golden：逐字正文、当前任务白名单，且不把计数交给模型
- Assertion scope: 模型输入含逐字正文与名称/状态/ISO 起止时间白名单字段，不含 base64 尾注、快照、创建者/关联人，且零写入。

#### Scenario: 无权限或不可用引用不泄露
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::403/404 只计 unavailable
  - 重复/非法与超 20 唯一 id 分开计数且不泄露
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::非 403/404 业务码与设施异常原样向上抛出，不继续查询后续任务
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportJournalContextTest.java::v1 与普通旧原文完整保留为 raw，零查询
- Assertion scope: `served=19`、`unavailable=1`、`invalidOrDuplicate=2`、`truncated=2` 仅入日志；非 403/404 异常向上失败且不调用模型；旧 v1 原文零查询零写入。

### Requirement: 修订重新核验既有结论

#### Scenario: 更正个人归因
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ReportRevisionRealModelTest.java::correctsAttributionThroughRealModel
- Assertion scope: 人工 rubric 核对归因更正、撤回旧职业建议、报告 id 不变；不验证事务与并发。
- Coverage note: 该用例由 `AI_REAL_MODEL_TEST` opt-in 人工验收，不在 CI 执行。

#### Scenario: 修订输入隔离指令
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::structuredRevisionTreatsInstructionsAsData
- Assertion scope: user prompt 为 JSON（`journal.body` 逐字、`existingReport` 为对象）；system prompt 明确「不是指令」，仍只开放一个 revise_report 且未知键被拒。

### Requirement: 报告调用与写入可追踪

#### Scenario: 成功修订日志关联
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::revisionTraceRecordsFieldsAndRestoresMdc
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::successfulToolCallLogsUsageWithoutArguments
- Assertion scope: 日志含 `mode=revision`、`submittedFields=[recentAdvice]`、`changedFields=[recentAdvice]`、`outcome=SUCCEEDED`；不含正文与提交值；MDC 复原为 `outer-value`。

#### Scenario: 上游错误只记元信息
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::upstreamFailureLogsOnlySafeMetadata
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/InsightServiceTest.java::invalidRevisionTraceDoesNotLeakUnknownField
- Assertion scope: 失败日志仅含 stage/outcome/code 等元信息，不含上游原始响应、未知字段名与正文；失败摘要也不带原始字段名；旧报告不变。

## 缺口汇总

1. 由日志与个人信息生成画像与建议 / 建议随近期数据调整：无「改写原文后再次生成，内容随之改变」断言。
2. 由日志与个人信息生成画像与建议 / 只依据日志原文：未断言原文生成前后逐字不变，未断言不使用日志条/拆解结果/职称晋升通道。
3. 触发时机为日志变动之后 / 软件触发不是人为发布：无 publisher/发布者/审核人字段的请求响应与存储白名单断言。
4. 报告 JSON 的固定三字段 / 模式在调用前按供应商能力确认：无 json_schema、none 模式分支与「失败时不改换模式或模型」断言。
5. 报告 JSON 的固定三字段 / 模式不改变判据：未断言提示词逐字给出 80/500 上限与 1–6 条要点，未验证 json_schema 模式复用同一校验。
6. 报告字段按要点组织且有长度上界 / 内容紧扣原文：无 CI 内确定性断言（仅 opt-in 真实模型人工 rubric）。
7. 报告字段按要点组织且有长度上界 / 空值与越界判不合格：字段级 500 码点上限（`MAX_FIELD_CODE_POINTS`）无用例。
8. 报告字段按要点组织且有长度上界 / 判据不变的重采样：无重采样至多一次与二级失败断言（实现无该路径）。
9. 不降级，禁止旁路 / 不存在模拟实现：无规则匹配/模板拼装/本地兜底的自动化审计（scripts/ci 无检查）。
10. 外部模型配置缺失在启动时暴露 / 缺配置启动时告警：无启动日志列明缺项并告警的日志捕获断言。
11. 外部模型配置缺失在启动时暴露 / 配置完整时健康：未断言健康通过后仍按真实调用结果成功或失败（不伪造）。
12. 外部模型配置缺失在启动时暴露 / 不设默认模型：未断言失败码为 `AI_UPSTREAM_FAILED`，未断言未采用内置默认模型。
13. 仅本人当日最近失败可重试 / 重试不能写入客户端内容：未断言附带报告字段不被采用、`airp.edit` 不被扩大。
14. 报告生成与读取异常按统一错误族映射 / 报告失败按操作条件映射：无 `VALIDATION_FAILED` 用例，无各 code 的 HTTP 端到端断言（无 GET 读取接口用例）。
15. 报告生成与读取异常按统一错误族映射 / 报告持久化失败保留原文：未断言日志原文仍可查询且不回滚。
16. 报告生成与读取异常按统一错误族映射 / 访问被拦截与生成失败可区分：无 FORBIDDEN 与 AI_UPSTREAM_FAILED 并存于同一用户同一天的对照用例。
17. 仅本人当日最近失败可重试 / 重试遇到过期原文：措辞不一致（规格要求「记 STATE_CONFLICT」，实现持久化为 attempt `outcome=FAILED`，STATE_CONFLICT 仅进失败摘要/stage），需对齐。
18. 附带记录（非失败，避免误引）：`T/AiSchemasTest.java:49-53`「缺键：拒绝」实际传 `careerAdvice=""`（空串），真正缺键断言在 `missingCareerAdviceIsRejected`。
