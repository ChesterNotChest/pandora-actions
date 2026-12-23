# Test Plan

## backend--employee-contract

### Requirement: 管理员上传凭据合同的模型图片字段识别

#### Scenario: 成功识别六字段与空值

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionReturnsSixFieldsAndNulls
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionUsesConfiguredModelAndResponseFormatModes
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::firstGenerationHasNoTools
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::revisionBodyHasSingleForcedTool
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::missingConfigurationListsOnlyNames
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::upstreamFailureLogsOnlySafeMetadata
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::successfulToolCallLogsUsageWithoutArguments
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别请求发送 receipt 并解析六字段空值
- Assertion scope: `recognitionReturnsSixFieldsAndNulls` 改为页图模型替身后断言六字段输出：合法字段保留，缺失/空白/单字段类型、日期、月薪非法时为 `null`，日期 `yyyy-MM-dd`，`salary` 两位小数正金额，不写人员/合同、不保存识别结果；计划新增 `recognitionUsesConfiguredModelAndResponseFormatModes` 断言实际请求的 `model` 等于配置 `AI_MODEL`（非硬编码或新模型）、`json_object`/`json_schema`/`none` 三种 `response_format` 模式按配置进入请求且只发起一次模型调用；既有报告回归用例断言普通生成/修订请求体、工具、缺失配置提示与错误元数据日志不变；前端适配器既有用例断言凭据发送、六字段与 `null` 解析不变。
- Coverage note: `ExternalModelClientTest`/`ExternalModelClientTraceTest` 与前端适配器为已核对既有用例；`recognitionReturnsSixFieldsAndNulls` 计划替换 OCR 夹具为模型页图替身；`recognitionUsesConfiguredModelAndResponseFormatModes` 计划在现有 `EmployeeContractHttpTest` 新增。

#### Scenario: 模型按序读取中文 PDF 页图

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::modelReadsChinesePdfPageImagesInOrder
  - [ ] scripts/ci/tests/test_deployment_contract.py::test_runtime_image_contains_only_the_application_jar
  - [ ] scripts/ci/tests/test_deployment_contract.py::test_wechat_ocr_runtime_and_jna_are_absent_from_image_and_ci
  - [ ] scripts/ci/tests/test_deployment_contract.py::test_single_application_container_and_no_frontend_server
  - [ ] scripts/ci/tests/test_deployment_staging.py::test_successful_upload_replaces_old_target_jar
  - [X] scripts/ci/tests/test_deployment_contract.py::test_resource_limits_swap_and_healthcheck
- Assertion scope: `modelReadsChinesePdfPageImagesInOrder` 使用内容可区分的多页 PDF 夹具（含空白页和超长边页面），捕获唯一一次 `/chat/completions` 请求：用户 `content` 按原页序包含全部页的 `image_url` 且 URL 为 `data:image/jpeg;base64,...`；逐页解码 JPEG 断言各页可见内容与页序一致、约 150 DPI 尺寸与宽高比保持、超长边页等比缩放到约 2000px；无业务页数上限、不截断、不发送 PDF `file` 块/外链、`callCount==1`，模型返回六字段候选。`test_runtime_image_contains_only_the_application_jar` 更新后断言镜像无 OCR runtime/`LD_LIBRARY_PATH`/OCR 路径且保留 JDK 21 与既有健康检查/非 root 约束；计划新增 `test_wechat_ocr_runtime_and_jna_are_absent_from_image_and_ci` 断言 `pandora_server/pom.xml` 无 JNA、`deploy/prepare-wechat-ocr-runtime.sh` 不存在、`Jenkinsfile`/`deploy/deploy-dev.sh` 无 OCR 运行包准备/挂载/解包/staging 校验、`.dockerignore` 无运行包例外；`test_single_application_container_and_no_frontend_server` 同步更新移除 OCR 临时测试容器后的容器计数断言；staging 用例在去除运行包夹具后保持 jar 替换/失败保留断言；健康检查/资源限制既有用例保持。
- Coverage note: `modelReadsChinesePdfPageImagesInOrder` 与 `test_wechat_ocr_runtime_and_jna_are_absent_from_image_and_ci` 为计划在既有测试文件新增的具名测试；部署契约/staging 现有 OCR 断言计划更新；两页图片单请求已在当前模型/原有配置真实验证，本测试计划以本地替身固化请求结构、页序与几何断言，不发起外部模型调用。

