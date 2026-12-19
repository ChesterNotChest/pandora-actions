# Proposal

## Why

劳动合同缺少人民币月薪事实，上传后仍需管理员手抄身份及合同字段。新增必填正月薪、OCR 与模型识别候选值，为入职和续签表单提供同一基础能力；旧测试合同按既有授权清退后单向升级。

## What Changes

- **BREAKING** 合同增加必填正月薪 `salary`，以精确十进制两位小数字符串交付。单向迁移 `V68__employee_contract_salary.sql` 清退旧测试合同记录（`DELETE FROM employee_contract`），再添加 `DECIMAL(18,2) NOT NULL CHECK (salary > 0)`；人员及其他业务表保留，旧测试合同不再保留为待决数据或兼容分支。
- 新增管理员专属合同识别端点：对本次有效上传凭据对应的真实 PDF，使用阿里云独立 OCR 文字识别 `RecognizeAllText` 接口（`Type=Advanced`，不使用百炼视觉模型），复用 PDFBox 逐页渲染图片并按官方图片格式/10MB/像素限制处理所有页面（空白页跳过、不截断、不设业务页数上限）；再复用现有 AI 配置与 HTTP 技术通道由语言模型（继续使用既有 `AI_MODEL`，不擅改模型）提取六字段候选 JSON（身份证号、姓名、手机号、合同开始/结束日期、月薪）。整次识别使用统一截止时间，后端总预算为 `min(pandora.ai.read-timeout-seconds, 180秒)`，前端请求上限 180 秒；在每页 OCR 与模型调用前检查剩余预算，不足/超时立即失败并不再发起后续调用；浏览器识别请求通过实际 API 调用 `requestTimeout` 参数传递覆盖后端总预算的超时。模型输出仅整体不可解析时失败；整体可解析时逐字段校验，单字段缺失/无效为 `null`，其余合法字段照常返回，管理员手填修正，不造数据、不落库、不自动修改人员/合同。
- OCR 实现最小化为 `ContractOcrClient` 单端口 + `AliyunContractOcrClient` 单适配器：使用现有 ECS 实例 RAM 角色凭据路径（`EcsRamRoleCredentialProvider` → `credentials.Client` → `Config.setCredential`，无长期 AccessKey），为角色新增 `ocr:RecognizeAllText` 权限；新增固定版本依赖 `com.aliyun:ocr_api20210707:3.1.3`（Maven Central 当前最新/release；与项目现有 `tea` 1.4.3、`credentials-java` 1.0.8 及 Push SDK 传递的 tea-openapi/tea-util 兼容，不新增临时配置类、额外 Caller 层或业务页数阈值）。
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层（仅复用现有 AI 配置、HTTP 通道与必要错误映射；不引入通用 agent 框架），报告与合同识别各自使用独立提示词/契约；模型继续使用既有 `AI_MODEL` 配置，不修改模型名或增加模型覆盖项。
- 前端合同窗格增加月薪展示与新建合同月薪输入/静态校验，并具备合同识别适配器与响应模型；既有合同/安全测试中的合同请求构造器与夹具同步纳入修改范围。附件同页预览不另造实现，依赖 `preview-employee-contract-inline` 的共享入口。
- 全部测试为既有测试文件扩展与场景映射，不新增测试类/SPEC 检查器；OCR/模型调用测试使用现有假替身，不调用真实付费 API。

## Capabilities

### New Capabilities

（无；识别业务归现有 `backend--employee-contract`。）

### Modified Capabilities

- `backend--employee-contract`: 增加新合同月薪事实与校验、旧测试合同清退升级；增加管理员上传凭据后的 OCR/模型识别候选字段合同、统一截止时间与请求超时一致、失败与隐私约束。
- `frontend--admin-personnel`: 合同详情展示月薪，新合同表单必填并校验人民币月薪；合同识别适配器与模型作为接口基础。

## Impact

- 后端：`pandora_server/pom.xml`（新增固定版本 `com.aliyun:ocr_api20210707:3.1.3`）、`schema/EmployeeContract.java`、`requests/EmployeeContractDtos.java`、`services/EmployeeContractService.java`、`services/EmployeeContractModule/`（`ContractOcrClient`、`AliyunContractOcrClient`、`EmployeeContractRecognition`）、`controller/EmployeeContractController.java`、`repositories/EmployeeContractRepository/`、`services/AIReportModule/ExternalModelClient.java`、最小共享 AI 组件、`pandora_server/src/resources/db/migration/V68__employee_contract_salary.sql`；新增/更新既有测试：`EmployeeContractTest/EmployeeContractBusinessDateTest.java`、`EmployeeContractHttpTest.java`、`EmployeeContractMysqlTest.java`、`EmployeeContractOssTest.java`、`SecurityTest/SecurityFileTest.java`、`AIReportTest/ExternalModelClientTest.java`、`ExternalModelClientTraceTest.java` 等（合同构造器新增 `salary` 的既有调用点同步更新）。
- 契约与前端：重新导出 `pandora_server/openapi.json` 并生成客户端；`pandora_actions/lib/admin/features/personnel/employee_contract_models.dart`、`employee_contract_controller.dart`、`employee_contract_repository.dart`、`api/backend_employee_contract_repository.dart`、`widgets/employee_contract_pane.dart`、`pandora_actions/lib/core/api/backend_api.dart`（`invoke` 增加可选 `requestTimeout` 参数）、`pandora_actions/test/api_admin/support/test_admin_api.dart` 及相关既有前端测试扩展。
- 部署：ECS 实例现有 RAM 角色（`PandoraEcs`，沿用现有 OSS/Push ECS 角色凭据路径）新增最小权限 `ocr:RecognizeAllText`；允许访问 ECS 元数据服务与 `ocr-api.cn-hangzhou.aliyuncs.com`；不新增 `OCR_*` 环境变量、长期 AccessKey 或其它供应商配置，模型继续复用现有 `pandora.ai.*` 与 `AI_MODEL`。
