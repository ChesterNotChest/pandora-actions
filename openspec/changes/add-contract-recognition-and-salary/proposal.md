# Proposal

## Why

劳动合同缺少人民币月薪事实，上传后仍需管理员手抄身份及合同字段。新增必填正月薪、OCR 与模型识别候选值，为入职和续签表单提供同一基础能力；旧测试合同按既有授权清退后单向升级。OCR 服务与费用方案待确认。

## What Changes

- **BREAKING** 合同增加必填正月薪 `salary`，以精确十进制两位小数字符串交付。单向迁移清退旧测试合同记录，再添加 `DECIMAL(18,2) NOT NULL CHECK (salary > 0)`；保留人员及其他业务表。
- 新增管理员专属合同识别端点：对本次有效上传凭据对应的真实 PDF，先经外部 OCR 服务读取全部页面文本（空白页跳过、不截断、不设业务页数上限），再复用现有 AI 配置与 HTTP 技术通道由语言模型提取六字段候选 JSON（身份证号、姓名、手机号、合同开始/结束日期、月薪）。整次识别使用统一截止时间，采用 `min(pandora.ai.read-timeout-seconds, 180秒)` 总预算，在每页 OCR 与模型调用前检查剩余预算，不足/超时立即失败并不再发起后续调用；浏览器识别请求通过实际 API 调用 `requestTimeout` 参数传递覆盖后端总预算的超时。模型输出仅整体不可解析时失败；整体可解析时逐字段校验，单字段缺失/无效为 `null`，其余合法字段照常返回，管理员手填修正，不造数据、不落库、不自动修改人员/合同。
- **待确认（候选设计未决）**：OCR 供应商与收费服务选择。已调研候选包括阿里云官方 OCR（如按页调用 `RecognizeAllText` 或文档智能异步解析），详见 design；确认前不固定供应商、SDK 依赖、ECS RAM 策略或付费调用实现，仅定义最小 OCR 端口与识别流程；确认后再补适配器与部署项。测试全部使用替身，不调用真实付费 API。
- 从 `ExternalModelClient` 抽出最小共享模型 HTTP 技术层（仅复用现有 AI 配置、HTTP 通道与必要错误映射；不引入通用 agent 框架），报告与合同识别各自使用独立提示词/契约；OCR 保持最小端口设计，不新增无必要 `OCR_*` 配置或同类多接口。
- 前端合同窗格增加月薪展示与新建合同月薪输入/静态校验，并具备合同识别适配器与响应模型；既有合同/安全测试中的合同请求构造器与夹具同步纳入修改范围。附件同页预览不另造实现，依赖 `preview-employee-contract-inline` 的共享入口。
- 全部测试为既有测试文件扩展与场景映射，不新增测试类/SPEC 检查器；外部 OCR/模型调用测试使用替身，不调用付费 API。

## Capabilities

### New Capabilities

（无；识别业务归现有 `backend--employee-contract`。）

### Modified Capabilities

- `backend--employee-contract`: 增加新合同月薪事实与校验；增加管理员上传凭据后的 OCR/模型识别候选字段合同、统一截止时间与请求超时一致、失败与隐私约束。
- `frontend--admin-personnel`: 合同详情展示月薪，新合同表单必填并校验人民币月薪；合同识别适配器与模型作为接口基础。

## Impact

- 后端：`pandora_server/src/com/pandora/server/schema/EmployeeContract.java`、`requests/EmployeeContractDtos.java`、`services/EmployeeContractService.java`、`services/EmployeeContractModule/`（最小 `ContractOcrClient` 端口、`EmployeeContractRecognition`、候选供应商适配器待确认后实现）、`controller/EmployeeContractController.java`、`repositories/EmployeeContractRepository/`、`services/AIReportModule/ExternalModelClient.java`、最小共享 AI 组件；新增/更新既有测试：`EmployeeContractTest/EmployeeContractBusinessDateTest.java`、`EmployeeContractHttpTest.java`、`EmployeeContractMysqlTest.java`、`EmployeeContractOssTest.java`、`SecurityTest/SecurityFileTest.java`、`AIReportTest/ExternalModelClientTest.java`、`ExternalModelClientTraceTest.java` 等（合同构造器新增 `salary` 的既有调用点同步更新）。
- 契约与前端：重新导出 `pandora_server/openapi.json` 并生成客户端；`pandora_actions/lib/admin/features/personnel/employee_contract_models.dart`、`employee_contract_controller.dart`、`employee_contract_repository.dart`、`api/backend_employee_contract_repository.dart`、`widgets/employee_contract_pane.dart`、`pandora_actions/lib/core/api/backend_api.dart`（`invoke` 增加可选 `requestTimeout` 参数）、`pandora_actions/test/api_admin/support/test_admin_api.dart` 及相关既有前端测试扩展。
- **待用户确认**：OCR 供应商与收费服务选择，确认后固定适配器、SDK 与部署权限。
- 部署：仅在用户确认 OCR 供应商后补充对应 SDK 依赖、ECS 实例 RAM 角色最小权限/网络或其它供应商凭证配置；复用现有 `pandora.ai.*` 超时/模型配置，不新增无必要 `OCR_*` 配置。
