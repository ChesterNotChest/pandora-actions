# Test Plan

本计划为实施待办；定位按现有测试正文/断言核对，复选框保持未勾，执行结果以 Jenkins 为准。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## backend--employee-contract

### Requirement: 合同事实日期与永久停用

#### Scenario: 固定与无固定期限入库
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::fixedAndIndefinite
- Assertion scope: 输入：管理员提交有结束日期的固定合同和无结束日期的无固定合同。断言：分别保存真实 DATE 与可空结束；无派生状态列、无本地文件引用。
- Coverage note: 现有用例断言 `starts_on` 真实 DATE、无 `status/active/days_remaining` 列；未单独查询本地文件引用列，附件对象 Key 由其他合同用例覆盖。

#### Scenario: 非法字段整单拒绝
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::invalidFieldsRejected
- Assertion scope: 输入：缺附件、空编号、65 码点编号、反向期间或无固定期限带结束日期。断言：返回字段校验错误且不新增合同，上传对象保持未引用供清理。
- Coverage note: 现有用例断言字段错误后该员工 0 条合同；上传对象未引用与后续清理由 `EmployeeContractCleanupTest` 覆盖。

#### Scenario: 停用末态与历史保留
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableIsFinal
- Assertion scope: 输入：管理员停用任一未停用合同后日期跨越开始与结束，并重复停用。断言：一直为已停用，disabled_at 首次时刻不变；事实和附件保留，不能改回其它状态。

### Requirement: 统一纯函数派生状态

#### Scenario: 日期边界与开放结束
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::dateBoundariesAndOpenEnd
- Assertion scope: 输入：在开始前一天、开始当天、结束当天、次日及无固定期限远期读取。断言：依次未生效、生效中、生效中、已到期；无固定期限始终按开始及停用判定；无状态写入。

#### Scenario: 签订日期和时区不歧义
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::signedBeforeStartDoesNotActivate
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders
- Assertion scope: 输入：签订早于开始并在业务午夜两侧读取。断言：尚未开始仍未生效；只按 BusinessDate 的今天切换，不按浏览器日期或 UTC 日期误切。
- Coverage note: 纯函数用例覆盖签订日期不参与生效；真实 MySQL + 可调时钟用例覆盖 +08:00 午夜两侧的页面、详情与提醒切换。

### Requirement: 同员工未停用期间互斥

#### Scenario: 相交相邻与不同员工
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::overlapRules
- Assertion scope: 输入：同员工录入包含、交叉、同日端点及前合同结束次日开始的合同，并为另一员工录相同期间。断言：前三类冲突，次日相邻合法；不同员工不互相阻挡。

#### Scenario: 停用释放与无期限
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableReleasesPeriod
- Assertion scope: 输入：停用原合同后录覆盖原日期的新合同，或在未停用无期限合同之后录新合同。断言：停用后允许且旧事实保留；未停用无期限仍阻挡后续重叠合同。

#### Scenario: 并发新增和停用
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::concurrentCreate
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableLocksBeforeCreate
- Assertion scope: 输入：两个重叠新增请求或停用与新增请求并发。断言：同员工锁串行判断，最多一个重叠合同成功；先停用则按最新事实放行，无部分写入。
- Coverage note: `concurrentCreate` 覆盖两个重叠新增各持独立 receipt/对象且仅一个成功；`disableLocksBeforeCreate` 先持锁停用并阻塞新增，提交后新增按最新事实成功，同时断言写入对象 Key 未被另一请求覆盖。

### Requirement: 管理员专属受控附件

#### Scenario: 上传准入与提交前提
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::uploadAndCreate
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpUploadTest.java::realMultipartLimits
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::uploadRejectsFakePdf
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::oversizedFileRejected
- Assertion scope: 输入：上传 20 MiB 和超一字节 PDF、伪装非 PDF，并用未完成或他人的上传凭据提交。断言：合法上限成功；超限或伪装文件拒绝，未确认/过期/换员工/换操作者凭据不创建合同。
- Coverage note: `realMultipartLimits` 走随机端口真实 multipart，验证 20 MiB 成功（回执/大小/文件名）与 20 MiB+1 的 20 MiB 字段错误；`uploadAndCreate` 覆盖伪装、缺 part、过期、换操作者/员工及任意对象字段；`uploadRejectsFakePdf` 覆盖伪 PDF 与超 20 MiB；`oversizedFileRejected` 覆盖 MockMvc 传输层超限。

