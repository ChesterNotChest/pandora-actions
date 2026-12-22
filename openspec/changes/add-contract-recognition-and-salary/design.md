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
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层，隔离报告与合同各自的 schema/提示词/解析；OCR 使用已实测的 JNA 5.14.0 直调 WeChatOCR-SDK v0.2.1 C ABI 的最小 `ContractOcrClient` 端口 + `WechatContractOcrClient` 单适配器（官方 Linux 微信 4.1.13.29 解包引擎与 `ocr_model` 权重，本地运行），不引入通用 agent 框架、云 OCR 依赖、额外常驻服务或无必要 `OCR_*` 配置；模型继续复用现有 `AI_MODEL`（原 DeepSeek 接口），不擅改模型或增加模型覆盖配置。
- 为 `require-contract-on-employee-create` 与 `prefill-existing-employee-contracts` 提供后端接口、前端适配器与薪资基础。

**Non-Goals:**

- 旧测试合同采用清退后单向升级，人员及其他业务数据保留。
- 不引入其它 OCR 供应商、云端 OCR/视觉模型或 Windows DLL、不新增 `OcrProperties`/多层 Caller/业务页数阈值/备份表；不修改模型名（继续使用现有 `AI_MODEL` 与原 DeepSeek 接口），不增加模型覆盖配置。
- 不实现已有员工上传后的自动预填/差异警告 UI（`prefill-existing-employee-contracts`）。
- 不实现新员工无 `userId` 上传凭据、新员工表单与原子创建（`require-contract-on-employee-create`）。
- 不新增/修改附件同页预览、PDF 渲染器、下载按钮或相关路由；不新增或扩展合同权限；不开放员工、创始人；不新增合同编辑接口。
- 不把识别结果落库、不建识别任务表/队列、不做云端 OCR 回退或模拟数据降级；不把 `ExternalModelClient` 改造成通用工具/多轮 agent 框架；OCR 业务故障测试继续使用 fake `ContractOcrClient`/模型替身，另在既有测试类扩展真实 native/runtime 中文 PDF 用例；不调用外部模型 API，不新增测试类/SPEC 检查器/CI 门禁。

## Decisions

### D1 月薪口径与旧测试合同单向清退

**已确认口径。** 新合同请求、详情/分页项与前端表单使用 JSON 字符串字段 `salary`（人民币月薪），最多 16 位整数与 2 位小数，采用与 `CustomerOperations.amount` 一致的无前导零十进制正则 `^(0|[1-9][0-9]{0,15})(\.[0-9]{1,2})?$`，`BigDecimal.setScale(2, RoundingMode.UNNECESSARY)` 后必须 `> 0`；规范化两位小数字符串返回。非法/缺失/0/负数/科学计数法/超界抛 `BusinessException.invalid("salary", "月薪必须大于 0，最多 16 位整数和 2 位小数")`。

**实体、DTO、服务。** `schema/EmployeeContract.java` 增加 `BigDecimal salary` 与构造参数/getter（`@Column(name = "salary", nullable = false, precision = 18, scale = 2)`）；`requests/EmployeeContractDtos.java` 的 `Item` 增加 `String salary`，`CreateRequest` 增加必填 `String salary`，`EmployeeContractOperations.validateRequest` 校验并传入实体构造，`sameFacts` 纳入规范化金额比较，`item()` 输出两位小数字符串；审计快照不扩展敏感薪资/身份字段。既有 `signed_on/starts_on/ends_on` 保持 SQL `DATE`/`LocalDate`，不改时间戳。

**单向迁移。** 用户已明确测试数据可舍弃、采用单向迁移。新增 `pandora_server/src/resources/db/migration/V69__employee_contract_salary.sql`（最新 dev 已占用 V68 客户目录迁移，按可用编号顺延）：

```sql
DELETE FROM employee_contract;
ALTER TABLE employee_contract
    ADD COLUMN salary DECIMAL(18,2) NOT NULL COMMENT '人民币月薪' AFTER ends_on,
    ADD CONSTRAINT ck_employee_contract_salary CHECK (salary > 0);
```

清退范围为旧测试合同记录，人员及其他业务表保留。旧附件由已有未引用对象清理路径处理；迁移专注合同表升级。升级后的合同统一具有正月薪，前端严格读取字符串。扩展既有 `EmployeeContractMysqlTest::salaryMigrationClearsLegacyContracts`，用升级前合同表和旧测试行执行此迁移，断言旧行清退、人员记录保留、金额列精度及非空/正数约束生效。

