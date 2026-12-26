# Proposal

## Why

合同识别目前依赖本地微信 OCR（JNA/Runtime/权重约 754MiB），部署与 CI 负担重且需专用镜像和运行包。业务已确认移除本地 OCR，改用现有阿里云百炼兼容模型直接读取 PDF 页图完成一次识别；同时保留现有薪资、待入职、权限、手动输入与前端预填行为。

## What Changes

- **完全移除本地微信 OCR**：删除 `ContractOcrClient`、`WechatContractOcrClient` 及 JNA 依赖；删除 OCR 运行包准备脚本、镜像内 `/opt/wechat`/`/opt/wechat-ocr-sdk`、`ocr_model` 权重、`LD_LIBRARY_PATH` 与对应 Jenkins/部署 staging/测试镜像逻辑；生产镜像与 CI/CD 不再包含或下载任何本地 OCR 载荷，JDK 21 与既有 MySQL 测试隔离保持不变。
- 合同识别改为 **PDF 页图 + 现有模型一次请求**：复用 PDFBox 将已校验 PDF 按原顺序逐页渲染为约 150 DPI JPEG（必要时等比控制长边约 2000px，逐页释放），将全部页作为 `image_url` 的 `data:image/jpeg;base64,...` 内容块与文字提示一次提交现有兼容 `/chat/completions`，继续使用 `AI_BASE_URL`/`AI_API_KEY`/`AI_MODEL`（当前部署值 `deepseek-v4.1-flash-1017`）；不引入 PDF file、外链、`OCR_KEY`、`AI_CONTRACT_MODEL` 或新模型，不留本地 OCR 回退、旁路或重试。
- 保留现有共享模型层与 `AI_RESPONSE_FORMAT` 的 JSON 模式支持，原有报告等普通模型调用保持不变；六字段候选、单字段无效置 `null`、整体不可解析/上游失败映射 `AI_UPSTREAM_FAILED`、不落库、不占事务行锁、日志与错误响应仅元数据且不输出身份/凭据/原文/正文/图片/原始响应均保持。
- 前后端已有员工的合同识别与待入职识别双入口共用同一已校验 PDF 读取结果和同一 `180s` 统一截止时间（从读取 OSS 前创建，取现有读取超时与 180 秒较小值），覆盖 OSS 读取、逐页渲染/编码与单次模型请求；不新增业务页数上限、不截断页面、不分页或重试，权限、手动输入、20 MiB 上传约束和失败语义不变。
- 薪资、既有合同/人员界面与共享预览行为已在主规格中，保持不变，不重复新增。

## Capabilities

### New Capabilities

（无。）

### Modified Capabilities

- `backend--employee-contract`: 合同识别由本地微信 OCR + 文本模型改为 PDF 页图经现有 `AI_MODEL` 单次模型请求；统一截止时间、待入职识别凭据与相关错误/隐私约束同步修订。
- `frontend--admin-personnel`: 既有合同识别预填与差异警告中的 OCR 失败表述改为模型/上游失败，既有预填、薪资、校验与交互行为不变。

## Impact

- 后端：删除 `pandora_server/src/com/pandora/server/services/EmployeeContractModule/ContractOcrClient.java`、`WechatContractOcrClient.java`；修订 `EmployeeContractRecognition.java`、`EmployeeContractService.java` 及 `services/shared/ai/OpenAiCompatibleModelClient.java`（新增多模态内容请求能力，保持原有报告请求/JSON 模式行为），`pandora_server/pom.xml` 移除 JNA；现有 `EmployeeContractHttpTest`、`EmployeeContractOssTest`、`OssStorageTest`、AI 客户端回归测试及相关夹具同步调整。
- 契约与前端：保持现有识别请求/响应 OpenAPI 契约与前端 `requestTimeout`/预填/薪资实现不变；如测试文案/夹具引用 OCR 则同步清理，不改变前端行为。
- 部署与 CI/CD：清理 `Dockerfile`、`Jenkinsfile`（Jenkins 中独立维护的 dev 内联流水线同步移除微信 OCR 运行包准备、测试挂载/解包与 staging 上传/校验，保留构建、测试、MySQL 隔离、镜像构建与部署等其他阶段）、`deploy/deploy-dev.sh`、`deploy/prepare-wechat-ocr-runtime.sh`、`.dockerignore` 中的 OCR 运行包/权重/路径/校验；更新既有部署契约与 staging 测试中不再适用的 OCR 载荷断言；不新增独立 CI 门禁。
