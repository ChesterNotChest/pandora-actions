# Design

## Context

当前 `employee_contract` 由 `pandora_server/src/resources/db/migration/V59__employee_contract.sql` 建立，只保存 `contract_id`、`user_id`、`attachment_object_key`、`contract_no`、`term_type`、`signed_on`、`starts_on`、`ends_on`、`disabled_at`、`created_at`、`updated_at`，没有月薪事实。`EmployeeContract`、`EmployeeContractDtos.Item`/`CreateRequest`、`EmployeeContractOperations.validateRequest`/`create`/`sameFacts`/`item` 与前端 `employee_contract_models.dart`、`employee_contract_controller.dart`、`employee_contract_pane.dart`、`backend_employee_contract_repository.dart` 都只覆盖这些字段；直接构造 `EmployeeContractDtos.CreateRequest` 的既有测试包括 `EmployeeContractBusinessDateTest.java`、`EmployeeContractHttpTest.java`、`EmployeeContractMysqlTest.java`、`SecurityFileTest.java`（helper 被 `file06AttachmentAllowed`/`file10UploadReceiptAndAttachmentBoundaries`/`file11DownloadHeadersAndDisguisedContent` 使用），加必填 `salary` 时需同步更新这些构造器/夹具。

合同附件已有凭据生命周期：`EmployeeContractModule/EmployeeContractAttachments.upload(actorId, userId, file)` 校验真实 PDF（20 MiB、PDFBox）写入 `employee-contracts/{userId}/{uuid}.pdf`，签发 HMAC-SHA256 v1 凭据（管理员、员工、对象、大小、SHA-256、签发/到期时刻，默认 1 小时）；`verify`/`requireObjectMatches` 在 `EmployeeContractService.create` 中使用。`EmployeeContractService` 的读写入口要求管理员 `mng:view/edit:ectr`，非管理员（含创始人）均拒绝；`EmployeeContractCleanupService` 按用户 Key 清理未引用对象。

外部模型由 `services/AIReportModule/ExternalModelClient.java` 承担：读取 `pandora.ai.base-url/api-key/model/max-tokens/response-format/connect-timeout-seconds/read-timeout-seconds`，`HttpClient` 调用 OpenAI 兼容 `/chat/completions`，错误映射 `AI_UPSTREAM_FAILED`；但 `buildRequestBody` 硬编码报告 schema 名 `pandora_ai_report` 和 `AiSchemas.JSON_SCHEMA`，`revise` 固定 `revise_report` 单工具，不能直接作为合同识别调用。前端管理端请求默认超时见 `pandora_actions/lib/core/api/backend_api.dart`（`requestTimeout = Duration(seconds: 30)`）；后端现有模型超时见 `application.yml` 的 `pandora.ai.connect-timeout-seconds`/`read-timeout-seconds`（默认 15/180 秒）。

