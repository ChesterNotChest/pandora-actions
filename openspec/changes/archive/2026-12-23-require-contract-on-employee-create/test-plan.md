# Test Plan

## backend--user

### Requirement: 新增员工必须与首份劳动合同原子创建

#### Scenario: 合法人员与首份合同原子创建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createSuccessLinksPendingObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicCommitsUserAndFirstContract
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditTrailMysqlTest.java::mixedRolesAndChannelsAppendOneEach
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/ConditionalReadRevisionMysqlTest.java::userCreateAdvancesAuthorizationRevisionAtCommit
- Assertion scope: 管理员通过 `POST /api/users` 提交合法人员字段、合法首份合同字段与本人有效待入职凭据，断言 HTTP 200 返回既有 `InitialPasswordDelivered` 形状且初始密码非空、后续详情/列表不出现密码、上传凭据（`uploadReceipt`/签名载荷）与对象信息（对象 Key/摘要/大小）不出现在后续用户详情、列表响应或合同投影；真实 MySQL 用例以方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)` 执行，断言恰好新增一名默认员工与一份引用上传对象 Key 的首份合同（编号/期限/起止/规范 `salary` 一致），同事务写入 `USER_CREATE` 与 `EMPLOYEE_CONTRACT_CREATE` 成功审计，合同详情与附件下载可正常读取；既有审计用例同步补合同 fixture、按新增合同审计更新断言并保持脱敏/单事件语义；生产入口的 `invalidateAuthorization()` 由 `UserService.create` 在可写事务内触发，提交时递增 authorization revision（既有 `NotificationTest/ConditionalReadRevisionMysqlTest.java::userCreateAdvancesAuthorizationRevisionAtCommit` 扩展并运行断言）。

#### Scenario: 缺合同或合同非法整单拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createRejectsMissingOrInvalidContract
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::createRejectsMissingContractAndKeepsUserCount
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::invalidMbtiOnCreateIsRejectedOverHttp
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [ ] pandora_server/src/com/pandora/server/tests/UserDepartmentTest/OrganizationPersonnelJsonTest.java::forbiddenFieldsIncludingNullAreRejected
- Assertion scope: 分别提交缺少 `contract`、缺合同编号/期限/签订日/开始日/固定结束日、非法月薪、凭据缺失/过期/跨管理员/非待入职凭据，断言 HTTP 400 `VALIDATION_FAILED` 且 `error.fields` 定位 `contract` 或 `contract.<字段>`/`contract.uploadReceipt`；断言用户数、合同数、成功审计数不变，已上传对象未被合同引用；既有 `UserControllerTest`/`UserServiceTest` 创建请求已补合法 `contract` 与测试 onboarding 端口，原 `username`/`idCard`/`mbti` 字段错误断言保持，且无合同请求不再被接受；既有 JSON 契约用例更新 `CreateRequest` 组件后继续拒绝生日/组织职位等禁用字段并接受 `contract`。

#### Scenario: 冲突或审计失败整体回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createConflictRollsBack
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicRollbackLeavesNoUserOrContract
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::onboardingAuditFailureRollsBackBoth
  - [ ] pandora_server/src/com/pandora/server/tests/AdminAuditLogTest/AuditFailureMysqlTest.java::failedCreateUsesNullTargetIdWithoutFabrication
- Assertion scope: 构造登录名/身份证重复、对象已被引用、合同保存失败与 `USER_CREATE`/`EMPLOYEE_CONTRACT_CREATE` 审计写入失败，断言人员与合同均不提交、无半写成功审计、authorization revision 不递增、仓库/HTTP 保持冲突或错误映射；重复身份证在岗/离职文案与 `existingUserId` 冲突字段及既有复职提示数据保持；既有失败审计用例更新合同 fixture 后仍断言失败目标/原因/事务语义不变，上传对象未被引用。

#### Scenario: 同凭据并发或复用仅成功一次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::sameReceiptConcurrentOnlyOneSucceeds
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createRejectsMissingOrInvalidContract
- Assertion scope: 两个并发事务/请求（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，与既有 `concurrentCreate` 同夹具模式）使用同一待入职凭据创建员工与首份合同，断言最多成功一条、仅一名用户、一份引用该对象的合同、对象只被引用一次，失败方整单回滚并返回冲突或字段/凭据错误；先后复用同一凭据并更改人员字段时同样不新增第二个用户/合同。

### Requirement: 注册初始化与既有人员路径不受首合同约束

#### Scenario: 首次管理员注册初始化无需合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AdminSetupHttpMysqlTest.java::emptyApplicationRegistersWithFixedCode
- Assertion scope: 扩展现有唯一 fresh isolated database 用例（不新增第二个成功注册方法/getter）：调用 `POST /api/admin/auth/setup` 完成首次管理员注册并验证原有空库/固定码/重复设置保护；扩展断言该请求无需 `contract` 字段或待入职凭据、不创建合同记录、不产生 `EMPLOYEE_CONTRACT_CREATE` 审计；既有 `AdminSetupFixedCodeTest` 回归。

#### Scenario: 既有资料编辑与复职无需合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::updateAndRestorePathsDoNotRequireContract
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::updateAndRestoreIgnoreFirstContractRequirement
- Assertion scope: 分别调用 `PUT /api/users/{userId}` 更新既有人员资料与 `POST /api/users/{userId}/restore` 复职，断言请求体无需 `contract`、权限/字段校验/响应形状与既有行为一致，不创建合同、不写 `EMPLOYEE_CONTRACT_CREATE` 审计，也不因缺少合同返回 `VALIDATION_FAILED`；既有 UserService 构造/更新/复职回归用例同步新构造器端口后保持断言。

### Requirement: 不存在用户只空锁且不泄露存在性

#### Scenario: 不存在用户只空锁

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserLifecycleLockSqliteTest.java::不存在用户只空锁，不创建记录
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java::missingUserDisableReturnsNotFoundWithoutCreatingRow
- Assertion scope: 锁对不存在目标用户影响 0 行、不创建记录；服务入口随后返回 `NOT_FOUND`，不以锁结果泄露存在性；复用既有已确认测试定位与断言。
- Coverage note: 待入职创建为附件引用互斥锁定上传管理员已有行的行为，由 `backend--employee-contract / 待入职首份合同引用与待入职附件清理保护 / 创建与清理交错时按上传者行锁互斥` 场景承接。

## backend--employee-contract

### Requirement: 新员工无 userId 的待入职上传与识别凭据

#### Scenario: 新员工上传与识别无需 userId

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadAndRecognitionWithoutUserId
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职上传走 multipart 单 file
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职识别发送凭据并解析六字段空值
- Assertion scope: 管理员向 `POST /api/employee-contract-uploads` 上传合法单个 PDF，断言返回既有 `UploadReceipt` 字段且响应不含对象 Key、数据库无用户/合同/草稿行；使用该凭据请求 `POST /api/employee-contract-recognitions` 断言返回六字段候选（缺失/单字段无效为 `null`，空白页跳过），不写任何表、不要求 `userId`；待入职识别入口在 OSS 读取前创建绝对 deadline，通过可推进时钟/fake 存储断言 OSS 读取或适配器 `tryLock(remaining)` 锁等待耗尽剩余预算时返回 `AI_UPSTREAM_FAILED`、不发起后续 OCR/模型调用且不创建 engine；替身 OCR/模型被正确调用且不调用外部模型 API，真实 native/runtime 中文 PDF 由基础变更既有测试类扩展覆盖；前端适配器断言待入职上传走 multipart 单 `file`、识别发送 receipt 并解析六字段及空值。

#### Scenario: 凭据作用域、角色与单文件约束

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptScopeAndRoleMatrix
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadSingleFileAndPdfLimits
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingAndUserReceiptsAreNotInterchangeable
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
- Assertion scope: 非管理员访问上传/识别/创建断言拒绝且无凭据或 OCR/模型调用；已有员工 v1 凭据调用待入职端点、待入职 v2 凭据调用已有员工创建/识别均被拒绝，断言无数据写入、无 OCR/模型调用；过期/篡改/跨操作者/对象大小或摘要不符凭据被拒绝；上传缺少 `file`/字段名错误/重复文件部分返回 400 `VALIDATION_FAILED` `error.fields.file` 且不写 OSS/凭据/审计，伪 PDF/超过 20 MiB 按既有规则拒绝。

### Requirement: 待入职首份合同引用与待入职附件清理保护

#### Scenario: 提交失败后待入职对象安全清理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingGraceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingDatabaseOrDeleteFailureKeepsObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicRollbackLeavesNoUserOrContract
- Assertion scope: 待入职上传后创建因校验/冲突/审计/数据库失败回滚，cleanup 在宽限期内保留对象；超过宽限期且在持上传管理员用户行锁事务内确认无合同时删除；数据库读取失败、删除失败或删除结果不明时不误删、对象仍存在时保留待后续轮次；断言待入职清理使用上传管理员用户行锁并在锁内二次查询引用，不伪造用户标识，无合同/用户残留。

#### Scenario: 已引用待入职对象不被清理

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createSuccessLinksPendingObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingGraceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingDisabledContractReferenceProtectsObject
- Assertion scope: 原子创建成功后合同 `attachment_object_key` 为待入职对象 Key，合同详情/附件下载读取同一对象；cleanup 持上传管理员用户行锁复核到已提交引用后跳过删除并保留对象与历史附件（含合同被停用后），后续可选新合同不重复引用同一对象。

#### Scenario: 创建与清理交错时按上传者行锁互斥

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::pendingCreateAndCleanupSerializeOnUploaderRowLock
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingCleanupLocksUploaderRowBeforeReferenceCheck
- Assertion scope: 使用可控交错（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，复用既有并发测试夹具与显式同步点/可控锁）在真实 MySQL 覆盖两种顺序：创建事务先持有上传管理员用户行锁并延迟提交时，清理事务等待同一锁，创建提交后清理在锁内查询到合同引用并跳过删除；清理事务先持有同一锁、锁内复核无引用并删除对象后提交，创建事务随后取得锁在锁内复核对象已不存在，返回 HTTP 400 `VALIDATION_FAILED` 定位 `contract.uploadReceipt`，不写入用户、合同或成功审计，不留下悬空引用。断言互斥来自数据库用户行锁并覆盖各自事务提交/回滚，不依赖 JVM 锁或仅加大宽限期。

## frontend--admin-personnel

### Requirement: 新增人员表单必传合同并自动识别预填

#### Scenario: 上传成功预填人员身份与首份合同字段

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::上传识别后预填人员与首份合同且可修改
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::新增表单显示首份合同区段并同步识别预填
- Assertion scope: 创建模式选择合法 PDF，断言先上传并自动调用待入职识别；识别返回姓名/身份证号/手机号/开始日期/结束日期/月薪非空值时对应输入预填且管理员可继续修改；合同编号保持建议值、签订日保持默认/可改、期限类型不被识别改写；对话框显示上传状态与首份合同区段并同步文本控制器。

#### Scenario: 识别失败或字段缺失保留并允许人工提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::识别失败保留附件凭据与表单并可重试或手填提交
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::选择/替换 PDF 上传失败与识别失败状态可见
- Assertion scope: 识别失败/超时/服务不可用时断言已选 PDF、有效 receipt、已填人员与合同字段不变，失败原因与重试入口可见；合法响应六字段全 `null`（无可识别字段）时断言显示无可识别字段提示并提供同凭据重试与人工手填入口、不预填、不显示失败原因；部分 `null` 且存在可识别字段时为成功态、仅将非 `null` 字段预填、其余保持可手填且不显示失败提示；`null` 字段不被填值；重试识别使用同一 receipt 不重新上传；重试或人工补齐必填项并具备有效 PDF 时可提交成功，失败/全空本身不阻断提交。

#### Scenario: 未上传或非法 PDF 阻断提交

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::新增人员必须上传合法 PDF 才可提交
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
- Assertion scope: 未选择 PDF、非 PDF/坏文件头/空文件/超过 20 MiB、上传未成功或失败时点击创建，断言附件字段旁就近提示错误、创建接口调用次数 0、其他人员与合同输入保留；识别失败本身不造成“未上传”提示或阻断有效表单。

#### Scenario: 人工字段、期限与编辑模式

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同固定期限日期校验与无固定期限清空
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::编辑资料不要求合同
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::编辑表单无首份合同区段
- Assertion scope: 断言表单可修改合同编号与默认业务当天签订日并提交；切换无固定期限清空/隐藏结束日期且请求 `endsOn=null`；固定期限缺结束日或结束早于开始显示字段错误且不请求；初始不填默认真实薪资；编辑模式不显示首份合同上传/合同字段、提交载荷不含 `contract`。

### Requirement: 新增人员原子提交与失败保留

#### Scenario: 完整表单提交原子创建成功

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员请求嵌套首份合同与待入职凭据
  - [ ] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新增成功后交付初始密码并保留继续分配
- Assertion scope: 断言控制器/适配器提交的 `POST /api/users` 请求同时含人员字段与 `contract`（编号、期限、日期、规范两位小数 `salary`、待入职 `uploadReceipt`）；页面测试断言成功响应后一次性初始密码对话框展示一次、继续分配归属入口保留、列表刷新且新员工与合同可见，不出现成功假象或半创建提示；既有 `PersonnelDraft`/模型/仓库默认实现相关测试同步 `firstContract` 后断言保持。

#### Scenario: 合同或人员字段错误就近回填并保留

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::合同字段与凭据错误回填并保留草稿
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::contract 字段错误映射到合同错误表
- Assertion scope: 服务端返回 `VALIDATION_FAILED`（`contract.salary`、`contract.uploadReceipt` 或人员字段）及网络/服务失败时，断言对应人员或合同字段旁显示错误、表单不关闭、已填内容/PDF/receipt 保留、不产生成功结果；适配器断言 `contract.*` 映射到 `contractFieldErrors` 而不丢失既有人员字段错误。

#### Scenario: 重复身份证冲突保留并走复职提示

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::重复身份证冲突保留表单与附件并展示复职入口
  - [ ] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员重复身份证映射在岗离职提示与复职入口
- Assertion scope: 服务端返回在岗/离职冲突及 `existingUserId` 时，断言适配器/控制器显示对应“已有此人（仍然在岗）”或“请为其办理复职（已离职）”与复职入口，不产生创建成功结果，人员与合同输入、已上传 PDF/receipt 保留且合同未创建。

### Requirement: 新员工首份合同附件复用共享预览入口

#### Scenario: 上传成功可预览首份合同本地 PDF

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::上传成功首份合同附件名可打开共享预览且不发附件请求
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同本地预览不要求userId且关闭不丢草稿
- Assertion scope: 上传成功后（识别中/识别失败/识别完成未提交）首份合同附件文件名可点击，断言调用 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes: ..., closeSignal: controller, isCurrent: ...})` 的共享入口替身并传入本地文件名、字节与表单控制器关闭信号；不要求 `userId`/`contractId`、不调用合同附件 OSS 读取、不创建第二套渲染器；关闭预览后表单、已选文件、receipt 与识别状态保持；识别中/失败不阻断预览入口。

#### Scenario: 替换失败与提交后预览状态

- Test/check:
  - [ ] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::替换或失败后关闭旧预览并清空入口
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::首份合同提交成功后附件预览切到已保存共享路径
- Assertion scope: 上传成功后替换 PDF、上传失败、清除/放弃或成功提交，断言通过共享入口 `closeSignal` + `isCurrent` 契约关闭旧预览/丢弃迟到资源、替换/失败后入口对应新状态或不可用、不显示旧字节；提交成功后首份合同按已保存合同的同一共享入口路径工作；已保存合同窗格预览/独立下载断言由 `preview-employee-contract-inline` 覆盖，本变更不重复修改其测试。