**前端。** `employee_contract_models.dart` 的 `EmployeeContract` 增加必填 `String salary`（`fromJson` 严格读取字符串，`copyWith`/`==`/`hashCode` 保留），`EmployeeContractDraft` 增加 `String salary`（默认 `''`），`EmployeeContractField.salary`；把可复用的合同草稿/PDF/月薪校验静置于模型文件中的 `EmployeeContractRules` 供后续首合同表单复用。`backend_employee_contract_repository.dart` 创建提交 `salary` 规范两位小数字符串并读取返回；`employee_contract_controller.dart` 增加 `updateSalary` 与提交前规范化；`employee_contract_pane.dart` 详情增加 `_FactRow(label: '月薪（人民币元）', value: contract.salary)`，新建表单增加 `PaperTextField`（key `employee-contract-salary`，标签“月薪（人民币元）”，不填默认月薪），字段错误映射 `salary`。已提交合同保持只读无编辑入口。契约通过实现阶段现有导出/刷新流程更新 `pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json`、`pandora_actions/lib/core/api/generated/`，禁止手改生成文件。

### D2 本地微信 OCR（JNA 5.14.0 + WeChatOCR-SDK v0.2.1）最小实现与 CD 交付

**已实测依据。** 已在本机 WSL 与 ECS 独立 Ubuntu 24.04 容器真实跑通：SDK `v0.2.1` Linux x64（`lib/libWeChatOCR.so.0.2.1`、`bin/wechatocr-worker`）通过 JNA 5.14.0 在 Java 21 调用；官方 Linux 微信 deb `4.1.13.29`（SHA256 `d5b21c6e21186a58b2c2fd41712a4ef90f9452735931a6b8500e85c5b0913b0b`）仅用 `dpkg-deb -x` 解包到 `/opt/wechat`（入口 `wxocr`，含 `libwxocr.so`、`libmmmojo.so`、`libowl.so` 及 `ocr_model/` 权重），不安装/登录/无 GUI；ECS 2 核 1.7GiB 下连续 120 秒串行 OCR 全部返回 `status=0`（P50 约 1.86s），OCR 子进程内存中位约 212MiB、峰值约 290MiB，销毁后仅剩调用进程/无 `wxocr`/worker 子进程。`libWeChatOCR.so` 依赖 `libstdc++.so.6`、`libgcc_s.so.1`、`libc.so.6`、`ld-linux-x86-64.so.2`（最高 `GLIBC_2.38`），runtime 还需 `libglib-2.0.so.0`；当前 Alpine/musl 业务镜像不能加载，必须改用 glibc 2.39 基础镜像，不写 JNI/FFM 预览代码、不引入额外常驻服务。

**最小文件与依赖。**
- 复用 `services/EmployeeContractModule/ContractOcrClient.java` 单端口：`String extractText(byte[] pdfBytes, Instant deadline)`。
- 新增同包 `WechatContractOcrClient.java` 单适配器实现该端口；不增加其它 OCR 适配器、`OcrProperties`、`*Caller`/`*Recognizer` 等同类多接口、独立 OCR HTTP 服务或 `OCR_*` 环境变量。
- `pandora_server/pom.xml` 新增固定依赖 `net.java.dev.jna:jna:5.14.0`（不新增云 OCR SDK；现有 Alibaba OSS/Push 依赖保留）。JNA 接口只映射 `WcoOptions`、`WcoImageView`、`WcoLine`（必要时 `WcoRuntimeInfo`）等 C 结构及 `wco_options_init`/`wco_create`/`wco_recognize`/`wco_result_line_count`/`wco_result_get_line`/`wco_result_destroy`/`wco_destroy`/`wco_last_error`；使用 UTF-8 编码，字段顺序/64 位对齐与 C 头文件一致，不写 JNI C 代码、不使用 FFM 预览。
- 运行时路径固定为已实测布局：`runtime_dir=/opt/wechat`、`ocr_path=/opt/wechat/wxocr`、`worker_path=/opt/wechat-ocr-sdk/bin/wechatocr-worker`；SDK 库为 `/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1`（保留 `libWeChatOCR.so`/`libWeChatOCR.so.1` 符号链接）。仅使用官方 Linux 微信 4.1.13.29 解包产物，不打包 Windows `wxocr.dll`、不访问云 OCR 或新增 ECS 云端授权/网络配置。

