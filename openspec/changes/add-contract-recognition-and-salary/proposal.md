# Proposal

## Why

劳动合同缺少人民币月薪事实，上传后仍需管理员手抄身份及合同字段。新增必填正月薪、OCR 与模型识别候选值，为入职和续签表单提供同一基础能力；旧测试合同按既有授权清退后单向升级。

## What Changes

- **BREAKING** 合同增加必填正月薪 `salary`，以精确十进制两位小数字符串交付。单向迁移 `V69__employee_contract_salary.sql` 清退旧测试合同记录（`DELETE FROM employee_contract`），再添加 `DECIMAL(18,2) NOT NULL CHECK (salary > 0)`；人员及其他业务表保留，旧测试合同不再保留为待决数据或兼容分支。
- 新增管理员专属合同识别端点：对本次有效上传凭据对应的真实 PDF，使用已实测定型的本地微信 OCR（JNA 5.14.0 直调 WeChatOCR-SDK v0.2.1 C ABI；Linux 引擎与 `ocr_model` 权重来自官方 Linux 微信 deb 4.1.13.29 解包目录，不使用 Windows DLL），复用 PDFBox 逐页渲染 RGB 像素并逐页识别所有页面（空白页跳过、不截断、不设业务页数上限），不依赖云 OCR、云 SDK、云端授权或云端图片限制；再复用现有 AI 配置与 HTTP 技术通道由原语言模型（继续使用既有 `AI_MODEL`，即现有 DeepSeek 接口，不擅改模型）提取六字段候选 JSON（身份证号、姓名、手机号、合同开始/结束日期、月薪）。低频合同按 PDF 单实例串行，服务入口在读取 OSS 前创建统一绝对截止时间，后端总预算为 `min(pandora.ai.read-timeout-seconds, 180秒)`，前端请求上限 180 秒；同一 deadline 覆盖 OSS 读取、`tryLock(remaining)` 串行锁等待、逐页 OCR/渲染与模型调用，不足/超时或锁等待失败立即失败并不再发起后续调用（锁失败不创建 engine、不启动子进程），逐次 `finally` 销毁 result、整次 `finally` 销毁 engine，空闲时无 `wxocr`/worker 子进程；浏览器识别请求通过实际 API 调用 `requestTimeout` 参数传递覆盖后端总预算的超时。模型输出仅整体不可解析时失败；整体可解析时逐字段校验，单字段缺失/无效为 `null`，其余合法字段照常返回，管理员手填修正，不造数据、不落库、不自动修改人员/合同。
- OCR 实现最小化为 `ContractOcrClient` 单端口 + `WechatContractOcrClient` 单适配器：固定依赖 `net.java.dev.jna:jna:5.14.0`，通过 JNA 映射 SDK 的 Options/ImageView/Line 等 C 结构直接调用 `wco_create`/`wco_recognize`/`wco_result_*`/`wco_destroy`；不新增独立常驻 OCR 服务、其它 OCR 适配器、云 OCR 依赖、`OcrProperties` 或 `OCR_*` 配置。当前业务镜像 `eclipse-temurin:21-jre-alpine`（musl）不能加载依赖 `ld-linux-x86-64.so.2`、glibc 2.38 符号和 `libglib-2.0` 的 SDK/runtime，计划把现有后端镜像改为基于 Ubuntu 24.04（glibc 2.39）的 Temurin 21 JRE，并在镜像内补齐 `libglib2.0-0t64` 等最小运行依赖及 `wget` 以维持既有健康检查。worker、引擎与 `ocr_model` 权重 MUST 由 Jenkins 从官方固定包/校验和组装成完整运行包（约 754MiB），在既有测试阶段解到固定 `/opt/wechat`、`/opt/wechat-ocr-sdk`，随既有 CD 上传并进入最终镜像；权重不入 Git、目标 ECS 不下载。
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层（仅复用现有 AI 配置、HTTP 通道与必要错误映射；不引入通用 agent 框架），报告与合同识别各自使用独立提示词/契约；模型继续使用既有 `AI_MODEL` 配置，不修改模型名或增加模型覆盖项。
- 前端合同窗格增加月薪展示与新建合同月薪输入/静态校验，并具备合同识别适配器与响应模型；既有合同/安全测试中的合同请求构造器与夹具同步纳入修改范围。附件同页预览不另造实现，依赖 `preview-employee-contract-inline` 的共享入口。
- 全部测试为既有测试文件扩展与场景映射，不新增测试类/SPEC 检查器；保留 fake `ContractOcrClient`/模型替身的故障、超时、逐字段容错与非事务测试；在既有 `EmployeeContractHttpTest` 增加真实 native/runtime 中文合同 PDF 功能用例（由 Jenkins 准备的固定 SDK/官方 Linux runtime/`ocr_model` 运行，不调用外部模型 API）。
- Jenkins/CD 把固定版本 SDK 运行文件与官方 Linux 微信 4.1.13.29 解包产物（worker、native libs、`ocr_model` 权重）组装为运行包，随既有 CD 上传到部署 staging 并打入最终 Docker 镜像；目标 ECS 不再下载模型或权重，权重/运行包二进制不进入 Git。