附件同页弹窗预览由 `preview-employee-contract-inline` 提供共享入口 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})`（`pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart`）；本变更不新增/复制预览实现或 PDF 渲染器。

## Goals / Non-Goals

**Goals:**

- 新合同增加人民币月薪 `salary` 必填、大于 0、精确十进制口径，贯通后端 DTO/实体/服务、前端模型/表单/展示与既有测试构造器/夹具更新。
- 为既有合同上传凭据提供管理员专属 OCR + 语言模型识别端点，返回固定六字段候选 JSON；整次识别统一截止时间并在每页/模型前检查剩余预算，不设业务页数上限/截断；整体可解析时逐字段容错，无效字段为 `null`。
- 使浏览器识别调用通过实际 `requestTimeout` 参数覆盖后端总预算，复用现有超时配置，少新增配置。
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层，隔离报告与合同各自的 schema/提示词/解析；OCR 仅定义最小端口，供应商/收费选择待用户确认后再实现，不引入通用 agent 框架、同类多接口或无必要 `OCR_*` 配置。
- 为 `require-contract-on-employee-create` 与 `prefill-existing-employee-contracts` 提供后端接口、前端适配器与薪资基础。

**Non-Goals:**

- 旧测试合同采用清退后单向升级，人员及其他业务数据保留。
- 不决定 OCR 供应商/收费服务；在用户确认前不固定供应商、SDK 依赖、ECS RAM 策略或付费调用实现。
- 不实现已有员工上传后的自动预填/差异警告 UI（`prefill-existing-employee-contracts`）。
- 不实现新员工无 `userId` 上传凭据、新员工表单与原子创建（`require-contract-on-employee-create`）。
- 不新增/修改附件同页预览、PDF 渲染器、下载按钮或相关路由；不新增或扩展合同权限；不开放员工、创始人；不新增合同编辑接口。
- 不把识别结果落库、不建识别任务表/队列、不做本地 OCR 回退或模拟数据降级；不把 `ExternalModelClient` 改造成通用工具/多轮 agent 框架；自动化测试不调用真实付费 OCR/模型 API，不新增测试类/SPEC 检查器/CI 门禁。

## Decisions

### D1 月薪口径与旧测试合同单向清退

**已确认口径。** 新合同请求、详情/分页项与前端表单使用 JSON 字符串字段 `salary`（人民币月薪），最多 16 位整数与 2 位小数，采用与 `CustomerOperations.amount` 一致的无前导零十进制正则 `^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$`，`BigDecimal.setScale(2, RoundingMode.UNNECESSARY)` 后必须 `> 0`；规范化两位小数字符串返回。非法/缺失/0/负数/科学计数法/超界抛 `BusinessException.invalid("salary", "月薪必须大于 0，最多 16 位整数和 2 位小数")`。

**实体、DTO、服务。** `schema/EmployeeContract.java` 增加 `BigDecimal salary` 与构造参数/getter（`@Column(name = "salary", nullable = false, precision = 18, scale = 2)`）；`requests/EmployeeContractDtos.java` 的 `Item` 增加 `String salary`，`CreateRequest` 增加必填 `String salary`，`EmployeeContractOperations.validateRequest` 校验并传入实体构造，`sameFacts` 纳入规范化金额比较，`item()` 输出两位小数字符串；审计快照不扩展敏感薪资/身份字段。既有 `signed_on/starts_on/ends_on` 保持 SQL `DATE`/`LocalDate`，不改时间戳。

**单向迁移。** 用户已明确测试数据可舍弃、采用单向迁移。新增 `pandora_server/src/resources/db/migration/V68__employee_contract_salary.sql`：

```sql
DELETE FROM employee_contract;
ALTER TABLE employee_contract
    ADD COLUMN salary DECIMAL(18,2) NOT NULL COMMENT '人民币月薪' AFTER ends_on,
    ADD CONSTRAINT ck_employee_contract_salary CHECK (salary > 0);
```

清退范围为旧测试合同记录，人员及其他业务表保留。旧附件由已有未引用对象清理路径处理；迁移专注合同表升级。升级后的合同统一具有正月薪，前端严格读取字符串。扩展既有 `EmployeeContractMysqlTest::salaryMigrationClearsLegacyContracts`，用升级前合同表和旧测试行执行此迁移，断言旧行清退、人员记录保留、金额列精度及非空/正数约束生效。

**前端。** `employee_contract_models.dart` 的 `EmployeeContract` 增加必填 `String salary`（`fromJson` 严格读取字符串，`copyWith`/`==`/`hashCode` 保留），`EmployeeContractDraft` 增加 `String salary`（默认 `''`），`EmployeeContractField.salary`；把可复用的合同草稿/PDF/月薪校验静置于模型文件中的 `EmployeeContractRules` 供后续首合同表单复用。`backend_employee_contract_repository.dart` 创建提交 `salary` 规范两位小数字符串并读取返回；`employee_contract_controller.dart` 增加 `updateSalary` 与提交前规范化；`employee_contract_pane.dart` 详情增加 `_FactRow(label: '月薪（人民币元）', value: contract.salary)`，新建表单增加 `PaperTextField`（key `employee-contract-salary`，标签“月薪（人民币元）”，不填默认月薪），字段错误映射 `salary`。已提交合同保持只读无编辑入口。契约通过实现阶段现有导出/刷新流程更新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json`、`pandora_actions/lib/core/api/generated/`，禁止手改生成文件。