**逐页渲染、单实例串行、统一截止时间与清理。**
- 统一绝对 `deadline` 在服务入口（读取 OSS 之前）创建并向下传递；`extractText(byte[] pdfBytes, Instant deadline)` 不再自行创建预算。`WechatContractOcrClient` 使用进程内 `ReentrantLock`，进入时计算 `remaining = Duration.between(clock.instant(), deadline)`，调用 `tryLock(remaining)`（非阻塞轮询/限时获取）等待串行锁；`remaining` 非正/小于 1ms、锁等待超时或中断时立即抛 `ApiErrors.upstreamFailed("合同 OCR 识别失败")`（HTTP 502 `AI_UPSTREAM_FAILED`），且**不创建 engine、不创建临时目录、不启动任何子进程**；仅成功获得锁后才进入 try/finally，最后在 finally 释放锁。每次识别独立创建 engine，绝不长期持有全局 engine。`wco_create` 的 `startup_timeout_ms` 不得超过当前剩余预算并落在 SDK 可接受的正整型范围（剩余 <1ms 直接失败；避免传 0 被 SDK 解释为默认 10000ms），显式传入上述 runtime/worker 路径与私有临时目录；剩余预算不足直接失败并走清理。
- 使用 `try (PDDocument document = Loader.loadPDF(pdfBytes))` 管理 PDFBox 文档资源；`PDFRenderer` 非 `Closeable`，不从 try-with-resources 声明，在 document 的 try 块内创建并通过关闭 `PDDocument` 释放渲染资源。遍历**所有**页面（不设业务页数上限）：每页渲染前检查 `deadline` 剩余预算，不足即失败并停止，不再渲染/识别后续页；将页面渲染为 RGB 像素缓冲（保留到同步调用返回）后，在调用 `wco_recognize` 前再次计算剩余预算，剩余 <1ms 直接失败不调用 native；`wco_recognize.timeout_ms` 必须为正值且不超过剩余预算/SDK 可接受上限（至少 1ms，避免 0 被 SDK 判为无效参数），渲染耗时不得使超时参数使用旧值或 0。单页结果行立即读取 UTF-8 文本（`line.text`/`line.text_length`），每次调用 `finally` 执行 `wco_result_destroy`；空白页/0 行结果跳过并按页序以换行拼接到下一页，不截断文本。仅遵循 SDK 头文件输入硬上限（单轴 32768px、打包像素 ≤64MiB），不使用云端图片大小/尺寸/长宽比限制，也不为云端限制降 DPI/压缩；超限按本页上游失败且不伪造文字。
- 外层 `finally` 必须 `wco_destroy(engine)` 并清理私有临时目录/文件（即使超时、异常或 PDF 解析失败），确保识别返回后无 `wxocr`/`wechatocr-worker` 子进程、OCR 空闲无任何子进程；不启动后台线程、不缓存结果、不把图片/文本写入日志。`tryLock` 失败路径未创建 engine/临时目录，同样不得产生子进程或残留。测试对销毁的观测通过返回后无子进程/无临时文件间接验证（见 D5），不引入额外 native 句柄探测框架。
- 失败映射：engine 创建失败、运行库/worker/引擎错误（非 0 状态码，含 `WCO_TIMEOUT`/`WCO_WORKER_ERROR`）、OCR 异常、输入超限、全部页面均无文字、锁等待耗尽统一映射 `ApiErrors.upstreamFailed("合同 OCR 识别失败")`（HTTP 502 `AI_UPSTREAM_FAILED`）；日志仅记录页序号/总页数/耗时/状态码/错误码元数据，不记录图片、OCR 文本、识别字段、凭据或对象 Key。调用之间/模型调用前继续检查同一 `deadline`，预算不足不发起后续调用。

**CD 产物组装、权重必交付与镜像（不新增常驻服务）。**
- **Jenkins 运行包（构建端固定版本，权重不入 Git）**：Jenkins 构建端从固定来源下载两类输入到构建工作区缓存（或使用同 SHA256 的受控制品缓存），不依赖目标 ECS 下载：SDK 固定 URL `https://github.com/MaaXYZ/WeChatOCR-SDK/releases/download/v0.2.1/WeChatOCR-v0.2.1-linux-x64.tar.gz`（SHA256 `18727082efc2953e06c3b3c1ee059039f68c6d822e75bbacb292b509b8a4effc`）；官方 Linux 微信 deb 固定 URL `https://dldir1.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb`（版本 `4.1.13.29`，SHA256 `d5b21c6e21186a58b2c2fd41712a4ef90f9452735931a6b8500e85c5b0913b0b`，`dpkg-deb -x` 解包）。组装固定目录运行包（`pandora_server/target/wechat-ocr-runtime.tar.gz` 或等价 staging 目录）：
  - `/opt/wechat-ocr-sdk/bin/wechatocr-worker`
  - `/opt/wechat-ocr-sdk/lib/libWeChatOCR.so.0.2.1`、`libWeChatOCR.so`、`libWeChatOCR.so.1`
  - `/opt/wechat/` 官方解包树：`wxocr`（可执行）、`libwxocr.so`、`libmmmojo.so`、`libowl.so` 及配套 runtime 文件，以及 `/opt/wechat/ocr_model/` 全部模型权重与字符表（实测包含 `text_det_fp16_v2.xnet`、`text_rec_zh13562_fp16_v2.xnet`、`paragraph_det_fp16_v2.xnet`、`FPMMFG*.xnet`、`QBar*.xnet`、`PrivacyDetect*.xnet`、`charset_zh13562.txt` 等）；保留完整官方解包 runtime（约 754MiB，不按推测裁剪配套依赖/权重，保持解包目录结构）。