## Capabilities

### New Capabilities

（无；识别业务归现有 `backend--employee-contract`。）

### Modified Capabilities

- `backend--employee-contract`: 增加新合同月薪事实与校验、旧测试合同清退升级；增加管理员上传凭据后的 OCR/模型识别候选字段合同、统一截止时间与请求超时一致、失败与隐私约束。
- `frontend--admin-personnel`: 合同详情展示月薪，新合同表单必填并校验人民币月薪；合同识别适配器与模型作为接口基础。

## Impact

- 后端：`pandora_server/pom.xml`（新增固定依赖 `net.java.dev.jna:jna:5.14.0`，不新增云 OCR SDK）、`schema/EmployeeContract.java`、`requests/EmployeeContractDtos.java`、`services/EmployeeContractService.java`、`services/EmployeeContractModule/`（`ContractOcrClient`、`WechatContractOcrClient`、`EmployeeContractRecognition`）、`controller/EmployeeContractController.java`、`repositories/EmployeeContractRepository/`、`services/AIReportModule/ExternalModelClient.java`、最小共享 AI 组件、`pandora_server/src/resources/db/migration/V69__employee_contract_salary.sql`；新增/更新既有测试：`EmployeeContractTest/EmployeeContractBusinessDateTest.java`、`EmployeeContractHttpTest.java`（含真实 native/runtime 中文 PDF 用例）、`EmployeeContractMysqlTest.java`、`EmployeeContractOssTest.java`、`SecurityTest/SecurityFileTest.java`、`AIReportTest/ExternalModelClientTest.java`、`ExternalModelClientTraceTest.java` 等（合同构造器新增 `salary` 的既有调用点同步更新）。
- 契约与前端：重新导出 `pandora_server/openapi.json` 并生成客户端；`pandora_actions/lib/admin/features/personnel/employee_contract_models.dart`、`employee_contract_controller.dart`、`employee_contract_repository.dart`、`api/backend_employee_contract_repository.dart`、`widgets/employee_contract_pane.dart`、`pandora_actions/lib/core/api/backend_api.dart`（`invoke` 增加可选 `requestTimeout` 参数）、`pandora_actions/test/api_admin/support/test_admin_api.dart` 及相关既有前端测试扩展。
- 部署与交付：把 `Dockerfile` 基础镜像由 Alpine 改为基于 Ubuntu 24.04（glibc 2.39）的 Eclipse Temurin 21 JRE 并安装 `libglib2.0-0t64` 与 `wget`（保持既有 HEALTHCHECK 可用）；修改既有 `Jenkinsfile`/`deploy/deploy-dev.sh`/`.dockerignore` 及镜像构建上下文：Jenkins 构建端从固定官方 URL/受控来源按固定校验和准备 SDK v0.2.1（`bin/wechatocr-worker`、`lib/libWeChatOCR.so.0.2.1` 及符号链接）与官方 Linux 微信 4.1.13.29 解包 runtime（`wxocr`、`libwxocr.so`、`libmmmojo.so`、`libowl.so` 等及 `ocr_model/` 权重，保留完整约 754MiB 运行树），在既有测试阶段以临时 Ubuntu 24.04（glibc 2.39、`libglib2.0-0t64`）JDK 21 测试容器运行既有后端测试类并解到容器固定 `/opt/wechat` 与 `/opt/wechat-ocr-sdk`，随既有 CD 上传到部署 staging 并复制进最终镜像的 `/opt/wechat-ocr-sdk` 与 `/opt/wechat`；目标 ECS 与测试运行期不下载模型或权重，权重与运行包二进制不入 Git。不新增 ECS RAM `ocr` 授权、OCR 云端点网络、`OCR_*` 环境变量或其它供应商配置；模型继续复用现有 `pandora.ai.*` 与 `AI_MODEL`。
