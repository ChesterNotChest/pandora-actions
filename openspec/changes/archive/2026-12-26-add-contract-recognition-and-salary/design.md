# Design

## Context

当前实现中，`EmployeeContractRecognition` 先通过 `ContractOcrClient`/`WechatContractOcrClient`（JNA 调用 WeChat OCR SDK 与本地微信 runtime/权重）提取文本，再调用 `OpenAiCompatibleModelClient.completeJson` 提取六字段；`EmployeeContractService.recognize` 与 `recognizeForNewEmployee` 已在读取 OSS 前创建 `min(pandora.ai.read-timeout-seconds, 180秒)` 的绝对 deadline，并将同一 deadline 传入 OSS 读取与识别。现有本地 OCR 相关载荷还分布在 `pandora_server/pom.xml`（JNA）、`Dockerfile`（Ubuntu/glibc/`libglib2.0`/OCR runtime tar/`LD_LIBRARY_PATH`）、`Jenkinsfile`（运行包准备、测试容器挂载/解包/校验）、`deploy/prepare-wechat-ocr-runtime.sh`、`deploy/deploy-dev.sh`、`.dockerignore` 及对应部署契约测试。

现有主规格已包含薪资、待入职上传/创建、进度与前端预填/差异警告行为；本变更只修订识别实现及相关截止时间/失败表述，不重复引入薪资或界面需求。现有模型配置为 `AI_BASE_URL`/`AI_API_KEY`/`AI_MODEL`、可选 `AI_RESPONSE_FORMAT`（`json_object`/`json_schema`/`none`）与既有超时配置，报告等其他功能继续使用现有普通模型调用。

## Goals / Non-Goals

**Goals:**

- 完全删除本地微信 OCR、JNA、运行包、权重、专用 glibc/镜像依赖及相关 CI/CD 载荷；生产镜像保持 Java 21 与非 root/健康检查等既有约定，既有 MySQL 测试隔离不变。
- 合同识别复用 PDFBox 将已校验 PDF 按原顺序逐页渲染为 JPEG 页图，全部页以 `image_url` data URL 内容块加文字提示一次提交现有兼容 `/chat/completions`，仅使用 `AI_BASE_URL`/`AI_API_KEY`/`AI_MODEL`；普通模型调用、JSON 模式支持及现有 OpenAPI/前端接口不变。
- 保留两入口的权限、凭据/对象校验、20 MiB 约束、六字段解析与逐字段容错、手动输入、`AI_UPSTREAM_FAILED` 失败语义、统一 180 秒 deadline（从 OSS 读取前开始）和隐私日志约束。
- 用既有测试文件扩展与少量具名新测试覆盖双入口、页序/页图请求、截止时间、失败/权限/隐私及部署载荷清理，不新增测试框架或 CI 门禁。

**Non-Goals:**

- 不使用 PDF `file` 内容块、文件上传接口、外链、OCR 服务、`OCR_KEY`、`AI_CONTRACT_MODEL` 或其他模型；不保留任何本地识别回退、旁路、重试或分页请求。
- 不改变薪资、人员/合同表单、附件上传/预览、待入职原子创建与清理事务等既有业务规则；不扩展权限；不新增业务页数上限或截断/压缩业务参数配置。

## Decisions

### D1 完全移除本地 OCR 与交付载荷

- 删除 `services/EmployeeContractModule/ContractOcrClient.java`、`WechatContractOcrClient.java` 及调用引入的 JNA 类型；从 `pandora_server/pom.xml` 移除 `net.java.dev.jna:jna:5.14.0`，保留 PDFBox 3.0.3 等既有依赖。
- 生产镜像移除 OCR runtime tar 复制/解包、`/opt/wechat`、`/opt/wechat-ocr-sdk`、`ocr_model` 校验、`LD_LIBRARY_PATH` 及只为 OCR 引入的运行库；保持 Java 21、非 root 用户、既有健康检查与启动方式可用。镜像不再携带任何本地 OCR 二进制或权重。
- 删除 `deploy/prepare-wechat-ocr-runtime.sh`，清理仓库生产流水线 `Jenkinsfile` 与 Jenkins 中独立维护的 `pandora-actions-dev` 内联流水线中运行包准备、测试容器挂载/解包/固定 `/opt` 路径/Ubuntu OCR 依赖、CD staging 上传与校验，保留构建、测试、MySQL 隔离、镜像构建、部署等其他阶段，使 dev 实际发布不携带任何 OCR 载荷；清理 `deploy/deploy-dev.sh` 对应运行包检查与 `.dockerignore` 例外；既有后端测试继续在现有 Maven + MySQL 隧道隔离环境运行，不新增/改动 JDBC 隔离或数据库隧道约定。
- 更新既有部署契约/staging 测试中关于 OCR 运行包的断言为“不存在 OCR 载荷”，并覆盖 `pandora_server/pom.xml` 无 JNA、`deploy/prepare-wechat-ocr-runtime.sh` 不存在、`Jenkinsfile`/`deploy/deploy-dev.sh` 无 OCR 运行包逻辑，不新增独立 CI 门禁。

### D2 PDF 逐页渲染与模型单次请求