#### Scenario: 角色与附件隔离
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::nonAdminRejected
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
- Assertion scope: 输入：员工、创始人、部门负责人或另一员工请求合同详情、提醒、上传与下载。断言：非管理员全部拒绝，不返回合同编号、Key、附件、天数或存在性；管理员读取指定合同的附件。
- Coverage note: `roleMatrix` 逐职位验证读取、上传、新增、下载、停用、提醒仅管理员允许，验证合同归属错配返回 404，并在末尾验证管理员可读指定员工详情；`nonAdminRejected` 验证员工与创始人详情/附件/提醒拒绝且不泄露编号。

#### Scenario: 失败与未知提交不误删
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::auditFailureRollsBack
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::unknownSubmitOrLockFailureKeepsObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::deleteFailureKeepsObjectForNextRound
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::graceAndReferenceProtection
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::disabledContractReferenceProtectsObject
- Assertion scope: 输入：上传确认但创建回滚、数据库提交结果不明或清理删除失败。断言：不留下已提交的无附件合同；只在确认无引用后清理对象，未知结果不删除可能已引用附件，原错误保持。
- Coverage note: `auditFailureRollsBack` 验证创建审计失败后 0 条合同；清理用例以对象替身验证未知提交/锁失败/删除失败不删除，且直接判定保留原异常、定时轮次隔离失败。

### Requirement: 到期提醒按页面人员批量读取

#### Scenario: 提醒边界和批量范围
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::reminders
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::reminderWindow
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders
- Assertion scope: 输入：读取剩余 31、30、1、0、负一天及未生效、已停用、无期限合同的本页员工。断言：仅 30、1、0 返回准确天数；结果只含本页合法员工且查询次数不随人数线性增加。
- Coverage note: `reminderWindow` 覆盖纯函数 0/1/30/31/负值与停用；`reminders` 覆盖批量去重/非法 id/未生效/停用/无期限并断言一次批量查询；BusinessDate 用例覆盖午夜提醒随业务日切换。

### Requirement: 全局默认合同与分页一致

#### Scenario: 默认合同不在历史第一页
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::defaultContractIsGlobal
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::defaultContractPrefersEarliestPending
- Assertion scope: 输入：员工有多页历史和一个不在首屏的生效中合同，或只有未来合同及历史。断言：分别返回真正生效中合同、最早未来合同的 id；客户端可按 id 读取，不受当前页影响，total 和历史排序保持。
- Coverage note: 两个 MySQL 用例分别覆盖生效中合同排在第二页之后、以及仅未来合同时选最早 `startsOn`/最小 id；前者断言首屏 items 不含生效中目标，后者断言默认选中最早未生效且首屏仍按 startsOn DESC 排序。

### Requirement: 上传幂等重试与有界孤儿清理

#### Scenario: 响应丢失后的同凭据重试
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::retrySameReceipt
- Assertion scope: 输入：创建已提交但响应丢失后用同receipt同字段重试，再改变编号重试。断言：首次重试返回相同主键且无重复合同；改字段409，原合同及对象保持。
- Coverage note: MySQL 用例断言同 receipt 同字段返回同主键、记录数 1，改字段返回 409 且原合同仍可读；对象字节保持未直接读取，由 `EmployeeContractCleanupTest` 的引用保护用例覆盖。

#### Scenario: 凭据时效和身份绑定
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::uploadAndCreate
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptBindsActorAndUser
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptExpiry
- Assertion scope: 输入：使用过期、伪造签名、其它员工或其它管理员的receipt提交新合同。断言：均拒绝且无记录，不能通过任意Key或旧成功状态绕过。
- Coverage note: HTTP 用例覆盖过期、换操作者、换员工与任意 `attachmentObjectKey`；Oss 用例覆盖伪造签名/篡改载荷/身份不匹配与过期时效。

#### Scenario: 清理宽限与引用保护
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::graceAndReferenceProtection
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::disabledContractReferenceProtectsObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::unknownSubmitOrLockFailureKeepsObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::deleteFailureKeepsObjectForNextRound
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::databaseFailureKeepsObject
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::scanAdvancesAcrossRounds
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::scanResetsCursorAtEnd
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::malformedKeysSkipped
- Assertion scope: 输入：分别扫描宽限内无引用、宽限外无引用、有引用已停用、提交未知及删除失败对象。断言：仅确定过宽限且无引用者删除；其余保护或延后重试，历史附件不丢失。
- Coverage note: 对象替身用例覆盖宽限、已停用引用、未知/锁/读库/删除失败、跨轮游标与末尾重置、非法 Key；均不触达真实 OSS。