### D2 OCR 供应商候选调研（待用户确认，最小端口设计）

**状态：供应商与收费服务未决，以下仅为候选调研资料，不作为已定实现或部署依赖。** 候选调研基于阿里云官方文档（未调用付费 API）：
- 候选 A（同步逐页 OCR）：[RecognizeAllText - OCR统一识别](https://help.aliyun.com/zh/ocr/developer-reference/api-ocr-api-2021-07-07-recognizealltext) 支持 PNG/JPG/JPEG/BMP/GIF/TIFF/WebP/PDF；图片二进制最大 10MB、尺寸 15–8192 像素、长宽比小于 50；`Url` 与 `body` 二选一，`Type` 必选（`General`/`Advanced`）；返回 JSON `Data.Content`/`Data.SubImages[].BlockInfo.BlockDetails` 等；`PageNo` 仅对混贴票证/发票等部分 `Type` 支持，`General`/`Advanced` 未列 `PageNo`，不能假设一次 PDF 请求自动识别多页；授权动作为 `ocr:RecognizeAllText`，系统策略 `AliyunOCRFullAccess` 更宽。[RecognizeGeneral](https://help.aliyun.com/zh/ocr/developer-reference/api-ocr-api-2021-07-07-recognizegeneral) 明确暂不支持 PDF。若采用此候选，需配合既有 PDFBox 逐页渲染图片并把页图片发送 OCR；会产生按页计费，收费/配额需用户确认。
- 候选 B（异步文档解析）：[RecognizeDocumentStructure](https://help.aliyun.com/zh/ocr/developer-reference/api-ocr-api-2021-07-07-recognizedocumentstructure) 将 PDF 指向 [文档智能解析 DocStructure](https://help.aliyun.com/zh/document-mind/developer-reference/docstructure)；该异步接口支持 PDF/Word（单文档 1000 页/100MB，建议 10 秒轮询、最长 120 分钟、结果保留 24 小时），会引入额外产品/SDK 与异步任务状态，需用户确认是否选择。
- 凭证候选：[RAM 身份与权限管理](https://help.aliyun.com/zh/ocr/security-and-compliance/use-ram-for-access-control/) 与 [为 ECS 实例授予实例 RAM 角色](https://help.aliyun.com/zh/ecs/user-guide/attach-an-instance-ram-role-to-an-ecs-instance) 说明 ECS 元数据获取 STS 临时凭证及 `credentials-java`（≥0.3.10，项目为 1.0.8）；仅当用户确认选择阿里云 OCR 后才补相应角色策略/依赖，不在当前计划固定具体实现类名、SDK 版本、RAM policy 或部署变更。已停止维护的视觉智能 `RecognizePdf`（≤5 页/10MB）不作为候选。
- 无论最终供应商为何，识别业务只依赖 `services/EmployeeContractModule/ContractOcrClient.java` 单端口：`String extractText(byte[] pdfBytes, Instant deadline)`；供应商适配器在确认后单独实现并注入，测试使用 fake `ContractOcrClient`，不触达真实付费服务。不增加 `OcrProperties`、`*Caller`/`*Recognizer` 等同类多接口或 `OCR_*` 环境变量。

### D3 最小共享模型 HTTP 技术层、统一截止时间与逐字段容错

**共享模型层。** 新增 `services/shared/ai/OpenAiCompatibleModelClient.java` 一个类，抽取 `ExternalModelClient` 与报告 schema 无关的技术部分：
- 复用构造参数与配置（`pandora.ai.base-url/api-key/model/max-tokens/response-format/connect-timeout-seconds/read-timeout-seconds`）、`HttpClient`、`missingConfiguration()`、`configured()`、启动缺项告警（只列配置名，不输出密钥/端点）、HTTP 发送、非 2xx/超时/中断/`finish_reason=length`/空 `content` 映射 `AI_UPSTREAM_FAILED`、成功只返回 `choices[0].message.content`（不取 `reasoning_content`）、元信息白名单日志（沿用 `ai_model_result` 字段，不含 prompt/响应正文/识别字段/OCR 文本）。
- 提供：`completeJson(systemPrompt, userPrompt, schemaName, schemaJson, Duration timeout)`（按配置拼 `response_format`，`json_schema` 使用调用方 schema，HTTP 请求使用传入的剩余预算超时）与 `completeSingleTool(...)`（单次请求、恰好一个工具调用、无工具循环/多工具编排，供报告修订复用）。
- `ExternalModelClient` 保留公开方法 `complete`/`revise`/`missingConfiguration`/`configured`/`buildRequestBody`/`extractRevisionArguments` 行为，委托共享层并继续使用 `AiSchemas.JSON_SCHEMA`/`pandora_ai_report` 与 `revise_report` 工具；`AiConfigurationHealthIndicator` 与既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 回归，`backend--ai-report` 规格行为不变。

**合同识别编排与统一截止时间。** `services/EmployeeContractModule/EmployeeContractRecognition.java` 单类承担提示词、六键 `JSON_SCHEMA`、解析与编排：
- 注入 `ContractOcrClient`、`OpenAiCompatibleModelClient`、`Clock` 与现有 `@Value("${pandora.ai.read-timeout-seconds:180}") long aiReadTimeoutSeconds`（复用当前超时配置，不新增识别专用超时/页数/截断配置）。
- `recognize(byte[] pdfBytes)`：`Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180))` 作为整次唯一截止时间；调用 `ocr.extractText(pdfBytes, deadline)`。OCR 适配器必须在每页渲染/调用前检查剩余预算，将单页调用 timeout 限制在剩余预算内；空白页/无文字页跳过继续其它页，不截断文本、不设页数上限；剩余预算不足或单页超时/失败立即抛 `AI_UPSTREAM_FAILED`，不再发起后续 OCR 页。OCR 返回后、调用模型前再次检查 `remaining = Duration.between(clock.instant(), deadline)`；`remaining` 非正或不足则不调用模型直接失败；否则 `model.completeJson(..., "employee_contract_recognition", EmployeeContractRecognition.JSON_SCHEMA, remaining)`，模型请求超时取 `min(现有模型请求超时, remaining)`；任何超时/异常均不再发起后续调用。
- 六键固定 `idCard`、`name`、`phone`、`startsOn`、`endsOn`、`salary`；提示词要求只输出这个 JSON 对象、缺失/不确定给 `null`、不得猜测，不附加字段长度限制。解析步骤：先整体解析 raw（重复键检测）；仅当 raw 非 JSON、整体不可解析或顶层不是对象时抛 `AI_UPSTREAM_FAILED`。整体可解析后逐字段独立取值：缺失、`null`、非字符串、空串/空白 → `null`；`startsOn`/`endsOn` 仅严格 `yyyy-MM-dd` 有效否则该字段 `null`；`salary` 仅符合正金额十进制规则（最多 16 位整数与 2 位小数、>0）有效并规范两位小数否则该字段 `null`；`idCard`/`name`/`phone` 仅 trim 后非空即返回，不校验格式、不新增长度上限；未知键忽略。任一字段无效不得使整份识别失败，其余合法字段照常返回；六字段全为 null 时也返回 200 全 null 供管理员手填。整个解析/识别无数据库写入、无锁、无审计，不记录敏感内容。

### D4 识别端点、浏览器超时参数与前端适配

- `EmployeeContractController` 新增 `POST /api/users/{userId}/employee-contract-recognitions`（operationId `employeeContractRecognition`），请求 `EmployeeContractDtos.RecognitionRequest(String uploadReceipt)`，返回 `ApiResponse<EmployeeContractDtos.Recognition(String idCard, String name, String phone, LocalDate startsOn, LocalDate endsOn, String salary)>`。
- `EmployeeContractService.recognize(UserFact actor, long userId, String uploadReceipt)` **不加 `@Transactional`**：`permissions.require(actor, edit, ectr, ownedBy(actor))`（管理员 `mng:edit:ectr`，不扩展权限）→ `operations.requireTargetUser(userId)`（短只读）→ `attachments.verify(uploadReceipt, actor.id(), userId)`（HMAC/时效，字段错误 `uploadReceipt`）→ `attachments.readVerified(uploaded)`（新增方法，读取 OSS 并校验大小/SHA-256，`requireObjectMatches` 复用/委托它；OSS 网络读取期间无事务/行锁）→ `recognition.recognize(bytes)`。识别不持久化、不消耗凭据，有效期内可重试，过期返回 400。错误映射沿用现有：权限 401/403；凭据/对象不符 400 `VALIDATION_FAILED` `error.fields.uploadReceipt`；OCR/模型/存储上游/超时 502 `AI_UPSTREAM_FAILED`；不新增错误码。日志只记元数据，不记 OCR 文本、字段、凭据或对象 Key。
- 前端实际接口超时参数：`pandora_actions/lib/admin/features/api/admin_api.dart` 的 `AdminApi.invoke(request, {Duration? requestTimeout})`、`core/api/backend_api.dart` 的 `BackendApi.invoke(request, {Duration? requestTimeout})` 与 `admin_backend_dependencies.dart` 的 `_BackendAdminApi.invoke`、`admin/features/audit/api/backend_audit_repository.dart` 的 `_BackendApiAdminApi.invoke` 增加可选 `requestTimeout` 参数（缺省沿用实例现有 `requestTimeout`）；`BackendApi.invoke` 用 `requestTimeout ?? this.requestTimeout` 包裹 `.timeout(...)`。`BackendEmployeeContractRepository.recognizeContract` 显式传 `requestTimeout: const Duration(seconds: 180)`（前端上限固定 180 秒，后端总预算为现有配置与 180 秒的较小值，覆盖配置调整后的预算），并在 `pandora_actions/test/api_admin/support/test_admin_api.dart` 转发/记录 `lastRequestTimeout` 供既有适配器测试断言实际传参。
- 前端 API 基础：`EmployeeContractRepository` 增加 `Future<EmployeeContractRecognition> recognizeContract({required String userId, required String uploadReceipt})`；`EmployeeContractRecognition` 六字段可空模型；`BackendEmployeeContractRepository` 调用刷新后的生成客户端并解析响应（畸形响应报 `malformedResponse`），`UnavailableEmployeeContractRepository` 显式失败；本变更不改合同窗格识别交互，也不实现附件预览（由 `preview-employee-contract-inline` 共享入口提供）。

### D5 测试落点（仅既有测试文件扩展与场景映射）

- 后端既有文件：`pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java`（`salaryPersistedAndReturned`、`salaryValidationRejects`）；`EmployeeContractHttpTest.java`（`salaryValidationAndProjection`、`salaryValidationRejects`、`recognitionReturnsSixFieldsAndNulls`、`recognitionEndpointRequiresAdminAndValidReceipt`、`recognitionOcrFailureDoesNotCallModel`、`recognitionUpstreamFailureKeepsReceipt`、`recognitionModelFailureReturnsUpstreamError`、`recognitionDeadlineStopsBeforeNextPageOrModel`、`recognitionExternalCallsHoldNoTransactionOrLock`（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，用 `@TestConfiguration`/fake `ContractOcrClient` 与模型替身注入、独立连接观测，不置于类事务内）、`recognitionLogsExcludeSensitiveContent`）；`EmployeeContractOssTest.java`（`readVerifiedChecksObjectSizeAndDigest`）；既有 `EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders`、`SecurityFileTest.java` helper（被 `file06AttachmentAllowed`/`file10UploadReceiptAndAttachmentBoundaries`/`file11DownloadHeadersAndDisguisedContent` 使用）、`EmployeeContractHttpTest`/`EmployeeContractMysqlTest` 既有构造器与夹具同步补 `salary`；既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 作为共享层回归。识别业务全部通过替身，不新增测试类或付费调用；逐字段无效归 `null` 规则通过 `recognitionReturnsSixFieldsAndNulls`/`recognitionModelFailureReturnsUpstreamError` 扩展覆盖，不增加字段长度测试。
- 前端既有文件：`pandora_actions/test/admin/personnel/employee_contract_controller_test.dart`（`月薪校验与两位小数规范化提交`、`非法月薪阻断创建且保留草稿`）、`employee_contract_pane_test.dart`（`合同详情展示月薪且无编辑控件`、`非法月薪就近提示不请求`）、`pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart`（`创建合同提交 salary 两位小数`、`识别请求发送 receipt 并解析六字段空值`、`识别调用显式传递requestTimeout预算`）；`pandora_actions/test/api_admin/support/test_admin_api.dart` 扩展记录 `requestTimeout`。
- 契约：实现阶段沿用现有 `python scripts/ci/check_contract.py --refresh` 刷新生成物并评审，不新增 SPEC 检查器或 CI 门禁。

## Risks / Trade-offs

- **OCR 服务待确认**：供应商及收费方案确定后固定 SDK、RAM 权限及适配器；合同薪资迁移已按旧测试合同清退确定。
- **预算与收费调用边界**：整次识别共享唯一截止时间（后端总预算为 `min(pandora.ai.read-timeout-seconds, 180秒)`），每页/模型前检查剩余并按剩余设调用超时；预算耗尽立即失败且不再发起后续 OCR/模型调用，避免客户端 30 秒默认超时后服务端继续逐页计费；不设业务页数上限/截断，空页跳过；浏览器识别调用显式传 `requestTimeout` 与后端预算一致，不新增识别专用配置。
- **逐字段容错**：整体 JSON 不可解析才整单失败，单字段无效置 `null` 保留其余正确字段，管理员手填；不增加不必要字段长度/格式校验，避免为了坏字段整份失败。
- **共享模型层回归**：抽取 `ExternalModelClient` 必须保持既有报告请求体、schema、工具、日志白名单和错误码，以现有 `AIReportTest` 回归；共享层只做一次 HTTP 请求，无 agent 框架。
- **隐私与外部传输**：OCR/模型调用会把合同文本与个人信息发送到用户确认的外部服务；仅管理员 `mng:edit:ectr` 可调用、日志脱敏、不落库、不自动写入；管理员确认后手工提交合同。
- **测试边界**：所有识别测试通过 fake OCR/模型替身，不触达真实付费 API；非事务识别验证显式方法级 `NOT_SUPPORTED`，不依赖类级测试事务；既有合同构造器/夹具统一同步，不保留绕过 `salary` 校验的兼容构造入口。

实际受影响的 API 实现还包括审计适配器 `_BackendApiAdminApi`，需同步转发可选超时；月薪构造夹具还包括 `pandora_actions/test/admin/personnel/support/fake_employee_contract_repository.dart`，同步补入合法月薪并运行既有人员/合同用例。前端保持 180 秒识别请求上限，后端采用现有模型读取配置与 180 秒的较小值；共享模型层的报告调用继续使用原配置。
