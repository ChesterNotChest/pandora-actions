# Tasks

## 1. 合同月薪事实与单向迁移

- [ ] 1.1 按 design D1 创建薪资迁移，清退旧测试合同后添加 `salary DECIMAL(18,2) NOT NULL CHECK (salary > 0)`；更新 `EmployeeContract`、`EmployeeContractDtos`、`EmployeeContractOperations` 的构造、校验、保存、重试比较和读取，日期继续使用 DATE。实施时按最新 dev 衔接可用迁移编号，并同步实际迁移文件引用。扩展并运行 test-plan 中 `EmployeeContractMysqlTest`、`EmployeeContractHttpTest` 用例，覆盖 `backend--employee-contract / 劳动合同人民币月薪必填且为正十进制金额 / 合法月薪入库与读回、非法或缺省月薪整单拒绝、旧测试合同清退后单向升级薪资`。
- [ ] 1.2 按 design D5 更新既有合同/安全测试中的实体、请求构造器和前端 `support/fake_employee_contract_repository.dart` 夹具，提供合法正月薪并保留原有断言；运行对应 `EmployeeContractTest`、`SecurityFileTest` 及前端人员合同测试，验证新增必填字段后的编译和原有合同行为。映射同一 Requirement 的 `合法月薪入库与读回、非法或缺省月薪整单拒绝`。

## 2. OCR 与现有模型通道复用

- [ ] 2.1 按 design D2 在 `EmployeeContractModule` 实现 `ContractOcrClient` 和 `AliyunContractOcrClient`，添加确定的 OCR SDK 依赖；复用 PDFBox 按页渲染与 ECS RAM 角色凭据，调用 `RecognizeAllText(Type=Advanced)` 并按页序解析文字，处理官方图片约束、空白页、剩余预算和上游错误。按 design 补充部署所需 `ocr:RecognizeAllText` 权限说明。验证 Maven 编译、既有依赖解析与 test-plan 中多页/空页、失败与截止时间用例；使用替身验证，不发起付费 OCR 调用。映射 `backend--employee-contract / 管理员上传凭据合同的 OCR 与模型字段识别 / 成功识别六字段与空值、OCR 或整体不可解析失败不造数据`，以及 `合同识别统一截止时间与请求超时一致 / 剩余预算不足停止后续识别`。
- [ ] 2.2 按 design D3 提取 `services/shared/ai/OpenAiCompatibleModelClient` 的现有 HTTP 技术层，使 `ExternalModelClient` 保留原报告 schema、修订工具、配置、错误码及日志行为；在 `EmployeeContractRecognition` 实现六字段 JSON、逐字段无效置 null 与整次 deadline，继续使用 `AI_MODEL`。运行既有 `ExternalModelClientTest`、`ExternalModelClientTraceTest` 及 test-plan 指定识别用例，验证报告回归和识别字段、整体失败、剩余预算。映射前述识别 Requirement 的 `成功识别六字段与空值、OCR 或整体不可解析失败不造数据`，以及统一截止时间 Requirement 的 `剩余预算不足停止后续识别`。

## 3. 识别端点、契约与客户端超时

- [ ] 3.1 按 design D4 接入 `EmployeeContractController` 与无事务的 `EmployeeContractService.recognize`，复用上传凭据及受控 OSS 读取，保持当前管理员权限与字段错误映射。扩展并运行 `EmployeeContractHttpTest`、`EmployeeContractOssTest` 的 test-plan 用例，覆盖 `backend--employee-contract / 管理员上传凭据合同的 OCR 与模型字段识别 / 凭据、权限与角色隔离、外部网络不占事务且不泄露内容、OCR 或整体不可解析失败不造数据`。
- [ ] 3.2 导出 OpenAPI 并按现有 `scripts/ci/check_contract.py --refresh` 流程刷新客户端；在合同 repository/model 接入薪资与识别响应，在 `AdminApi.invoke`/`BackendApi.invoke` 及所有实现（含审计适配器）转发可选 `requestTimeout`，识别请求上限为 180 秒。更新 `TestAdminApi` 并运行 test-plan 中 API 适配器、后端预算用例，覆盖 `backend--employee-contract / 合同识别统一截止时间与请求超时一致 / 浏览器调用显式使用统一超时、剩余预算不足停止后续识别`；核对后端配置 60/180/300 秒时预算分别为 60/180/180 秒。

## 4. 月薪输入与只读展示

- [ ] 4.1 按 design D1/D4 更新 `employee_contract_models.dart`、`EmployeeContractRules`、controller 与 `employee_contract_pane.dart`：详情展示月薪，新建表单提供必填月薪输入及提交前静态校验，提交规范两位小数字符串。运行 test-plan 中 controller、pane、API 适配器用例，覆盖 `frontend--admin-personnel / 合同月薪展示与表单校验 / 合法月薪规范化提交与展示、非法月薪就近拦截、已提交合同只读展示月薪`。

## Workflow follow-up

- 接线和界面验收完成后执行官方 verify，同步主规格及 Anvil sidecar，再归档本 change；新员工与已有员工表单消费同一识别基础能力。