#### Scenario: 凭据、权限与角色隔离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionEndpointRequiresAdminAndValidReceipt
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptCrossScopeRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingAndUserReceiptsAreNotInterchangeable
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
- Assertion scope: 员工/创始人/部门负责人/团队长等非管理员访问已有员工与待入职识别端点均被拒绝且不返回字段或合同信息；已有凭据与待入职凭据不得跨入口/跨目标/跨操作者使用，过期、篡改、对象大小或摘要不符返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.uploadReceipt`），模型调用次数为 0、无人员/合同/审计写入、响应不泄露凭据或对象 Key；仅管理员本人对应范围有效凭据可识别。
- Coverage note: `recognitionEndpointRequiresAdminAndValidReceipt` 与 `pendingReceiptCrossScopeRejected` 现有断言仅覆盖部分权限/跨范围，计划扩展补全两入口非管理员识别、双向跨范围、对象摘要不符、模型调用计数、无写入与响应脱敏；两个 OSS 既有用例断言凭据不可互换与对象大小/摘要校验，保持 `[X]`。

#### Scenario: 模型或整体不可解析失败不造数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionUpstreamFailureKeepsReceipt
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelFailureReturnsUpstreamError
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelHttpFailureMapsToUpstreamFailed
- Assertion scope: 模型未配置、非 2xx、超时、空内容或整体非 JSON/非对象时返回 HTTP 502 `AI_UPSTREAM_FAILED`，响应不含候选字段，不创建/修改人员与合同、不改变上传凭据与对象；失败后同一凭据重试成功可返回六字段；单字段无效仍按成功场景返回 `null`，不属于整单失败。计划新增 `recognitionModelHttpFailureMapsToUpstreamFailed` 以本地 OpenAI 兼容 HTTP 替身覆盖实际非 2xx/超时/畸形响应的共享模型层映射；高层 fake 用例覆盖失败传播与重试保留。
- Coverage note: 两个既有识别失败/重试用例计划从 OCR 失败夹具改为模型失败夹具；`recognitionModelHttpFailureMapsToUpstreamFailed` 为计划新增具名用例；共享层 500/200 与安全日志映射由既有 `ExternalModelClientTraceTest::upstreamFailureLogsOnlySafeMetadata` 覆盖；不调用外部模型。

#### Scenario: 外部网络不占事务且不泄露内容

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionExternalCallsHoldNoTransactionOrLock
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionLogsExcludeSensitiveContent
- Assertion scope: 在模型请求等待门处断言识别不持有数据库事务、不持员工行锁且并发合同写事务可完成；捕获日志与错误响应断言不含身份信息、姓名、手机号、薪资、凭据、对象 Key、PDF 正文/原文、页图 base64 data URL、提示词/请求体或模型原始响应。
- Coverage note: 两个既有用例计划将 OCR 回调/原文夹具替换为模型等待门与页图敏感内容断言。

### Requirement: 合同识别统一截止时间与请求超时一致

#### Scenario: 剩余预算不足停止后续识别

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionDeadlineStopsBeforeNextPageOrModel
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelRequestTimeoutUsesRemainingDeadline
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::readDeadlineCoversFullBodyAndClosesSlowStream
- Assertion scope: 已有员工与待入职两入口均在读取 OSS 前创建同一绝对 deadline（`min(pandora.ai.read-timeout-seconds, 180秒)`），并传入 OSS 完整 body 读取/校验、PDF 逐页渲染/编码与模型请求；预算在渲染/编码前或模型请求前耗尽时立即返回 `AI_UPSTREAM_FAILED`，不再渲染后续页且模型调用次数为 0；模型 HTTP 实际请求超时取配置读取超时与剩余预算的较小值；单次模型请求只包含全部页面一次（`callCount==1`、页数等于 PDF 页数），不重试、不分页、不截断；配置 60/180/300 秒时预算分别为 60/180/180 秒。
- Coverage note: `recognitionDeadlineStopsBeforeNextPageOrModel` 现有仅普通员工入口的 OCR 回调推进时钟与 `readVerified` deadline 捕获，计划移除 OCR 回调并补渲染循环预算停止；计划新增 `recognitionModelRequestTimeoutUsesRemainingDeadline` 断言模型实际有效超时与单请求/全页数，新增 `pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline` 覆盖待入职入口同一 deadline；OSS 两个既有用例断言保持。

#### Scenario: 浏览器调用显式使用统一超时

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别调用显式传递requestTimeout预算
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职识别调用显式传递requestTimeout预算
- Assertion scope: `recognizeContract` 与 `recognizeOnboardingContract` 实际 API 调用均显式传 `Duration(seconds: 180)`（`lastRequestTimeout == 180s`），不沿用普通请求默认 30 秒；普通列表请求 `lastRequestTimeout` 仍为空以沿用默认超时。
- Coverage note: 既有 `识别调用显式传递requestTimeout预算` 已断言已保存员工入口 180 秒及普通列表默认；计划在现有适配器测试文件新增 `待入职识别调用显式传递requestTimeout预算` 断言待入职入口 180 秒。

### Requirement: 新员工无 userId 的待入职上传与识别凭据

#### Scenario: 新员工上传与识别无需 userId

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadAndRecognitionWithoutUserId
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职上传走 multipart 单 file
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职识别发送凭据并解析六字段空值
- Assertion scope: 待入职上传返回既有 `uploadReceipt`/文件名/大小/到期时刻且响应不含对象 Key，待入职对象 Key 形态为 `pending/{actorId}/{uuid}.pdf` 且 `actorId` 为上传管理员、UUID 为合法结构；成功识别使用该有效待入职凭据读取同一已校验 PDF，在 OSS 读取前创建并传递同一 180 秒 deadline，全部页图一次模型请求返回六字段（无效字段 `null`），不要求/创建 `userId`、不写人员/草稿/合同/审计；前端 multipart 单 `file` 与六字段解析断言保持。
- Coverage note: `pendingUploadAndRecognitionWithoutUserId` 现仅覆盖上传与篡改凭据拒绝，计划扩展有效待入职识别断言或由新增具名 `pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline` 覆盖有效识别/页图单请求/OSS 前 deadline/六字段/无 userId 与落库；`pendingReceiptBindsActorScopeAndExpiry` 现只检查前缀，计划补完整 Key 形态与 UUID 结构断言。

#### Scenario: 凭据作用域、角色与单文件约束

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptScopeAndRoleMatrix
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadSingleFileAndPdfLimits
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptCrossScopeRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingAndUserReceiptsAreNotInterchangeable
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
- Assertion scope: 非管理员上传或识别端点均被拒绝且不调用模型/不写数据；已有员工与待入职凭据双向跨入口/跨操作者/过期/篡改/对象大小或摘要不符返回 `VALIDATION_FAILED`（`uploadReceipt`），模型调用次数为 0、无数据写入、响应不泄露凭据或对象 Key；上传缺 `file`/字段名错误/重复文件部分/伪 PDF/超过 20 MiB 按既有单文件规则拒绝；`pendingReceiptBindsActorScopeAndExpiry` 同时验证 Key 形态与 UUID 结构。
- Coverage note: `pendingReceiptScopeAndRoleMatrix` 现仅覆盖上传非管理员拒绝，`pendingReceiptCrossScopeRejected` 现覆盖部分跨范围与创建拒绝，计划扩展两用例补全两入口非管理员识别、双向跨范围、模型调用计数、无写入与响应脱敏；`pendingUploadSingleFileAndPdfLimits` 与 OSS 互斥用例既有断言直接覆盖单文件/20 MiB 与凭据不可互换，保持 `[X]`；`pendingReceiptBindsActorScopeAndExpiry` 计划补 Key 形态与 UUID 断言。

## frontend--admin-personnel

### Requirement: 已有员工合同上传后识别预填与差异警告

#### Scenario: 上传成功后自动预填合同字段

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::上传成功后自动识别并仅预填非空合同日期与月薪
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::当前无固定期限时不写入识别结束日期
- Assertion scope: 上传成功后自动以同一凭据调用识别，仅非空 `startsOn`/`endsOn`（仅固定期限）/`salary` 预填草稿，合同编号/签订日/期限类型不变，部分 `null` 为成功态且不覆盖既有值，字段可继续手改。

#### Scenario: 识别失败保留附件与表单并可重试或手填

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败保留已上传 PDF 凭据与表单并可重试同一凭据
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::全空识别显示无可识别字段提示并允许重试或手填
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败或缺失仍可人工补齐后提交
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别失败或无可识别字段显示提示与重新识别入口且保留附件状态
- Assertion scope: 识别失败/超时/暂不可用或全 `null` 时保留 PDF、receipt 与表单，显示失败原因/无可识别字段提示并可同凭据重试或手填；字段缺失不填默认值，管理员补齐必填字段后即使未识别成功仍可提交，失败/全空本身不阻断提交。

#### Scenario: 三个身份字段分别显示差异警告且不阻断提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::附件后按字段显示身份证号姓名手机号差异警告并同时显示识别值与员工值
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::身份差异警告不阻断人工提交且不修改员工资料
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别匹配或 null 字段不显示警告
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::无 employee 快照或识别未成功时不显示警告
- Assertion scope: 身份证号/姓名/手机号分别与当前员工不符时在附件区后按字段显示字段名、识别值与员工值（空值显示未填写）；匹配或 `null` 不显示警告；警告不修改员工资料、不阻断合同提交且提交不采用识别身份值。

#### Scenario: 手改保护、提交清理与迟到结果丢弃

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::管理员手改字段不被迟到识别覆盖
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::提交成功后清空识别警告与人工修改并隔离下一草稿
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切换员工保留各自手改保护且不串用迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::替换文件或切换员工丢弃迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::切换员工或替换文件后旧警告消失
- Assertion scope: 手改字段不被迟到识别覆盖；提交成功后识别结果/错误/警告清空，下一草稿不残留旧警告或旧手改保护且迟到响应不写入新草稿；切换员工时各自手改保护隔离保存/恢复，替换文件/切换员工/迟到响应丢弃旧识别与警告。
- Coverage note: 本 Requirement 仅移除 OCR 失败表述；既有预填、薪资、校验、界面测试断言保持，不重复引入主规格已覆盖的新增人员表单、原子提交与共享预览测试。
