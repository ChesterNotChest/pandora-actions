# Proposal

## Why

员工入职时应同时建立人员档案与首份劳动合同；当前管理员新增人员表单不要求上传合同，而合同上传凭据又要求已有 `userId`，直接要求先传合同会造成“先建人后传合同”的空窗或循环依赖。需要在不引入大型草稿平台的前提下，为新员工尚无 ID 时设计可关联的临时上传凭据，并把人员与首份合同作为一次原子写入。

## What Changes

- **BREAKING** 扩展管理员人员新增入口 `POST /api/users`（`UserController` 类级 `@RequestMapping("/api/users")` + `@PostMapping`）的录入请求：必须携带首份劳动合同对象 `contract`（合同编号、期限类型、签订日、起止日期、人民币月薪与待入职上传凭据）。人员创建与首份合同创建在同一数据库事务内一次完成；合同校验、冲突或审计失败时人员与合同全部回滚，不留下无合同人员或无人员合同。**仅约束管理员人员管理页新增表单路径** `AdminPersonnelPage._openCreate` → `PersonnelFormDialog` → `PersonnelFormController` → `BackendAdminPersonnelRepository.createPersonnel` → `apiUsersPost`（`POST /api/users`）。
- 明确不受影响路径：首次管理员注册初始化 `POST /api/admin/auth/setup`（`AdminSetupController.register` → `AdminSetupService`，独立于人员新增）、既有人员资料编辑 `PUT /api/users/{userId}`、复职 `POST /api/users/{userId}/restore`、离职与密码重置 MUST 保持原请求/响应与行为，不要求合同上传或合同创建。
- 新增管理员专属的新员工合同上传与识别端点：上传接受合法 PDF 并写入带上传管理员标识的待入职对象 Key `pending/{actorId}/{uuid}.pdf`，签发与当前管理员、待入职范围、对象、大小、摘要和时效绑定的待入职凭据；该凭据只可用于新员工识别与原子创建，不能用于已有员工合同创建，已有员工凭据也不能用于新员工流程。复用现有 HMAC 签名密钥、PDF 校验、20 MiB 上限、对象存储与回执有效期，不新增草稿表或草稿平台。识别复用基础变更既有最小 OCR/模型端口与统一截止时间/逐字段容错契约；**OCR 使用基础变更已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime，薪资采用旧测试合同清退后的统一模型，模型提取仍用原 AI_MODEL/DeepSeek**；本变更不新增 OCR 适配/依赖，不假设旧合同薪资读取/兼容/回退行为。
- 待入职对象 Key 由首份合同引用；人员与首份合同创建事务通过现有 `UserLifecycleLockPort` 对上传管理员用户行取数据库写锁，与清理事务对同一行的锁互斥，锁覆盖到提交/回滚。创建事务在锁内复核对象仍存在且与凭据匹配；清理事务持同一锁后二次查询无引用再删除对象。清理先完成时创建在锁内以 `contract.uploadReceipt` 原子拒绝且不写任何行，不留下悬空引用；创建先提交时清理锁内看到引用并保留对象。未引用对象沿用现有有界清理并在宽限期后回收，已引用对象受保护；提交失败或未知结果的安全口径与现有合同附件一致。
- 新增人员表单（仅创建模式）必须上传合同 PDF；上传成功后附件文件名可点击，通过 `preview-employee-contract-inline` 的共享预览入口 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})` 在同一页面弹窗预览本地 PDF 字节与文件名（调用 `bytes: selectedContractFile!.bytes, closeSignal: controller`），不要求 `userId`、不请求合同附件接口、不另造 PDF 渲染器/弹窗/Blob 管理；关闭预览不丢失表单与已选文件。既有合同窗格已保存/草稿附件预览与独立下载由该共享入口及对应变更实现，本变更不重复实现或修改其断言。
- 上传成功后自动识别，将非空姓名、身份证号、手机号预填到人员字段，将非空合同开始/结束日期与月薪预填到首份合同字段，管理员可确认修改。OCR/模型失败、整体不可解析、超时或字段缺失时保留已上传 PDF、有效凭据与表单当前内容，允许重试识别或人工填写后提交；有效 PDF 是必传项，识别不是提交门禁；识别不设业务页数上限/截断，空白页跳过，整次识别按统一截止时间在每页/模型前检查剩余预算失败后允许手填。
- 明确人工字段：合同编号沿用可修改建议值（新员工无编号时使用不含员工编号的建议格式），签订日默认业务当天并由管理员确认，期限类型由管理员选择；识别不返回或单字段无效为 `null` 的字段保持为空或当前值，不自动切换无固定期限、不虚构结束日期或薪资。编辑既有人员资料不要求合同上传。
- 创建成功的一次性初始密码交付、继续分配归属与刷新行为保持不变；识别与上传业务权限沿用管理员 `mng` 与管理员人员新增限制，不扩展员工、创始人或其它职位权限。所有测试仅扩展现有测试文件并做场景映射，不新增测试类/SPEC 检查器或 CI 门禁。

## Capabilities

### New Capabilities

（无；新识别业务归现有 `backend--employee-contract`，人员创建约束归 `backend--user`。）

### Modified Capabilities

- `backend--user`: 新增员工录入必须同时提交并原子创建首份劳动合同，缺少、非法或失败的合同请求整单拒绝且不留下孤立用户；同步修订既有「不存在用户只空锁且不泄露存在性」：不存在目标仍按空锁处理且不创建、不泄露存在性，待入职创建为附件引用互斥锁定上传管理员已有用户行，新员工 `userId` 在提交事务建立新行时生成；注册初始化、资料编辑与复职等既有路径不受影响。
- `backend--employee-contract`: 增加新员工无 `userId` 时的待入职上传凭据、上传/识别端点、首份合同关联、跨作用域拒绝与待入职对象清理保护。
- `frontend--admin-personnel`: 新增人员表单必须上传合同 PDF、上传成功后复用共享预览入口、自动识别并预填人员身份与首份合同字段，支持确认修改、失败保留与重试/人工提交，并提交到原子创建契约。

## Impact

- 后端：`UserController`、`UserDtos.CreateRequest`（新增 `contract` 组件）、`UserService.create`（保留 `invalidateAuthorization()` 并在可写事务内执行缓存失效）、`UserModule/UserOperations`、新增最小跨模块 onboarding 端口、`EmployeeContractController`、`EmployeeContractDtos`、`EmployeeContractService`、`EmployeeContractModule/EmployeeContractAttachments`、`EmployeeContractOperations`、`EmployeeContractCleanupService`、`EmployeeContractRepository`、现有 `UserLifecycleLockPort`（创建与待入职清理共用上传管理员用户行锁）。
- 受影响的既有后端测试/入口（必须同批更新，不保留无合同生产旁路）：`UserTest/UserServiceTest.java`（`setUp` 构造器、`create(String)` helper、`createRequestCarriesNoPassword` 组件列表、全部 `new UserDtos.CreateRequest` 创建校验用例、直接 `new UserService(...)` 构造点）、`UserTest/EmploymentDurationTest.java`（`new UserService(...)` 注入测试 fake onboarding port 并补合法合同/凭据 fixture）、`UserTest/UserActiveCountTest.java`、`UserTest/UserActiveCountHttpTest.java`、`UserTest/UserSearchSqliteTest.java`（直接 `new UserService(...)` 调用点/helper 同批注入 fake 并补合同 fixture）、`UserTest/UserControllerTest.java`（standalone 构造、`userJson`、`duplicateIdentityReturnsOriginalUserIdWithoutCreatingAccount`、`invalidMbtiOnCreateIsRejectedOverHttp`、`unknownFieldsOnUserRequestsAreRejectedOverHttp`）、`UserTest/UserRequestJsonContractTest.java`、`UserDepartmentTest/OrganizationPersonnelJsonTest.java`、`AdminAuditLogTest/AuditFailureMysqlTest.java`（`failedCreateUsesNullTargetIdWithoutFabrication`）、`AuditRedactionTest.java`（`rawRequestAndSensitiveFieldsAreAbsent`、`snapshotsOmitSecretsAndRawPayload`）、`AuditTrailMysqlTest.java`（`mixedRolesAndChannelsAppendOneEach`、`profileOrganizationGoalActionsUseFixedCodes`）、`integration/TaskMergeCompositionMysqlTest.java`（`createUser` 输入）、`UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode`（扩展现有单一 fresh DB 用例断言，不另造并行注册成功用例）、`EmployeeContractTest/EmployeeContractHttpTest.java`/`EmployeeContractMysqlTest.java`/`EmployeeContractBusinessDateTest.java`/`EmployeeContractOssTest.java`/`EmployeeContractCleanupTest.java`、`SecurityTest/SecurityFileTest.java`（合同构造器/夹具）。
- 契约与前端：重新导出 OpenAPI 并生成客户端；`personnel_form_controller.dart`、`personnel_form_dialog.dart`、`personnel_repository.dart`、`api/backend_personnel_repository.dart`、`employee_contract_models.dart`、`employee_contract_repository.dart`、`api/backend_employee_contract_repository.dart`、`pandora_actions/lib/admin/pages/admin_personnel_page.dart`；受影响的既有前端测试：`personnel_form_controller_test.dart`、`personnel_form_dialog_test.dart`、`personnel_models_test.dart`、`personnel_repository_default_test.dart`、`backend_personnel_repository_test.dart`、`admin_personnel_page_test.dart`、`backend_employee_contract_repository_test.dart`、`fake_personnel_repository.dart`/`fake_employee_contract_repository.dart`。
- 依赖：依赖 `add-contract-recognition-and-salary` 统一的新合同 `salary` 口径与识别端口/契约（OCR 采用本地 WeChatOCR-SDK v0.2.1/JNA 5.14.0 与官方 Linux runtime；本变更适配、glibc 业务镜像与 CD 运行包交付由基础变更统一提供，不做旧数据兼容/回退/nullable 过渡）；依赖 `preview-employee-contract-inline` 的共享预览入口并按其 `closeSignal` + `isCurrent` 契约接入新员工表单。无新增权限矩阵；OCR 业务故障测试使用 fake/替身，真实 native/runtime 中文 PDF 由基础变更既有测试覆盖，不调用外部模型 API。