- **随既有 CD 上传与最终镜像交付**：Jenkins 在既有部署阶段把运行包与 jar/Dockerfile 一并 `scp` 到既有部署 staging（prod `/opt/pandora`、dev `/opt/pandora/dev-staging/<sha8>`），更新 `.dockerignore` 允许该构建上下文，`deploy/deploy-dev.sh` 保持 staging 校验；`Dockerfile` 将该运行包解包/复制到最终镜像的 `/opt/wechat` 与 `/opt/wechat-ocr-sdk`，目标 ECS `docker build`/运行时**不下载 SDK、deb、模型或权重**。
- **构建测试阶段固定 `/opt` 路径与运行环境**：Jenkins 既有“测试并打包服务端”阶段改为在**临时 Ubuntu 24.04（glibc 2.39 且安装 `libglib2.0-0t64`）JDK 21 测试容器**中执行既有后端测试流程（复用 `scripts/ci/run_backend_with_mysql_tunnel.sh` → `run_checks.py backend` / Maven，不新增 CI 门禁、预检或模拟部署）；同一固定校验运行包解到该容器内与最终镜像一致的 `/opt/wechat` 与 `/opt/wechat-ocr-sdk`（保留可执行权限和 `LD_LIBRARY_PATH=/opt/wechat`），挂载既有仓库源码工作区并复用既有 MySQL 测试隧道端口/环境变量（容器可访问 `127.0.0.1:13320` 或等价 host 网络/端口映射），从而运行既有 `EmployeeContractHttpTest::wechatOcrRecognizesChinesePdfWithPackagedRuntime` 等测试。该环境由既有测试阶段临时启动、结束后清理，不改宿主机 Jenkins agent 镜像、不新增常驻服务；测试阶段与目标 ECS 均不临时下载权重，缺失 SDK/runtime/权重时该真实 OCR 用例失败而非静默跳过。
- **基础镜像与最小 Linux 依赖**：`Dockerfile` 由 `eclipse-temurin:21-jre-alpine` 改为基于 Ubuntu 24.04（glibc 2.39）的 Eclipse Temurin 21 JRE 镜像（实施时固定具体 tag/digest），安装最小依赖 `libglib2.0-0t64`（提供 `libglib-2.0.so.0`）与 `wget`（Ubuntu 镜像无 Alpine/busybox 自带 wget，补齐后既有 `HEALTHCHECK` 的 wget 探测保持可用），保留基础镜像已有 `libc6`/`libstdc++6`/`libgcc-s1`/`zlib1g`；镜像 `ENV LD_LIBRARY_PATH=/opt/wechat`（或等价确保 worker/`wxocr` 找到同目录 native libs），不引入 GTK/X11/浏览器等无关 GUI 依赖；保留既有 `server-*.jar` 复制、非 root 用户、健康检查和启动入口。
- **交付检查（属既有 CD/部署脚本与既有测试，不新增独立 CI 门禁/SPEC 检查器）**：Jenkins 组装时校验两个固定输入 SHA256 与必需文件存在；ECS 部署前校验上传运行包 SHA256 及 `wxocr`、`libwxocr.so`、`libmmmojo.so`、`libWeChatOCR.so.0.2.1`、`wechatocr-worker`、`ocr_model/text_det_fp16_v2.xnet`、`ocr_model/text_rec_zh13562_fp16_v2.xnet` 非空；镜像内/构建时可检查 `test -x /opt/wechat/wxocr`、`LD_LIBRARY_PATH=/opt/wechat ldd /opt/wechat/wxocr` 无 `not found`；权重与运行包二进制不提交 Git，最终由既有测试计划中的真实 native/runtime 中文 PDF 用例验证实际加载与识别。

