# Test Plan

## backend--employee-contract

### Requirement: 劳动合同人民币月薪必填且为正十进制金额

#### Scenario: 合法月薪入库与读回

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::salaryPersistedAndReturned
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::salaryValidationAndProjection
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders
  - [x] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent
- Assertion scope: 在既有 MySQL/HTTP 用例中扩展固定期限、无固定期限创建并提交 `12000`、`12000.5`、`9999999999999999.99`，断言创建响应/详情/分页均返回规范字符串 `"12000.00"`、`"12000.50"`、`"9999999999999999.99"`，数据库按精确十进制保存并可读回；既有 `EmployeeContractBusinessDateTest`/`EmployeeContractHttpTest`/`EmployeeContractMysqlTest`/`SecurityFileTest` 的合同请求构造器与夹具同步补 `salary` 并保持原断言；迁移清退另由下列升级场景覆盖。

#### Scenario: 非法或缺省月薪整单拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::salaryValidationRejects
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::salaryValidationRejects
- Assertion scope: 分别提交缺失/空白/`0`/负数/`12.345`/`1e3`/超过 16 位整数或超范围的 `salary`，断言 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.salary` 存在、该员工合同数为 0；上传但未创建合同的对象仍未被引用，供清理测试覆盖；迁移清退由升级场景独立覆盖。

#### Scenario: 旧测试合同清退后单向升级薪资

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::salaryMigrationClearsLegacyContracts
- Assertion scope: 在升级前合同表夹具中保存旧测试合同，执行实际 V69 迁移，断言旧合同清退、人员记录保持、salary 为 DECIMAL(18,2) 非空且数据库拒绝 0/负金额，新合同可保存正月薪。
- Coverage note: 在既有 EmployeeContractMysqlTest 扩展真实数据库用例，覆盖合同表升级与旧测试合同清退。

### Requirement: 管理员上传凭据合同的 OCR 与模型字段识别

#### Scenario: 成功识别六字段与空值

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionReturnsSixFieldsAndNulls
  - [x] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别请求发送 receipt 并解析六字段空值
- Assertion scope: 替身 OCR 返回含空白页的多页文本、替身模型返回可解析 JSON 对象（含缺失、`null` 及单字段日期/月薪/类型无效），断言 HTTP 200 返回六字段：合法字段保留、各无效单字段为 `null`、日期 `yyyy-MM-dd`、`salary` 两位小数正金额字符串；空白页不导致整份失败、文本未截断；断言不新增/修改 `employee_contract` 与 `app_user` 行、不保存识别结果；前端适配器断言发送 `uploadReceipt` 并解析六字段（含 `null`），`startsOn`/`endsOn` 严格 `yyyy-MM-dd` 解析为本地 `DateTime` 且无时区漂移。

#### Scenario: 真实本地 OCR 读取中文 PDF

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::wechatOcrRecognizesChinesePdfWithPackagedRuntime
- Assertion scope: 在 Jenkins 既有后端测试阶段临时启动的 Ubuntu 24.04（glibc 2.39 且安装 `libglib2.0-0t64`）JDK 21 测试容器内，复用准备好的 `/opt/wechat`、`/opt/wechat-ocr-sdk` 运行包与既有 MySQL 测试隧道，真实 `WechatContractOcrClient` 对含固定中文合同关键字段的一页/多页 PDF 逐页识别，断言返回文本包含预期中文关键字、页序正确、空白页跳过且未截断；断言调用返回后无 `wxocr`/`wechatocr-worker` 子进程残留、临时文件清理，作为 result/engine 释放的间接观测（不直接探测 native 句柄）；该用例为既有 `EmployeeContractHttpTest` 扩展，由既有后端测试流程在既有 Jenkins 测试阶段运行该既有测试类（不新增测试类、CI 门禁、预检或模拟部署，不改宿主机 agent 镜像/不新增常驻服务）。
- Coverage note: 真实 native/runtime 功能与交付权重/worker/引擎加载由本行覆盖，执行环境与最终镜像一致（Ubuntu 24.04/glibc 2.39/`libglib2.0-0t64`/JDK21），result/engine 销毁通过无子进程/无临时文件间接验证（不新增 native 探测框架）；六字段解析、单字段 `null`、失败/超时/截止时间/非事务/日志场景继续由 fake `ContractOcrClient` 与模型替身覆盖，不调用外部模型 API。

#### Scenario: 凭据、权限与角色隔离

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionEndpointRequiresAdminAndValidReceipt
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
- Assertion scope: 对员工、创始人、部门负责人、团队长等非管理员请求断言拒绝且响应不含识别字段或合同信息；管理员使用他人/他员工/过期/伪造凭据、对象大小或摘要不符的凭据请求识别，断言返回 400 `VALIDATION_FAILED`（`error.fields.uploadReceipt`）且 recording OCR/模型替身调用次数为 0、无数据写入；仅管理员本人本员工有效凭据返回六字段且不泄露对象 Key。

#### Scenario: OCR 或整体不可解析失败不造数据

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionOcrFailureDoesNotCallModel
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionUpstreamFailureKeepsReceipt
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelFailureReturnsUpstreamError
- Assertion scope: 覆盖 OCR 全空/上游异常/超时（断言模型未被调用）、模型未配置/超时/整体非 JSON 或非对象（断言返回 `AI_UPSTREAM_FAILED` 502 且无候选字段、无用户/合同变更）；单字段无效不在此失败集合，由成功场景断言为 `null`；失败后断言已上传对象与凭据仍有效、响应不含候选字段；随后重试成功可返回真实六字段。

#### Scenario: 外部网络不占事务且不泄露内容

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionExternalCallsHoldNoTransactionOrLock
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionLogsExcludeSensitiveContent
- Assertion scope: 该用例方法显式标注 `@Transactional(propagation = Propagation.NOT_SUPPORTED)` 并使用 fake `ContractOcrClient`/模型替身注入，在识别等待期间从独立事务/连接检查事务与行锁状态并并发执行该员工合同写入，断言识别调用未持有事务且不阻塞写事务；捕获日志与错误响应断言不含 OCR 原文、模型返回、身份证号、姓名、手机号、月薪、凭据或对象 Key。

### Requirement: 合同识别统一截止时间与请求超时一致

#### Scenario: 剩余预算不足停止后续识别

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionDeadlineStopsBeforeNextPageOrModel
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::wechatOcrSerialLockWaitExhaustedFailsWithoutEngine
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
  - [x] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::readDeadlineCoversFullBodyAndClosesSlowStream
- Assertion scope: 用可推进时钟与多页 fake OCR/模型替身，断言服务入口在读取 OSS 前创建绝对 deadline，OSS 读取/校验、串行锁等待、首/中间页 OCR 或模型调用前剩余预算不足（含剩余 <1ms）时立即返回 `AI_UPSTREAM_FAILED`、没有发起后续 OCR 页或模型调用且不返回伪造字段；既有 `OssStorage.read(key, deadline)` 在既有 `execute` 有界任务内完整读取并关闭慢 body，读取超时/预算不足失败且原 `get` 惰性流语义保持；真实适配器 `tryLock(remaining)` 等待耗尽时立即失败且不创建 engine/临时目录/子进程；`startup_timeout_ms`/`timeout_ms` 不传 0，渲染完成调用 `wco_recognize` 前重算剩余并夹取正值；合法多页 PDF 无业务页数上限、空白页跳过且文本不截断（与成功场景共用 fake 夹具）。
- Coverage note: 锁等待耗尽、慢 body 完整读取与 OSS 预算行为由既有 `EmployeeContractHttpTest`/`EmployeeContractOssTest`/`OssStorageTest` 方法扩展覆盖；不新增测试类或并发框架。

#### Scenario: 浏览器调用显式使用统一超时

- Test/check:
  - [x] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别调用显式传递requestTimeout预算
  - [x] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionDeadlineStopsBeforeNextPageOrModel
- Assertion scope: 通过记录 `requestTimeout` 的 `TestAdminApi` 包装调用 `recognizeContract`，断言实际传入`Duration(seconds: 180)`；后端配置为 60/180/300 秒时实际总预算分别为 60/180/180 秒，前端上限始终覆盖后端预算，不沿用普通请求默认 30 秒；其他普通请求仍使用原默认超时。

## frontend--admin-personnel

### Requirement: 合同月薪展示与表单校验

#### Scenario: 合法月薪规范化提交与展示

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::月薪校验与两位小数规范化提交
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同详情展示月薪且无编辑控件
  - [x] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::创建合同提交 salary 两位小数
- Assertion scope: 在控制器分别输入 `12000`、`12000.5`、`9999999999999999.99`，断言通过校验并提交请求 `salary` 为 `"12000.00"`、`"12000.50"`、`"9999999999999999.99"`；适配器断言创建请求 JSON 携带该字符串；窗格断言创建成功后的合同详情展示服务端返回的两位小数字符串。

#### Scenario: 非法月薪就近拦截

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::非法月薪阻断创建且保留草稿
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::非法月薪就近提示不请求
- Assertion scope: 分别留空或输入 `0`、`-1`、`12.345`、`1e3`、超过 16 位整数/超范围值后提交，断言月薪字段旁显示错误、创建接口调用次数 0、已填其它字段与已上传附件/凭据保持，且表单初始不自动填入默认月薪。

#### Scenario: 已提交合同只读展示月薪

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同详情展示月薪且无编辑控件
- Assertion scope: 打开任一已提交合同详情，断言显示服务端 `salary`，不存在可编辑月薪输入/保存按钮/合同更新请求；切换历史合同只改变展示，不产生写请求。
