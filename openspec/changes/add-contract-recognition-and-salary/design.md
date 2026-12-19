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
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层，隔离报告与合同各自的 schema/提示词/解析；OCR 使用阿里云独立 OCR 文字识别 `RecognizeAllText`（`Type=Advanced`，非百炼视觉模型）的最小 `ContractOcrClient` 端口 + `AliyunContractOcrClient` 单适配器，不引入通用 agent 框架、同类多接口或无必要 `OCR_*` 配置；模型继续复用现有 `AI_MODEL`，不擅改模型或增加模型覆盖配置。
- 为 `require-contract-on-employee-create` 与 `prefill-existing-employee-contracts` 提供后端接口、前端适配器与薪资基础。

**Non-Goals:**

- 旧测试合同采用清退后单向升级，人员及其他业务数据保留。
- 不引入其它 OCR 供应商或百炼视觉模型、不新增 `OcrProperties`/多层 Caller/业务页数阈值/备份表；不修改模型名（继续使用现有 `AI_MODEL`），不增加模型覆盖配置。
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

### D2 阿里云独立 OCR（RecognizeAllText Type=Advanced）最小实现

**已定方案。** 使用阿里云独立 OCR 文字识别 `RecognizeAllText` 接口，`Type=Advanced`，不使用百炼视觉模型；官方文档 [RecognizeAllText - OCR统一识别](https://help.aliyun.com/zh/ocr/developer-reference/api-ocr-api-2021-07-07-recognizealltext) 明确支持 PNG/JPG/JPEG/BMP/GIF/TIFF/WebP/PDF、图片二进制最大 10MB、尺寸 15–8192 像素、长宽比小于 50，返回 `Data.Content`/`Data.SubImages[].BlockInfo.BlockDetails[].BlockContent` 等；`General`/`Advanced` 未列 `PageNo`，因此不直接把多页 PDF 交给单次请求，而是复用既有 PDFBox 逐页渲染后逐页调用 `RecognizeAllText`（`Type=Advanced`）。授权动作为 `ocr:RecognizeAllText`。

**最小文件与依赖。**
- 新增 `services/EmployeeContractModule/ContractOcrClient.java` 单端口：`String extractText(byte[] pdfBytes, Instant deadline)`。
- 新增同包 `AliyunContractOcrClient.java` 单适配器实现该端口；不增加 `OcrProperties`、`*Caller`/`*Recognizer` 等同类多接口或 `OCR_*` 环境变量。
- `pandora_server/pom.xml` 新增固定依赖 `com.aliyun:ocr_api20210707:3.1.3`。已查询 Maven Central 元数据确认 3.1.3 为当前 latest/release（POM 声明 `tea` 1.3.1、`tea-openapi` 0.3.8、`tea-util` 0.2.23、`openapiutil` 0.2.2、`endpoint-util` 0.0.7）；项目已有直接依赖 `com.aliyun:tea:1.4.3`（满足 `credentials-java:1.0.8` 的 `[1.2.0,2.0.0)` 约束并覆盖 OCR SDK 传递的 1.3.1）与 `push20160801:2.1.10`（传递 `tea-openapi` 0.3.20、`tea-util` 0.2.28、`endpoint-util` 0.0.8，均不低于 OCR SDK 声明版本），无需额外版本锁定或降级；SDK 以 Java 7 目标编译，兼容项目 Java 17。实现后以既有 Maven 编译/测试验证解析结果。
- 凭证复用现有 ECS 实例 RAM 角色路径（同 `EmasNotificationPushAdapter`）：`EcsRamRoleCredentialProvider.builder()`（角色名复用既有 `pandora.oss.role-name` 配置值，为空则由 ECS 元数据自动发现；不新增 `OCR_*` 或 AccessKey 配置）→ `new com.aliyun.credentials.Client(provider)` → `new com.aliyun.ocr_api20210707.Client(new com.aliyun.teaopenapi.models.Config().setCredential(credentials).setEndpoint("ocr-api.cn-hangzhou.aliyuncs.com").setRegionId("cn-hangzhou").setConnectTimeout(...).setReadTimeout(...))`；客户端构造不发起网络，运行时凭证/权限不可用映射 `AI_UPSTREAM_FAILED`，无静态 AccessKey 回退。SDK 连接/读取超时复用现有 `pandora.ai.connect-timeout-seconds`/`read-timeout-seconds` 作为上限，凭证元数据请求使用必要短超时常量，不新增识别专用配置。
- 部署：沿用现有 ECS 实例 RAM 角色（`PandoraEcs`）并新增最小权限策略 `{"Version":"1","Statement":[{"Effect":"Allow","Action":"ocr:RecognizeAllText","Resource":"*"}]}`；容器需访问 ECS 元数据服务与 `ocr-api.cn-hangzhou.aliyuncs.com`；不新增长期 AK 或 `OCR_*` 环境变量。

**逐页渲染与预算。**
- `extractText(byte[] pdfBytes, Instant deadline)` 使用 `Loader.loadPDF(pdfBytes)` 与 `new PDFRenderer(doc)` 遍历**所有**页面（不设业务页数上限）：每页渲染前检查 `deadline` 剩余预算，不足即抛 `ApiErrors.upstreamFailed` 并停止；渲染为 JPEG（RGB），按官方约束保证单页文件 ≤10MB、宽高 15–8192、长宽比 <50，超限时降低 DPI/JPEG 质量（仍不满足则该页上游失败，不伪造文字）；不截断文本。
- 每页请求构造 `new RecognizeAllTextRequest().setType("Advanced").setBody(new ByteArrayInputStream(jpegBytes))`，通过 `client.recognizeAllTextWithOptions(request, runtimeOptions)` 调用；`RuntimeOptions` 设置 `autoretry=false`、`maxAttempts=1`，`connectTimeout`/`readTimeout` 取 `min(客户端既有超时上限, 当前剩余预算毫秒)`，避免超时后继续付费调用。
- 响应解析：校验 `response != null`、`statusCode == 200`、`body != null` 且无错误 `code`/`message`；取 `RecognizeAllTextResponseBody.RecognizeAllTextResponseBodyData data = body.getData()`。优先取 `data.getContent()` 作为本页文本；为空时按顺序遍历 `data.getSubImages()` → `sub.getBlockInfo().getBlockDetails()` → `block.getBlockContent()` 以换行拼接；仍为空视为空白页跳过并继续下一页。所有页均无文字时抛 `ApiErrors.upstreamFailed("合同识别未取得文字内容")`；跨页文本按页序以换行拼接返回，不截断。
- 失败映射：凭证/元数据/权限失败、`TeaException`（提取只读 `requestId`/错误码/HTTP 状态）、超时、响应非 200、图片约束不可满足、SDK 异常统一映射 `ApiErrors.upstreamFailed("合同 OCR 识别失败")`（HTTP 502 `AI_UPSTREAM_FAILED`）；日志仅记录页序号/总页数/耗时/requestId/错误码/HTTP 状态元数据，不记录图片、OCR 文本、识别字段或凭据。既有测试通过测试配置注入 fake `ContractOcrClient`，不调用真实付费 OCR，不新增测试类。

### D3 最小共享模型 HTTP 技术层、统一截止时间与逐字段容错

**共享模型层。** 新增 `services/shared/ai/OpenAiCompatibleModelClient.java` 一个类，抽取 `ExternalModelClient` 与报告 schema 无关的技术部分：
- 复用构造参数与配置（`pandora.ai.base-url/api-key/model/max-tokens/response-format/connect-timeout-seconds/read-timeout-seconds`）、`HttpClient`、`missingConfiguration()`、`configured()`、启动缺项告警（只列配置名，不输出密钥/端点）、HTTP 发送、非 2xx/超时/中断/`finish_reason=length`/空 `content` 映射 `AI_UPSTREAM_FAILED`、成功只返回 `choices[0].message.content`（不取 `reasoning_content`）、元信息白名单日志（沿用 `ai_model_result` 字段，不含 prompt/响应正文/识别字段/OCR 文本）。
- 提供：`completeJson(systemPrompt, userPrompt, schemaName, schemaJson, Duration timeout)`（按配置拼 `response_format`，`json_schema` 使用调用方 schema，HTTP 请求使用传入的剩余预算超时）与 `completeSingleTool(...)`（单次请求、恰好一个工具调用、无工具循环/多工具编排，供报告修订复用）。
- `ExternalModelClient` 保留公开方法 `complete`/`revise`/`missingConfiguration`/`configured`/`buildRequestBody`/`extractRevisionArguments` 行为，委托共享层并继续使用 `AiSchemas.JSON_SCHEMA`/`pandora_ai_report` 与 `revise_report` 工具；`AiConfigurationHealthIndicator` 与既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 回归，`backend--ai-report` 规格行为不变。

**合同识别编排与统一截止时间。** `services/EmployeeContractModule/EmployeeContractRecognition.java` 单类承担提示词、六键 `JSON_SCHEMA`、解析与编排：
- 注入 `ContractOcrClient`、`OpenAiCompatibleModelClient`、`Clock` 与现有 `@Value("${pandora.ai.read-timeout-seconds:180}") long aiReadTimeoutSeconds`（复用当前超时配置，不新增识别专用超时/页数/截断配置）。模型继续使用现有 `pandora.ai.*` 配置（含 `AI_MODEL`），本变更不修改模型名、不改为其它模型/DeepSeek 版本或增加模型覆盖配置。
- `recognize(byte[] pdfBytes)`：`Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180))` 作为整次唯一截止时间；调用 `ocr.extractText(pdfBytes, deadline)`。OCR 适配器必须在每页渲染/调用前检查剩余预算，将单页调用 timeout 限制在剩余预算内；空白页/无文字页跳过继续其它页，不截断文本、不设页数上限；剩余预算不足或单页超时/失败立即抛 `AI_UPSTREAM_FAILED`，不再发起后续 OCR 页。OCR 返回后、调用模型前再次检查 `remaining = Duration.between(clock.instant(), deadline)`；`remaining` 非正或不足则不调用模型直接失败；否则 `model.completeJson(..., "employee_contract_recognition", EmployeeContractRecognition.JSON_SCHEMA, remaining)`，模型请求超时取 `min(现有模型请求超时, remaining)`；任何超时/异常均不再发起后续调用。
- 六键固定 `idCard`、`name`、`phone`、`startsOn`、`endsOn`、`salary`；提示词要求只输出这个 JSON 对象、缺失/不确定给 `null`、不得猜测，不附加字段长度限制。解析步骤：先整体解析 raw（重复键检测）；仅当 raw 非 JSON、整体不可解析或顶层不是对象时抛 `AI_UPSTREAM_FAILED`。整体可解析后逐字段独立取值：缺失、`null`、非字符串、空串/空白 → `null`；`startsOn`/`endsOn` 仅严格 `yyyy-MM-dd` 有效否则该字段 `null`；`salary` 仅符合正金额十进制规则（最多 16 位整数与 2 位小数、>0）有效并规范两位小数否则该字段 `null`；`idCard`/`name`/`phone` 仅 trim 后非空即返回，不校验格式、不新增长度上限；未知键忽略。任一字段无效不得使整份识别失败，其余合法字段照常返回；六字段全为 null 时也返回 200 全 null 供管理员手填。整个解析/识别无数据库写入、无锁、无审计，不记录敏感内容。

### D4 识别端点、浏览器超时参数与前端适配

- `EmployeeContractController` 新增 `POST /api/users/{userId}/employee-contract-recognitions`（operationId `employeeContractRecognition`），请求 `EmployeeContractDtos.RecognitionRequest(String uploadReceipt)`，返回 `ApiResponse<EmployeeContractDtos.Recognition(String idCard, String name, String phone, LocalDate startsOn, LocalDate endsOn, String salary)>`。
- `EmployeeContractService.recognize(UserFact actor, long userId, String uploadReceipt)` **不加 `@Transactional`**：`permissions.require(actor, edit, ectr, ownedBy(actor))`（管理员 `mng:edit:ectr`，不扩展权限）→ `operations.requireTargetUser(userId)`（短只读）→ `attachments.verify(uploadReceipt, actor.id(), userId)`（HMAC/时效，字段错误 `uploadReceipt`）→ `attachments.readVerified(uploaded)`（新增方法，读取 OSS 并校验大小/SHA-256，`requireObjectMatches` 复用/委托它；OSS 网络读取期间无事务/行锁）→ `recognition.recognize(bytes)`。识别不持久化、不消耗凭据，有效期内可重试，过期返回 400。错误映射沿用现有：权限 401/403；凭据/对象不符 400 `VALIDATION_FAILED` `error.fields.uploadReceipt`；OCR/模型/存储上游/超时 502 `AI_UPSTREAM_FAILED`；不新增错误码。日志只记元数据，不记 OCR 文本、字段、凭据或对象 Key。
- 前端实际接口超时参数：`pandora_actions/lib/admin/features/api/admin_api.dart` 的 `AdminApi.invoke(request, {Duration? requestTimeout})`、`core/api/backend_api.dart` 的 `BackendApi.invoke(request, {Duration? requestTimeout})` 与 `admin_backend_dependencies.dart` 的 `_BackendAdminApi.invoke`、`admin/features/audit/api/backend_audit_repository.dart` 的 `_BackendApiAdminApi.invoke` 增加可选 `requestTimeout` 参数（缺省沿用实例现有 `requestTimeout`）；`BackendApi.invoke` 用 `requestTimeout ?? this.requestTimeout` 包裹 `.timeout(...)`。`BackendEmployeeContractRepository.recognizeContract` 显式传 `requestTimeout: const Duration(seconds: 180)`（前端上限固定 180 秒，后端总预算为现有配置与 180 秒的较小值，覆盖配置调整后的预算），并在 `pandora_actions/test/api_admin/support/test_admin_api.dart` 转发/记录 `lastRequestTimeout` 供既有适配器测试断言实际传参。
- 前端 API 基础：`EmployeeContractRepository` 增加 `Future<EmployeeContractRecognition> recognizeContract({required String userId, required String uploadReceipt})`；`EmployeeContractRecognition` 六字段可空模型；`BackendEmployeeContractRepository` 调用刷新后的生成客户端并解析响应（畸形响应报 `malformedResponse`），`UnavailableEmployeeContractRepository` 显式失败；本变更不改合同窗格识别交互，也不实现附件预览（由 `preview-employee-contract-inline` 共享入口提供）。

### D5 测试落点（仅既有测试文件扩展与场景映射）

- 后端既有文件：`pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java`（`salaryPersistedAndReturned`、`salaryValidationRejects`、`salaryMigrationClearsLegacyContracts`）；`EmployeeContractHttpTest.java`（`salaryValidationAndProjection`、`salaryValidationRejects`、`recognitionReturnsSixFieldsAndNulls`、`recognitionEndpointRequiresAdminAndValidReceipt`、`recognitionOcrFailureDoesNotCallModel`、`recognitionUpstreamFailureKeepsReceipt`、`recognitionModelFailureReturnsUpstreamError`、`recognitionDeadlineStopsBeforeNextPageOrModel`、`recognitionExternalCallsHoldNoTransactionOrLock`（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，用 `@TestConfiguration`/fake `ContractOcrClient` 与模型替身注入、独立连接观测，不置于类事务内）、`recognitionLogsExcludeSensitiveContent`）；`EmployeeContractOssTest.java`（`readVerifiedChecksObjectSizeAndDigest`）；既有 `EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders`、`SecurityFileTest.java` helper（被 `file06AttachmentAllowed`/`file10UploadReceiptAndAttachmentBoundaries`/`file11DownloadHeadersAndDisguisedContent` 使用）、`EmployeeContractHttpTest`/`EmployeeContractMysqlTest` 既有构造器与夹具同步补 `salary`；既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 作为共享层回归。阿里云 OCR 适配器不新增独立测试类/真实调用，识别业务全部通过既有测试文件内的 fake `ContractOcrClient` 与模型替身覆盖；`recognitionReturnsSixFieldsAndNulls`/`recognitionModelFailureReturnsUpstreamError` 覆盖逐字段无效归 `null`，不增加字段长度测试。
- 前端既有文件：`pandora_actions/test/admin/personnel/employee_contract_controller_test.dart`（`月薪校验与两位小数规范化提交`、`非法月薪阻断创建且保留草稿`）、`employee_contract_pane_test.dart`（`合同详情展示月薪且无编辑控件`、`非法月薪就近提示不请求`）、`pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart`（`创建合同提交 salary 两位小数`、`识别请求发送 receipt 并解析六字段空值`、`识别调用显式传递requestTimeout预算`）；`pandora_actions/test/api_admin/support/test_admin_api.dart` 扩展记录 `requestTimeout`。
- 契约：实现阶段沿用现有 `python scripts/ci/check_contract.py --refresh` 刷新生成物并评审，不新增 SPEC 检查器或 CI 门禁。

## Risks / Trade-offs

- **OCR 供应商与权限**：固定使用阿里云独立 OCR `RecognizeAllText`（`Type=Advanced`），部署需给现有 ECS RAM 角色增加 `ocr:RecognizeAllText` 并开放元数据/OCR 端点网络；SDK 版本 3.1.3 与现有 Alibaba 依赖栈兼容，识别失败统一 `AI_UPSTREAM_FAILED`，测试用 fake 端口不触达付费 API。
- **预算与收费调用边界**：整次识别共享唯一截止时间（后端总预算为 `min(pandora.ai.read-timeout-seconds, 180秒)`，前端上限 180 秒），每页/模型前检查剩余并按剩余设调用超时（SDK `RuntimeOptions` 不重试/仅单次尝试）；预算耗尽立即失败且不再发起后续 OCR/模型调用，避免客户端默认超时后服务端继续逐页计费；不设业务页数上限/截断，空页跳过；浏览器识别调用显式传 `requestTimeout` 与后端预算一致，不新增识别专用配置。模型继续复用现有 `AI_MODEL`，不擅改模型。
- **逐字段容错**：整体 JSON 不可解析才整单失败，单字段无效置 `null` 保留其余正确字段，管理员手填；不增加不必要字段长度/格式校验，避免为了坏字段整份失败。
- **共享模型层回归**：抽取 `ExternalModelClient` 必须保持既有报告请求体、schema、工具、日志白名单和错误码，以现有 `AIReportTest` 回归；共享层只做一次 HTTP 请求，无 agent 框架。
- **隐私与外部传输**：OCR/模型调用会把合同文本与个人信息发送到用户确认的外部服务；仅管理员 `mng:edit:ectr` 可调用、日志脱敏、不落库、不自动写入；管理员确认后手工提交合同。
- **测试边界**：所有识别测试通过 fake OCR/模型替身，不触达真实付费 API；非事务识别验证显式方法级 `NOT_SUPPORTED`，不依赖类级测试事务；既有合同构造器/夹具统一同步，不保留绕过 `salary` 校验的兼容构造入口。

实际受影响的 API 实现还包括审计适配器 `_BackendApiAdminApi`，需同步转发可选超时；月薪构造夹具还包括 `pandora_actions/test/admin/personnel/support/fake_employee_contract_repository.dart`，同步补入合法月薪并运行既有人员/合同用例。前端保持 180 秒识别请求上限，后端采用现有模型读取配置与 180 秒的较小值；共享模型层的报告调用继续使用原配置。