### D3 最小共享模型 HTTP 技术层、统一截止时间与逐字段容错

**共享模型层保留原 DeepSeek 接口。** 新增 `services/shared/ai/OpenAiCompatibleModelClient.java` 一个类，抽取 `ExternalModelClient` 与报告 schema 无关的技术部分：
- 复用构造参数与配置（`pandora.ai.base-url/api-key/model/max-tokens/response-format/connect-timeout-seconds/read-timeout-seconds`）、`HttpClient`、`missingConfiguration()`、`configured()`、启动缺项告警（只列配置名，不输出密钥/端点）、HTTP 发送、非 2xx/超时/中断/`finish_reason=length`/空 `content` 映射 `AI_UPSTREAM_FAILED`、成功只返回 `choices[0].message.content`（不取 `reasoning_content`）、元信息白名单日志（沿用 `ai_model_result` 字段，不含 prompt/响应正文/识别字段/OCR 文本）。
- 提供：`completeJson(systemPrompt, userPrompt, schemaName, schemaJson, Duration timeout)`（按配置拼 `response_format`，`json_schema` 使用调用方 schema，HTTP 请求使用传入的剩余预算超时）与 `completeSingleTool(...)`（单次请求、恰好一个工具调用、无工具循环/多工具编排，供报告修订复用）。
- `ExternalModelClient` 保留公开方法 `complete`/`revise`/`missingConfiguration`/`configured`/`buildRequestBody`/`extractRevisionArguments` 行为，委托共享层并继续使用 `AiSchemas.JSON_SCHEMA`/`pandora_ai_report` 与 `revise_report` 工具；`AiConfigurationHealthIndicator` 与既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 回归，`backend--ai-report` 规格行为不变。

**合同识别编排与统一截止时间。** `services/EmployeeContractModule/EmployeeContractRecognition.java` 单类承担提示词、六键 `JSON_SCHEMA`、解析与编排：
- `EmployeeContractService`（含待入职入口）在服务入口读取 OSS 之前注入 `Clock` 与现有 `@Value("${pandora.ai.read-timeout-seconds:180}") long aiReadTimeoutSeconds`，计算 `Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180))`（复用当前超时配置，不新增识别专用超时/页数/截断配置），将同一绝对 `deadline` 传给 OSS 读取、OCR 适配器和模型调用；识别层/适配器不再自行创建新预算。模型继续使用现有 `pandora.ai.*` 配置（含 `AI_MODEL`）与原 DeepSeek 接口。
- `EmployeeContractRecognition` 注入 `ContractOcrClient`、`OpenAiCompatibleModelClient` 与 `Clock`，对外提供 `recognize(byte[] pdfBytes, Instant deadline)`（绝对截止时间参数）；每次识别前先检查剩余预算，调用 `ocr.extractText(pdfBytes, deadline)`。OCR 适配器必须在获取串行锁(`tryLock(remaining)`)、每页渲染/调用前检查剩余预算，并将单页调用 timeout 限制在剩余预算内；空白页/无文字页跳过继续其它页，不截断文本、不设页数上限；锁等待耗尽、剩余预算不足或单页超时/失败立即抛 `AI_UPSTREAM_FAILED`，不再发起后续 OCR 页且在获取锁失败时不创建 engine/临时目录。OCR 返回后、调用模型前再次检查 `remaining = Duration.between(clock.instant(), deadline)`；`remaining` 非正或不足则不调用模型直接失败；否则 `model.completeJson(..., "employee_contract_recognition", EmployeeContractRecognition.JSON_SCHEMA, remaining)`，模型请求超时取 `min(现有模型请求超时, remaining)`；任何超时/异常均不再发起后续调用。整个 deadline 覆盖 OSS 读取、锁等待、逐页 OCR 与模型调用。
- 六键固定 `idCard`、`name`、`phone`、`startsOn`、`endsOn`、`salary`；提示词要求只输出这个 JSON 对象、缺失/不确定给 `null`、不得猜测，不附加字段长度限制。解析步骤：先整体解析 raw（重复键检测）；仅当 raw 非 JSON、整体不可解析或顶层不是对象时抛 `AI_UPSTREAM_FAILED`。整体可解析后逐字段独立取值：缺失、`null`、非字符串、空串/空白 → `null`；`startsOn`/`endsOn` 仅严格 `yyyy-MM-dd` 有效否则该字段 `null`；`salary` 仅符合正金额十进制规则（最多 16 位整数与 2 位小数、>0）有效并规范两位小数否则该字段 `null`；`idCard`/`name`/`phone` 仅 trim 后非空即返回，不校验格式、不新增长度上限；未知键忽略。任一字段无效不得使整份识别失败，其余合法字段照常返回；六字段全为 null 时也返回 200 全 null 供管理员手填。整个解析/识别无数据库写入、无锁、无审计，不记录敏感内容。