- 两入口均复用 `EmployeeContractAttachments.readVerified(uploaded, deadline)` 返回的已校验 PDF 字节；`EmployeeContractRecognition.recognize(byte[] pdfBytes, Instant deadline)` 不再注入 OCR 端口，只依赖模型客户端与 `Clock`。
- 使用 `try (PDDocument document = Loader.loadPDF(pdfBytes))` 与 `PDFRenderer` 按页索引 `0..pageCount-1` 顺序处理全部页面：每页渲染前检查 `deadline` 剩余预算；按约 150 DPI 渲染（`150/72` 缩放）；若页图长边超过约 2000px 则等比缩小至约 2000px，不更改长宽比；用 ImageIO 编码 JPEG 后转 `data:image/jpeg;base64,<base64>`；每页编码后及时 flush/释放 `BufferedImage`/Graphics 资源，文档在 try-with-resources 结束释放，不设业务页数上限或截断页面。
- 构建一次 `/chat/completions` 请求，沿用现有 `OpenAiCompatibleModelClient` 的 base-url、API key、`AI_MODEL`、`max_tokens`、响应/错误映射和日志白名单：system 文本提示 + user `content` 数组，数组按原页序放入全部页的 `{"type":"image_url","image_url":{"url":"data:image/jpeg;base64,..."}}`，最后附一个 `{"type":"text","text":"..."}` 提示；不发送 PDF `file` 块、URL/外链或额外模型请求。模型字段直接使用现有 `AI_MODEL`（部署当前为 `deepseek-v4.1-flash-1017`），不硬编码模型名、不新增 `AI_CONTRACT_MODEL`/`OCR_KEY` 或模型选择配置。当前部署模型与原有配置已完成两页 PDF 图片单请求真实验证，单请求正常；实现不新增模型或额外调用。
- 继续沿用 `AI_RESPONSE_FORMAT` 支持的 JSON 模式：`json_object` 默认、`json_schema` 使用 `employee_contract_recognition` schema、`none` 不附加强制格式；普通报告调用的请求体、工具调用与既有回归行为必须保持不变。提示词要求仅输出六键 JSON、缺失/不确定给 `null`、不猜测、不输出额外键；解析继续严格检测重复键、整体不可解析/非对象才 `AI_UPSTREAM_FAILED`，单字段无效置 `null`，日期 `yyyy-MM-dd`、`salary` 两位小数正金额，全部 `null` 返回 200 供人工填写。
- 不重试、不分页、不截断页面；图片数量/请求大小/模型上下文等供应商限制不转成新业务上限，发生拒绝、超时、非 2xx、空内容、`finish_reason=length` 或解析失败均按统一 `AI_UPSTREAM_FAILED`（HTTP 502）处理，不落库、不写合同、不修改凭据/对象。

### D3 截止时间、双入口与隐私

- `EmployeeContractService.recognize` 与 `recognizeForNewEmployee` 继续在服务入口读取 OSS 前创建唯一绝对 deadline：`clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180L))`；同一 deadline 传入 `readVerified` 与 `recognition.recognize`，覆盖 OSS 完整 body 读取/摘要校验、PDF 逐页渲染/JPEG 编码及单次模型请求。页面渲染/编码循环前检查剩余预算，模型请求前再次检查；剩余不足不发起模型请求并返回 `AI_UPSTREAM_FAILED`；模型 HTTP 请求超时取现有配置读取超时与剩余预算的较小值。
- 权限与凭据行为不变：仅管理员 `mng:edit:ectr`；已有员工入口校验目标用户与员工凭据，待入职入口校验待入职凭据/作用域；跨范围/过期/篡改/对象不符返回 `VALIDATION_FAILED`（`uploadReceipt`）且不调用模型；识别不占数据库事务或用户行锁，不新增持久化。
- 日志与错误响应只允许元数据（结果、失败原因/错误码、耗时、页数等白名单字段），不得输出 API key/凭据、对象 Key、身份证号、姓名、手机号、薪资、PDF 原文/正文、页图/base64 data URL、提示词、请求体、模型原始响应或识别字段。前端继续显式传递覆盖后端预算的 `requestTimeout`（180 秒），普通请求默认超时不变。

### D4 测试与契约落点

- 后端在既有 `EmployeeContractHttpTest`、`EmployeeContractOssTest`、`OssStorageTest` 扩展/调整；删除微信 OCR 真实运行与锁等待测试，新增具名测试覆盖 PDF 全页按序渲染、页图 JPEG data URL 请求结构、单次调用、双入口统一截止时间与模型请求前停止；使用 fake/本地 OpenAI 兼容 HTTP 替身校验官方 `/chat/completions` 请求结构，不发起外部模型调用、不新增额外模型请求/测试类。
- 保留既有前端适配器/表单/窗格/页面测试验证预填、失败保留、差异警告、手改保护、请求超时与薪资行为；仅清理 OCR 失败表述。OpenAPI 契约保持不变，生成客户端无需因本内部实现替换而改变接口形状。

## Risks / Trade-offs

- **模型与页数限制**：全部页一次提交且不设业务页数上限，页数多时请求体/模型上下文增大，供应商自身限制按统一 `AI_UPSTREAM_FAILED` 失败，不增加新模型、本地 OCR 回退、分页或重试。
- **渲染资源**：逐页渲染并释放图像资源控制内存峰值，PDF 仍受既有 20 MiB 与 PDFBox 校验约束。
- **隐私与外部传输**：PDF 页图会发送至已配置的模型服务；仅管理员可触发，日志与错误响应严格脱敏只记录元数据，不保存识别结果，不输出原始响应/图片/身份信息。
- **部署清理风险**：移除 OCR runtime 后需确认镜像无残留引用、健康检查与非 root 启动正常；CI/CD 变更只清理既有 OCR 载荷，不改变 JDK 21、MySQL 测试隔离或部署流程其他行为。