### Requirement: 上传凭据密钥首次生成并持久复用

#### Scenario: 首次初始化与并发复用
- Test/check:
  - [ ] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_generates_and_reuses
  - [ ] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_empty_value_replaced_in_place
  - [ ] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_concurrent_initialization_keeps_one_value
  - [ ] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_rejects_invalid_without_overwrite
  - [ ] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_missing_env_file_fails
- Assertion scope: 输入：隔离的环境配置缺少或留空密钥，两个初始化调用并发执行、随后重复初始化，另测已有合法密钥及非空非法配置。断言：实际执行共用初始化逻辑，仅生成一份32字节强随机密钥并保存复用；已有合法值及其它配置原样保留，文件访问权限受限，日志不含密钥，非法配置或无法保存时明确失败而不覆盖。测试执行实际初始化逻辑，不以源码字符串匹配代替。
- Coverage note: 用例真实执行 `deploy/ensure-employee-contract-signing-key.sh`；仅在具备 bash、openssl、flock 的 Linux 环境运行，Windows 本地跳过。

#### Scenario: 重启及多实例验证原凭据
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptSurvivesRestartAndAnotherInstance
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptExpiry
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptBindsActorAndUser
- Assertion scope: 输入：实例A使用已持久化密钥签发凭据，再销毁并重新建立附件组件，实例B独立读取同一配置，分别提交原凭据。断言：未过期且身份/内容合法时验签成功，不需要重新上传；过期、篡改及换操作者/员工仍拒绝，原到期时刻不变。
- Coverage note: `receiptSurvivesRestartAndAnotherInstance` 新建附件组件以同一持久密钥验签且 `expiresAt` 不变；`receiptExpiry` 覆盖过期，`receiptBindsActorAndUser` 覆盖篡改/换操作者/换员工。

### Requirement: 历史附件命名不依赖上传临时名称

#### Scenario: 历史下载命名与内容
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::historicalDownloadNameAndBytes
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::safeFileName
- Assertion scope: 输入：上传原文件名任意的PDF，提交带中文或分隔符编号后刷新并选择历史下载。断言：attachmentName和下载头使用同一安全规范名，内容与所选历史附件一致，无路径或响应头注入。
- Coverage note: HTTP 用例用中文/斜杠/冒号编号比较 attachmentName、UTF-8 下载头与两次上传的真实 PDF 字节；纯函数用例覆盖控制字符与路径分隔符安全化。

## backend--role-permission

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::resourceSuffixesIncludeNewBusinessResources
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
- Assertion scope: 输入：解析任一权限实体。断言：其后缀属于既有八类或本规格新增矩阵明确登记的业务资源；`audt` 只用于操作审计查看。
- Coverage note: 后缀用例保留既有八类与 cust/memb，并补 ectr 集合和解析断言；audt 只读由“审计后缀可解析”用例覆盖，ectr 的授权矩阵由 `roleMatrix` 端到端覆盖。

#### Scenario: 既有后缀含义不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::existingSuffixMeaningsRemainUnchanged
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::existingResourceMeaningsUnchanged
- Assertion scope: 输入：解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体。断言：仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变。

#### Scenario: 审计后缀可解析
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::auditSuffixRemainsReadOnly
  - [ ] pandora_server/src/com/pandora/server/tests/RolePermissionTest/PermissionMatrixSeedTest.java::auditSuffixParsesAndSeedsAdminOnly
- Assertion scope: 输入：解析 `mng:view:audt`。断言：得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取。

### Requirement: 劳动合同权限矩阵增量

#### Scenario: 劳动合同五职位矩阵
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::nonAdminRejected
- Assertion scope: 输入：逐职位请求合同读取、上传、新增、下载、停用及提醒。断言：仅管理员允许；创始人不因客户管理能力取得劳动合同权，其它职位本人合同也拒绝。
- Coverage note: `roleMatrix` 逐职位覆盖七类入口并验证合同归属错配 404；`nonAdminRejected` 补充员工/创始人详情、附件下载与提醒拒绝且不泄露合同编号。