### D4 识别端点、浏览器超时参数与前端适配

- `EmployeeContractController` 新增 `POST /api/users/{userId}/employee-contract-recognitions`（operationId `employeeContractRecognition`），请求 `EmployeeContractDtos.RecognitionRequest(String uploadReceipt)`，返回 `ApiResponse<EmployeeContractDtos.Recognition(String idCard, String name, String phone, LocalDate startsOn, LocalDate endsOn, String salary)>`。
- `EmployeeContractService.recognize(UserFact actor, long userId, String uploadReceipt)` **不加 `@Transactional`**：服务入口先创建 `Instant deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180))`；随后 `permissions.require(actor, edit, ectr, ownedBy(actor))`（管理员 `mng:edit:ectr`，不扩展权限）→ `operations.requireTargetUser(userId)`（短只读）→ `attachments.verify(uploadReceipt, actor.id(), userId)`（HMAC/时效，字段错误 `uploadReceipt`）→ `attachments.readVerified(uploaded, deadline)`（新增带绝对 deadline 的重载，读取 OSS 并校验大小/SHA-256；OSS 读取与摘要校验均在剩余预算内完成，剩余不足/读取超时返回 `AI_UPSTREAM_FAILED`；OSS 网络读取期间无事务/行锁）→ `recognition.recognize(bytes, deadline)`（将同一 deadline 传入锁等待/OCR/模型；模型/OCR 前继续检查剩余）。识别不持久化、不消耗凭据，有效期内可重试，过期返回 400。错误映射沿用现有：权限 401/403；凭据/对象不符 400 `VALIDATION_FAILED` `error.fields.uploadReceipt`；OCR/模型/存储上游/超时 502 `AI_UPSTREAM_FAILED`；不新增错误码。日志只记元数据，不记 OCR 文本、字段、凭据或对象 Key。
- **存储完整对象读取与超时复用**：为 `services/shared/oss/OssStorage` 增加最小 `byte[] read(String key, Instant deadline)` 方法（不改现有 `get` 的惰性流语义/调用方）：在既有 `execute` 的有界任务内完成 `getObject`、**完整读取 body 到 `byte[]` 并在 finally 关闭流/响应**，任务等待预算取 `min(现有 totalTimeoutMs, 剩余 deadline)`；剩余预算 ≤0、body 读取超时或任务等待耗尽时中止/关闭并抛既有超时错误，映射 `AI_UPSTREAM_FAILED`，不新增配置、不改变重试策略。`EmployeeContractAttachments.readVerified(Uploaded, Instant deadline)` 使用该 `read(key, deadline)`（不再先 `get` 返回后在外层读流），并在读取前后检查剩余预算与大小/SHA-256；既有 `requireObjectMatches`/`get` 保持原调用与行为，仅识别读路径受 deadline 完整约束。该变更只新增内部 `read` 方法，不改变待入职业务契约（依赖 `require-contract-on-employee-create` 的已通过业务结论不变）。
- 前端实际接口超时参数：`pandora_actions/lib/admin/features/api/admin_api.dart` 的 `AdminApi.invoke(request, {Duration? requestTimeout})`、`core/api/backend_api.dart` 的 `BackendApi.invoke(request, {Duration? requestTimeout})` 与 `admin_backend_dependencies.dart` 的 `_BackendAdminApi.invoke`、`admin/features/audit/api/backend_audit_repository.dart` 的 `_BackendApiAdminApi.invoke` 增加可选 `requestTimeout` 参数（缺省沿用实例现有 `requestTimeout`）；`BackendApi.invoke` 用 `requestTimeout ?? this.requestTimeout` 包裹 `.timeout(...)`。`BackendEmployeeContractRepository.recognizeContract` 显式传 `requestTimeout: const Duration(seconds: 180)`（前端上限固定 180 秒，后端总预算为现有配置与 180 秒的较小值，覆盖配置调整后的预算），并在 `pandora_actions/test/api_admin/support/test_admin_api.dart` 转发/记录 `lastRequestTimeout` 供既有适配器测试断言实际传参。
- 前端 API 基础：`EmployeeContractRepository` 增加 `Future<EmployeeContractRecognition> recognizeContract({required String userId, required String uploadReceipt})`；`EmployeeContractRecognition` 六字段可空模型，其中 `startsOn`/`endsOn` 为 `DateTime?`，适配器严格按 `yyyy-MM-dd` 解析为本地日期 `DateTime(year, month, day)`（不转 UTC/无时区漂移，非空非法日期报 `malformedResponse`），并提供只读 `hasRecognizableFields`（任一字段非 `null` 即 true，供新员工/已有员工表单区分全空无可识别字段提示与成功预填）；`BackendEmployeeContractRepository` 调用刷新后的生成客户端并解析响应（畸形响应报 `malformedResponse`），`UnavailableEmployeeContractRepository` 显式失败；本变更不改合同窗格识别交互，也不实现附件预览（由 `preview-employee-contract-inline` 共享入口提供）。

### D5 测试落点（仅既有测试文件扩展与场景映射）

- 后端既有文件：`pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java`（`salaryPersistedAndReturned`、`salaryValidationRejects`、`salaryMigrationClearsLegacyContracts`）；`EmployeeContractHttpTest.java`（`salaryValidationAndProjection`、`salaryValidationRejects`、`recognitionReturnsSixFieldsAndNulls`、`recognitionEndpointRequiresAdminAndValidReceipt`、`recognitionOcrFailureDoesNotCallModel`、`recognitionUpstreamFailureKeepsReceipt`、`recognitionModelFailureReturnsUpstreamError`、`recognitionDeadlineStopsBeforeNextPageOrModel`、`recognitionExternalCallsHoldNoTransactionOrLock`（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，用 `@TestConfiguration`/fake `ContractOcrClient` 与模型替身注入、独立连接观测，不置于类事务内）、`recognitionLogsExcludeSensitiveContent`、`wechatOcrRecognizesChinesePdfWithPackagedRuntime`、`wechatOcrSerialLockWaitExhaustedFailsWithoutEngine`）；`EmployeeContractOssTest.java`（`readVerifiedChecksObjectSizeAndDigest`，扩展断言 `readVerified(uploaded, deadline)` 使用完整 body `read(key, deadline)` 在剩余预算不足/读取超时时失败）；`pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java`（`readDeadlineCoversFullBodyAndClosesSlowStream`，既有测试类扩展：慢 body/读取超时在 deadline 内中止并关闭流，原 `get` 惰性流语义保持）；既有 `EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders`、`SecurityFileTest.java` helper（被 `file06AttachmentAllowed`/`file10UploadReceiptAndAttachmentBoundaries`/`file11DownloadHeadersAndDisguisedContent` 使用）、`EmployeeContractHttpTest`/`EmployeeContractMysqlTest` 既有构造器与夹具同步补 `salary`；既有 `ExternalModelClientTest`/`ExternalModelClientTraceTest` 作为共享层回归。`WechatContractOcrClient` 的真实 native/runtime 中文 PDF 功能由既有 `EmployeeContractHttpTest` 的 `wechatOcrRecognizesChinesePdfWithPackagedRuntime` 在既有 Jenkins 后端测试阶段临时 Ubuntu 24.04/glibc 2.39/`libglib2.0-0t64` JDK21 容器中覆盖（复用准备好的 `/opt/wechat`、`/opt/wechat-ocr-sdk` 与既有 MySQL 测试隧道，验证中文文本、多页顺序、空页跳过及返回后无子进程/无临时文件作为 result/engine 释放的间接观测；不直接探测 native 句柄、不新增测试框架），并由既有 `EmployeeContractHttpTest` 的 `wechatOcrSerialLockWaitExhaustedFailsWithoutEngine` 扩展锁等待耗尽时立即失败且不创建 engine/临时目录/子进程；不新增测试类；六字段解析、单字段无效归 `null`、失败/超时/服务入口 deadline（含 OSS 读取与锁等待预算）、非事务/日志等业务场景继续通过既有测试文件内的 fake `ContractOcrClient` 与模型替身覆盖，不调用外部模型 API；`recognitionReturnsSixFieldsAndNulls`/`recognitionModelFailureReturnsUpstreamError` 覆盖逐字段无效归 `null`，不增加字段长度测试。
- 前端既有文件：`pandora_actions/test/admin/personnel/employee_contract_controller_test.dart`（`月薪校验与两位小数规范化提交`、`非法月薪阻断创建且保留草稿`）、`employee_contract_pane_test.dart`（`合同详情展示月薪且无编辑控件`、`非法月薪就近提示不请求`）、`pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart`（`创建合同提交 salary 两位小数`、`识别请求发送 receipt 并解析六字段空值`、`识别调用显式传递requestTimeout预算`）；`pandora_actions/test/api_admin/support/test_admin_api.dart` 扩展记录 `requestTimeout`。
- 契约：实现阶段沿用现有 `python scripts/ci/check_contract.py --refresh` 刷新生成物并评审，不新增 SPEC 检查器或 CI 门禁。

## Risks / Trade-offs

- **本地 OCR 运行边界与 CD 必交付**：当前 Alpine/musl 镜像不能加载 glibc 2.39 的 SDK/runtime，必须改用基于 Ubuntu 24.04 的 Temurin 21 镜像并安装 `libglib2.0-0t64` 与 `wget`（补齐既有 HEALTHCHECK 依赖）；SDK v0.2.1、worker、native libs 与官方 Linux 微信 4.1.13.29 的 `ocr_model` 权重由 Jenkins 构建端从固定来源/校验和组装成完整运行包（约 754MiB，不随意裁剪），测试阶段解到固定 `/opt/wechat`、`/opt/wechat-ocr-sdk`，随既有 CD 上传并进入最终镜像，目标 ECS 不下载模型、权重不入 Git；不新增 ECS RAM `ocr` 权限或 OCR 云网络。识别失败统一 `AI_UPSTREAM_FAILED`。
- **预算与串行调用边界**：低频合同按 PDF 单实例串行；服务入口在读取 OSS 前创建唯一绝对 deadline（后端总预算为 `min(pandora.ai.read-timeout-seconds, 180秒)`，前端上限 180 秒），覆盖 OSS 读取/摘要校验、`tryLock(remaining)` 串行锁等待、engine 创建、逐页渲染/OCR 和模型调用；OSS 读取复用 `OssStorage.read(key, deadline)` 在既有 `execute` 有界任务内读完并关闭完整 body（保留原 `get` 惰性流语义），预算限为现有总超时与剩余预算的较小值；锁等待/页处理/模型前检查剩余并按剩余设超时，预算耗尽立即失败且不再发起后续 OCR 页或模型调用，锁等待失败不创建 engine/临时目录；不设业务页数上限/截断，空页跳过；浏览器识别调用显式传 `requestTimeout` 与后端预算一致，不新增识别专用配置。模型继续复用现有 `AI_MODEL` 与原 DeepSeek 接口，不擅改模型。
- **逐字段容错**：整体 JSON 不可解析才整单失败，单字段无效置 `null` 保留其余正确字段，管理员手填；不增加不必要字段长度/格式校验，避免为了坏字段整份失败。
- **共享模型层回归**：抽取 `ExternalModelClient` 必须保持既有报告请求体、schema、工具、日志白名单和错误码，以现有 `AIReportTest` 回归；共享层只做一次 HTTP 请求，无 agent 框架。
- **资源与空闲清理**：真实 ECS 实测 OCR 子进程峰值约 290MiB、进程树/容器峰值约 335MiB、约 1 核，目标 ECS 1.7GiB 内存余量偏紧；仅低频串行调用、不同时并发多个 PDF；每次识别 `finally` 销毁 result、整次 `finally` 销毁 engine 并清理临时文件，OCR 空闲无 `wxocr`/worker 子进程；不新增常驻服务或额外 JVM。镜像/部署磁盘需容纳约 754MiB 解包 runtime。
- **隐私与外部传输**：OCR 在业务容器本地执行，不上传图片/文本到 OCR 云；仅管理员 `mng:edit:ectr` 可调用；识别后的文本仍按既有 AI 流程经原 `AI_MODEL` 模型接口提取字段，日志脱敏、不落库、不自动写入；管理员确认后手工提交合同。
- **测试边界**：OCR 业务故障/字段/预算/事务测试继续通过 fake `ContractOcrClient` 与模型替身；另在既有 `EmployeeContractHttpTest` 增加真实 native/runtime 中文 PDF 用例验证实际引擎与权重交付，由既有 Jenkins 测试/部署流程准备固定运行包；不调用外部模型 API，不新增测试类/SPEC 检查器/CI 门禁；非事务识别验证显式方法级 `NOT_SUPPORTED`，不依赖类级测试事务；既有合同构造器/夹具统一同步，不保留绕过 `salary` 校验的兼容构造入口。

实际受影响的 API 实现还包括审计适配器 `_BackendApiAdminApi`，需同步转发可选超时；月薪构造夹具还包括 `pandora_actions/test/admin/personnel/support/fake_employee_contract_repository.dart`，同步补入合法月薪并运行既有人员/合同用例。前端保持 180 秒识别请求上限，后端采用现有模型读取配置与 180 秒的较小值；共享模型层的报告调用继续使用原配置。
