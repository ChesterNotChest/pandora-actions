# backend--employee-contract Test Plan

Spec: [spec.md](spec.md)

## Current Mapping


### Requirement: 合同事实日期与永久停用

#### Scenario: 固定与无固定期限入库
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::fixedAndIndefinite
- Assertion scope: 输入：管理员提交有结束日期的固定合同和无结束日期的无固定合同。断言：分别保存真实 DATE 与可空结束；无派生状态列、无本地文件引用。
- Coverage note: 现有用例断言 `starts_on` 真实 DATE、无 `status/active/days_remaining` 列；未单独查询本地文件引用列，附件对象 Key 由其他合同用例覆盖。

#### Scenario: 非法字段整单拒绝
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::invalidFieldsRejected
- Assertion scope: 输入：缺附件、空编号、65 码点编号、反向期间或无固定期限带结束日期。断言：返回字段校验错误且不新增合同，上传对象保持未引用供清理。
- Coverage note: 现有用例断言字段错误后该员工 0 条合同；上传对象未引用与后续清理由 `EmployeeContractCleanupTest` 覆盖。

#### Scenario: 停用末态与历史保留
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableIsFinal
- Assertion scope: 输入：管理员停用任一未停用合同后日期跨越开始与结束，并重复停用。断言：一直为已停用，disabled_at 首次时刻不变；事实和附件保留，不能改回其它状态。

### Requirement: 统一纯函数派生状态

#### Scenario: 日期边界与开放结束
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::dateBoundariesAndOpenEnd
- Assertion scope: 输入：在开始前一天、开始当天、结束当天、次日及无固定期限远期读取。断言：依次未生效、生效中、生效中、已到期；无固定期限始终按开始及停用判定；无状态写入。

#### Scenario: 签订日期和时区不歧义
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::signedBeforeStartDoesNotActivate
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders
- Assertion scope: 输入：签订早于开始并在业务午夜两侧读取。断言：尚未开始仍未生效；只按 BusinessDate 的今天切换，不按浏览器日期或 UTC 日期误切。
- Coverage note: 纯函数用例覆盖签订日期不参与生效；真实 MySQL + 可调时钟用例覆盖 +08:00 午夜两侧的页面、详情与提醒切换。

### Requirement: 同员工未停用期间互斥

#### Scenario: 相交相邻与不同员工
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::overlapRules
- Assertion scope: 输入：同员工录入包含、交叉、同日端点及前合同结束次日开始的合同，并为另一员工录相同期间。断言：前三类冲突，次日相邻合法；不同员工不互相阻挡。

#### Scenario: 停用释放与无期限
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableReleasesPeriod
- Assertion scope: 输入：停用原合同后录覆盖原日期的新合同，或在未停用无期限合同之后录新合同。断言：停用后允许且旧事实保留；未停用无期限仍阻挡后续重叠合同。

#### Scenario: 并发新增和停用
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::concurrentCreate
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::disableLocksBeforeCreate
- Assertion scope: 输入：两个重叠新增请求或停用与新增请求并发。断言：同员工锁串行判断，最多一个重叠合同成功；先停用则按最新事实放行，无部分写入。
- Coverage note: `concurrentCreate` 覆盖两个重叠新增各持独立 receipt/对象且仅一个成功；`disableLocksBeforeCreate` 先持锁停用并阻塞新增，提交后新增按最新事实成功，同时断言写入对象 Key 未被另一请求覆盖。

### Requirement: 管理员专属受控附件

#### Scenario: 上传准入与提交前提
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::uploadAndCreate
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpUploadTest.java::realMultipartLimits
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::uploadRejectsFakePdf
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::oversizedFileRejected
- Assertion scope: 输入：上传 20 MiB 和超一字节 PDF、伪装非 PDF，并用未完成或他人的上传凭据提交。断言：合法上限成功；超限或伪装文件拒绝，未确认/过期/换员工/换操作者凭据不创建合同。
- Coverage note: `realMultipartLimits` 走随机端口真实 multipart，验证 20 MiB 成功（回执/大小/文件名）与 20 MiB+1 的 20 MiB 字段错误；`uploadAndCreate` 覆盖伪装、缺 part、过期、换操作者/员工及任意对象字段；`uploadRejectsFakePdf` 覆盖伪 PDF 与超 20 MiB；`oversizedFileRejected` 覆盖 MockMvc 传输层超限。

#### Scenario: 角色与附件隔离
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::nonAdminRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
- Assertion scope: 输入：员工、创始人、部门负责人或另一员工请求合同详情、提醒、上传与下载。断言：非管理员全部拒绝，不返回合同编号、Key、附件、天数或存在性；管理员读取指定合同的附件。
- Coverage note: `roleMatrix` 逐职位验证读取、上传、新增、下载、停用、提醒仅管理员允许，验证合同归属错配返回 404，并在末尾验证管理员可读指定员工详情；`nonAdminRejected` 验证员工与创始人详情/附件/提醒拒绝且不泄露编号。

#### Scenario: 失败与未知提交不误删
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::auditFailureRollsBack
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::unknownSubmitOrLockFailureKeepsObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::deleteFailureKeepsObjectForNextRound
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::graceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::disabledContractReferenceProtectsObject
- Assertion scope: 输入：上传确认但创建回滚、数据库提交结果不明或清理删除失败。断言：不留下已提交的无附件合同；只在确认无引用后清理对象，未知结果不删除可能已引用附件，原错误保持。
- Coverage note: `auditFailureRollsBack` 验证创建审计失败后 0 条合同；清理用例以对象替身验证未知提交/锁失败/删除失败不删除，且直接判定保留原异常、定时轮次隔离失败。

### Requirement: 到期提醒按页面人员批量读取

#### Scenario: 提醒边界和批量范围
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::reminders
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::reminderWindow
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::businessMidnightControlsPageAndReminders
- Assertion scope: 输入：读取剩余 31、30、1、0、负一天及未生效、已停用、无期限合同的本页员工。断言：仅 30、1、0 返回准确天数；结果只含本页合法员工且查询次数不随人数线性增加。
- Coverage note: `reminderWindow` 覆盖纯函数 0/1/30/31/负值与停用；`reminders` 覆盖批量去重/非法 id/未生效/停用/无期限并断言一次批量查询；BusinessDate 用例覆盖午夜提醒随业务日切换。

#### Scenario: 无合同与已到期明确分类

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::无合同与已到期
- Assertion scope: 拟建断言零合同行返回 NO_CONTRACT 且无 contractId/days；无生效中/未生效合同但只有已过结束日的未停用合同返回 EXPIRED，最近结束合同 id 正确，days 为空。

#### Scenario: 仅停用历史与未来未生效

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::仅停用历史与未来未生效
- Assertion scope: 拟建断言只有已停用历史返回 NO_VALID_CONTRACT，只有未来未生效合同不返回条目；两者 daysRemaining 均为空，不把停用历史说成无合同。

#### Scenario: 已离职与未知人员不提示

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::提醒只含合法在职人员
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::提醒排除离职未知与非法id
- Assertion scope: 拟建在服务层构造 ENABLED、DISABLED、不存在和负 id，断言只有合法在职 id 产生条目；已离职、未知和非法 id 不返回合同编号、合同 id 或分类，不把 missing 伪造成已离职或无合同，也不泄露存在性。纯分类器只覆盖合同分类，不承担账号状态过滤。

#### Scenario: 多合同分类优先级

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::多合同优先级
- Assertion scope: 拟建断言生效中固定期限 0–30 天为 EXPIRING；生效中但超过 30 天或无固定期限不产生条目；生效中优先；无生效中但存在未生效时不返回已到期；无生效中/未生效且有未停用到期合同时返回 EXPIRED；仅有停用历史时返回 NO_VALID_CONTRACT。
### Requirement: 全局默认合同与分页一致

#### Scenario: 默认合同不在历史第一页
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::defaultContractIsGlobal
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::defaultContractPrefersEarliestPending
- Assertion scope: 输入：员工有多页历史和一个不在首屏的生效中合同，或只有未来合同及历史。断言：分别返回真正生效中合同、最早未来合同的 id；客户端可按 id 读取，不受当前页影响，total 和历史排序保持。
- Coverage note: 两个 MySQL 用例分别覆盖生效中合同排在第二页之后、以及仅未来合同时选最早 `startsOn`/最小 id；前者断言首屏 items 不含生效中目标，后者断言默认选中最早未生效且首屏仍按 startsOn DESC 排序。

### Requirement: 上传幂等重试与有界孤儿清理

#### Scenario: 响应丢失后的同凭据重试
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::retrySameReceipt
- Assertion scope: 输入：创建已提交但响应丢失后用同receipt同字段重试，再改变编号重试。断言：首次重试返回相同主键且无重复合同；改字段409，原合同及对象保持。
- Coverage note: MySQL 用例断言同 receipt 同字段返回同主键、记录数 1，改字段返回 409 且原合同仍可读；对象字节保持未直接读取，由 `EmployeeContractCleanupTest` 的引用保护用例覆盖。

#### Scenario: 凭据时效和身份绑定
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::uploadAndCreate
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptBindsActorAndUser
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptExpiry
- Assertion scope: 输入：使用过期、伪造签名、其它员工或其它管理员的receipt提交新合同。断言：均拒绝且无记录，不能通过任意Key或旧成功状态绕过。
- Coverage note: HTTP 用例覆盖过期、换操作者、换员工与任意 `attachmentObjectKey`；Oss 用例覆盖伪造签名/篡改载荷/身份不匹配与过期时效。

#### Scenario: 清理宽限与引用保护
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::graceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::disabledContractReferenceProtectsObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::unknownSubmitOrLockFailureKeepsObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::deleteFailureKeepsObjectForNextRound
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::databaseFailureKeepsObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::scanAdvancesAcrossRounds
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::scanResetsCursorAtEnd
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::malformedKeysSkipped
- Assertion scope: 输入：分别扫描宽限内无引用、宽限外无引用、有引用已停用、提交未知及删除失败对象。断言：仅确定过宽限且无引用者删除；其余保护或延后重试，历史附件不丢失。
- Coverage note: 对象替身用例覆盖宽限、已停用引用、未知/锁/读库/删除失败、跨轮游标与末尾重置、非法 Key；均不触达真实 OSS。

### Requirement: 上传凭据密钥首次生成并持久复用

#### Scenario: 首次初始化与并发复用
- Test/check:
  - [X] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_generates_and_reuses
  - [X] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_empty_value_replaced_in_place
  - [X] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_concurrent_initialization_keeps_one_value
  - [X] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_rejects_invalid_without_overwrite
  - [X] scripts/ci/tests/test_employee_contract_signing_key.py::SigningKeyInitializationTest::test_missing_env_file_fails
- Assertion scope: 输入：隔离的环境配置缺少或留空密钥，两个初始化调用并发执行、随后重复初始化，另测已有合法密钥及非空非法配置。断言：实际执行共用初始化逻辑，仅生成一份32字节强随机密钥并保存复用；已有合法值及其它配置原样保留，文件访问权限受限，日志不含密钥，非法配置或无法保存时明确失败而不覆盖。测试执行实际初始化逻辑，不以源码字符串匹配代替。
- Coverage note: 用例真实执行 `deploy/ensure-employee-contract-signing-key.sh`；仅在具备 bash、openssl、flock 的 Linux 环境运行，Windows 本地跳过。

#### Scenario: 重启及多实例验证原凭据
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptSurvivesRestartAndAnotherInstance
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptExpiry
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::receiptBindsActorAndUser
- Assertion scope: 输入：实例A使用已持久化密钥签发凭据，再销毁并重新建立附件组件，实例B独立读取同一配置，分别提交原凭据。断言：未过期且身份/内容合法时验签成功，不需要重新上传；过期、篡改及换操作者/员工仍拒绝，原到期时刻不变。
- Coverage note: `receiptSurvivesRestartAndAnotherInstance` 新建附件组件以同一持久密钥验签且 `expiresAt` 不变；`receiptExpiry` 覆盖过期，`receiptBindsActorAndUser` 覆盖篡改/换操作者/换员工。

### Requirement: 历史附件命名不依赖上传临时名称

#### Scenario: 历史下载命名与内容
- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::historicalDownloadNameAndBytes
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::safeFileName
- Assertion scope: 输入：上传原文件名任意的PDF，提交带中文或分隔符编号后刷新并选择历史下载。断言：attachmentName和下载头使用同一安全规范名，内容与所选历史附件一致，无路径或响应头注入。
- Coverage note: HTTP 用例用中文/斜杠/冒号编号比较 attachmentName、UTF-8 下载头与两次上传的真实 PDF 字节；纯函数用例覆盖控制字符与路径分隔符安全化。

### Requirement: 合同上传只接受单个文件部分

#### Scenario: 缺失或错误字段名沿用绑定失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 现有 FILE-09 用例对合同入口缺失 `file` 请求断言 HTTP 400（未断言业务码/字段）；已实现的 `duplicateAndMultipleFilePartsRejected` 精确断言缺失 `file` 与字段名错误请求返回 HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在，且无新 OSS 对象、上传凭据、成功审计或合同记录。
- Coverage note: 现有 FILE-09 未覆盖字段级错误断言与错误字段名；这些由已实现并勾选的 `EmployeeContractHttpTest#duplicateAndMultipleFilePartsRejected` 覆盖。

#### Scenario: 重复或多余文件部分在认证后被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 现有 FILE-09 用例对合同入口提交 `file` 与其他文件字段断言响应为 400/413、合同记录数和存储对象数不变；已实现的 `duplicateAndMultipleFilePartsRejected` 覆盖已认证重复同名 `file` 与 `file`+其他文件字段（HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在、无新 OSS 对象/成功审计/合同记录、响应不含 `uploadReceipt` 或对象 Key）、无效令牌同类请求返回 401 且不写入，以及已认证非管理员账号畸形请求返回 400 且不写入 OSS/DB/审计。
- Coverage note: 现有 FILE-09 未覆盖重复同名 `file` 部分、无效令牌/无权限优先级、响应不含上传凭据及字段级错误断言；这些由已实现并勾选的 `EmployeeContractHttpTest#duplicateAndMultipleFilePartsRejected` 覆盖，端到端由 `SecurityFileTest#file09SizeAndMultipartBoundaries` 佐证。

#### Scenario: 合法单文件上传保持成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::uploadAndCreate
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::roleMatrix
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::oversizedFileRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpUploadTest.java::realMultipartLimits
- Assertion scope: `uploadAndCreate` 断言有效 PDF 上传响应 `uploadReceipt` 非空且 `size` 等于输入长度，直接发起的创建合同请求返回 200（未断言该直接响应正文不含对象字段），并覆盖伪 PDF、缺失文件、过期/跨操作者/跨员工凭据返回 400，携带任意 `attachmentObjectKey` 的创建成功且列表 total=2；`roleMatrix` 断言非管理员各职位在列表、详情、上传、停用、提醒、创建与附件入口返回 403，且仅对非管理员详情 403 响应正文断言不含合同编号/`ROLE-`/`attachment`；管理员可上传/创建/下载，列表、详情、停用、提醒入口返回 200，读取他人合同详情返回 404，管理员详情含匹配 `contractId`/`contractNo` 且 `downloadPath` 以 `/api/users/` 开头；`oversizedFileRejected` 断言 21 MiB MockMvc 上传返回 400；`realMultipartLimits` 通过真实端口断言 20 MiB PDF 返回 200、`uploadReceipt` 非空、`size` 匹配、回显真实 `fileName`，20 MiB+1 返回 400 且含 20 MiB 文案。
- Coverage note: 上述既有用例覆盖合法上传主路径、权限矩阵、大小边界与 PDF/凭据校验，本变更不修改这些合同。

### Requirement: 合同附件下载响应禁止 MIME 嗅探

#### Scenario: 合同附件下载带 nosniff 与受控响应头

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file06AttachmentAllowed
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::historicalDownloadNameAndBytes
- Assertion scope: `file11DownloadHeadersAndDisguisedContent` 在合同附件成功流式下载后断言 `Content-Type=application/pdf`、`Content-Disposition` 以 `attachment;` 开头、`X-Content-Type-Options` 等于 `nosniff`、响应正文 ISO-8859-1 文本不含 `contract-test/`（该断言位于头像断言之后的同一测试方法）；`file06AttachmentAllowed` 断言流式下载 200、`Content-Type=application/pdf`、`Content-Disposition` 以 `attachment;` 开头且不含 `..`/`contract-test/`、下载字节等于上传原始 PDF、正文文本不含 `contract-test/`/`http`（不断言 nosniff）；`historicalDownloadNameAndBytes` 断言两份创建响应 `attachmentName` 分别等于 `safePdfFileName(contractNo)`，列表响应文本含第二个安全规范名且不含上传临时文件名或 `objectKey`，第二次下载响应 `Content-Disposition` 含 `filename*=UTF-8''` 且解码后等于安全名、该头不含 CR/LF、`Cache-Control` 含 `no-store`，两次下载字节分别与对应附件一致。
- Coverage note: 合同附件 nosniff 仅由 `file11` 断言（值等于 `nosniff`）；`file06` 只覆盖字节一致性、Content-Disposition 与正文不含存储前缀/URL。`file11` 同一方法先执行头像断言再执行合同附件断言，两项均未修改。访问控制与不存在语义保持不变由既有 `SecurityFileTest::file05AttachmentNoPermission`（非管理员/员工 403 且不泄露）、`file10UploadReceiptAndAttachmentBoundaries`（无权限直接下载 403、合法管理员下载成功）、`EmployeeContractHttpTest::roleMatrix`（仅管理员可用、他人详情 404）覆盖。

### Requirement: 合同到期管理员每日提醒触发

#### Scenario: 三档到期日与在职范围

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::adminReminderTargetDatesCoverToday30And60
- Assertion scope: 输入为存在结束日为 T、T+30、T+60 及相邻日期的合同；断言本轮一次批量读取三个目标结束日，剩余天数为 0、30、60；T-1、T+29、T+31、T+59、T+61 排除，合同字段保持原样。

#### Scenario: 离职员工与已停用合同排除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderExcludesDepartedEmployeeAndDisabledContract
- Assertion scope: 输入为候选合同属于离职或缺失用户，或合同已停用、无固定期限、结束日期为空；断言上述合同排除，当前在职员工的未停用固定合同进入汇总。

#### Scenario: 未来合同与已续签合同不抑制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderDoesNotSuppressFutureOrRenewedContracts
- Assertion scope: 输入为命中合同尚未生效，或员工已有后续续签合同；断言该命中的未停用固定合同仍进入汇总。

#### Scenario: 员工姓名批量读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::employeeNamesBatchReadFromCandidateUserIds
- Assertion scope: 输入为本轮需要解析候选合同的姓名及在职状态；断言按去重候选员工 ID 调用现有 findByIdInAndStatus(ids,AccountStatus.ENABLED) 一次；多份合同共用当前姓名与状态结果，离职或缺失用户排除。

#### Scenario: 北京时间09:00与业务日一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::scheduledReminderDelegatesOnceWithAsiaShanghaiCron
- Assertion scope: 输入为北京时间09:00触发，且注入时钟跨过 +08:00 业务午夜；直接调用 scheduled 验证仅委托 runDaily 一次，并核对 cron=0 0 9 * * *、zone=Asia/Shanghai；注入时钟跨午夜验证每轮一次 BusinessDate.today 和 T/T+30/T+60 切换。

#### Scenario: 现有页面 0–30 天提醒不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::webReminderWindowRemainsZeroToThirty
- Assertion scope: 输入为读取剩余 0、30、31、60 天合同的 Web 提醒；断言0–30 天继续采用既有即将到期分类与天数，31 和 60 天采用原有分类，接口与合同字段保持原样。

### Requirement: 管理员网站登录触发提醒

#### Scenario: 管理员网站登录成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::adminWebLoginSchedulesContractDigestAfterSessionCommit
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::reminderPortalUsesControlledSchedulerInTestProfile
- Assertion scope: 使用真实 loginAdminConsole 成功结果并断言其 user.position 为 Position.ADMIN.label()（管理员）；用可控 TaskScheduler 捕获 Runnable，断言投递前会话已提交、登录已得到原会话结果，任务未执行时合同查询和发送次数为零；执行任务后使用本次管理员 ID 调用 runForAdmin 一次。SpringBootTest 引入既有 tests/shared/ModuleTestConfiguration 的可控 TaskScheduler bean，验证 test profile 关闭假日远程源和生产 OSS 装配时提醒门户仍能装配，捕获任务仅由测试显式执行。

#### Scenario: APP登录与会话恢复保持原行为

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::fieldLoginAndSessionOperationsDoNotScheduleContractDigest
- Assertion scope: 输入为管理员通过 APP 登录，或客户端校验、恢复、刷新已有会话；断言请求按现有会话流程完成，合同提醒任务投递次数为零。

#### Scenario: 失败登录保持原行为

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::failedAdminLoginDoesNotScheduleContractDigest
- Assertion scope: 输入为网站登录因凭据错误、停用状态或职位准入被拒绝；断言返回既有失败响应，合同提醒任务投递次数为零。

#### Scenario: 发送等待或失败与登录分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::contractDigestFailureOrPendingTaskKeepsLoginSuccessful
- Assertion scope: 输入为提醒任务尚未执行、渠道响应较慢、发送失败或任务投递失败；断言登录返回已签发的成功会话；后台任务可在登录请求结束后执行，提醒失败由提醒处理记录。

#### Scenario: 每次登录分别触发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::dailyAndEachLoginRunIndependentDigests
- Assertion scope: 输入为同一管理员当日多次成功登录，或当天已有09:00提醒；断言每次登录分别按当前合同事实触发汇总，先前触发结果保持原样。

### Requirement: 管理员联系方式读取

#### Scenario: 管理员当前联系方式

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::dailyAndLoginRecipientsUseCurrentAdminContacts
- Assertion scope: 输入为每日或登录入口确定收件人及联系方式；断言使用当前在职 ADMIN 的手机号和邮箱；登录以本次登录者为目标；创始人及其他职位、已离职或缺失目标排除。

### Requirement: 合同到期提醒聚合发送

#### Scenario: 多份合同聚合为一次发送

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::multipleContractsProduceOneDigestPerChannel
- Assertion scope: 输入为一轮命中不同员工或同一员工的多份合同，覆盖0/30/60天节点；断言每个目标管理员每个可用渠道接收一次汇总；全部合同各占一行，数量、日期、字段和排序正确。

#### Scenario: 空结果结束本轮

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::emptyContractDigestDoesNotSend
- Assertion scope: 输入为筛选后没有合资格合同；断言本轮邮件和短信发送次数均为零。

### Requirement: 短信与邮件发送对接公共能力

#### Scenario: 短信模板与结果转交

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::smsSenderBuildsDigestAndForwardsPublicResult
- Assertion scope: 输入为向目标管理员发送非空合同汇总短信；断言文本包含Pandora、业务日期、合同总数和全部明细，公共短信能力调用一次，分别返回UNCONFIGURED/ACCEPTED/FAILED时原样转交；Mockito仅mock公共MessageDelivery，直接调用真实Sender。

#### Scenario: 邮件主题与UTF-8纯文本模板

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::emailSenderBuildsDigestAndForwardsPublicResult
- Assertion scope: 输入为向目标管理员发送非空合同汇总邮件；断言主题为Pandora 劳动合同到期提醒；UTF-8正文含业务日期、总数及全部明细；公共邮件能力调用一次，分别返回UNCONFIGURED/ACCEPTED/FAILED时原样转交；Mockito仅mock公共MessageDelivery，真实MIME/SMTP由公共发送change覆盖。

### Requirement: 管理员短信与邮件分别触发

#### Scenario: 两渠道均有联系方式

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestCallsBothAvailableChannelsOnce
- Assertion scope: 输入为管理员同时有手机号和邮箱，且存在合资格合同；断言同一汇总分别发送一条短信及一封邮件，各调用一次公共能力。

#### Scenario: 缺少任一联系方式跳过对应渠道

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestSkipsMissingChannelContact
- Assertion scope: 输入为管理员仅有手机号或仅有邮箱；断言现有联系方式对应渠道发送一次汇总，缺失渠道发送次数为零。

#### Scenario: 两渠道均无联系方式

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestNoContactsCallsNoSender
- Assertion scope: 输入为管理员的手机号和邮箱均为空或空白；断言两渠道发送次数均为零。

#### Scenario: 单渠道失败仍继续其他渠道与收件人

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::failedDigestChannelDoesNotBlockRemainingTargets
- Assertion scope: 输入为一个渠道返回FAILED或抛出发送异常；断言记录失败并继续另一渠道和后续目标，保持认证结果及合同事实。

### Requirement: 管理员上传凭据合同的模型图片字段识别

#### Scenario: 成功识别六字段与空值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionReturnsSixFieldsAndNulls
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionUsesConfiguredModelAndResponseFormatModes
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::firstGenerationHasNoTools
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::revisionBodyHasSingleForcedTool
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTest.java::missingConfigurationListsOnlyNames
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::upstreamFailureLogsOnlySafeMetadata
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::successfulToolCallLogsUsageWithoutArguments
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别请求发送 receipt 并解析六字段空值
- Assertion scope: `recognitionReturnsSixFieldsAndNulls` 用 FakeModelClient 断言六字段候选：合法字段保留并 trim、缺失/空白/单字段类型或日期/非法 `salary` 置 `null`、日期 `yyyy-MM-dd`、`salary` 规范两位小数，一次模型调用、两页 JPEG data URL、系统提示包含六键，不写人员/合同/审计且保留上传对象；`recognitionUsesConfiguredModelAndResponseFormatModes` 用本地 HTTP 替身断言请求 `model` 等于配置的 `AI_MODEL`、`json_object`/`json_schema`（`employee_contract_recognition`）/`none` 三种 `response_format`、无 `tools`、末块为文字提示、仅一次请求并响应全部页图与提示；报告侧既有用例断言普通生成不提供工具且保留 JSON 模式、修订仅强制一个 `revise_report` 工具、缺配置只列名称、失败/成功日志只记录白名单元数据；前端适配器用例断言仅发送 receipt 并解析六字段与空值。
- Coverage note: 六字段/空值与请求结构分别由 FakeModelClient 与本地 HTTP 替身覆盖，未验证真实模型对中文页图的语义识别（不调用外部模型）；重复键/整体非对象失败由失败场景用例覆盖。

#### Scenario: 模型按序读取中文 PDF 页图

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::modelReadsChinesePdfPageImagesInOrder
  - [X] scripts/ci/tests/test_deployment_contract.py::test_runtime_image_contains_only_the_application_jar
  - [X] scripts/ci/tests/test_deployment_contract.py::test_wechat_ocr_runtime_and_jna_are_absent_from_image_and_ci
  - [X] scripts/ci/tests/test_deployment_contract.py::test_single_application_container_and_no_frontend_server
  - [X] scripts/ci/tests/test_deployment_contract.py::test_resource_limits_swap_and_healthcheck
  - [X] scripts/ci/tests/test_deployment_staging.py::test_successful_upload_replaces_old_target_jar
- Assertion scope: `modelReadsChinesePdfPageImagesInOrder` 使用含 A4 竖版彩色页、A4 空白页、A4 横版彩色页与 2400×1200 长边页的 PDF，经本地 HTTP 替身捕获唯一一次 `/chat/completions` 请求：user `content` 为 4 个 `image_url` data URL 加末尾文字提示，按页序解码 JPEG，断言 A4 页约 1240×1754/1754×1240（约 150 DPI）、空白页白色、长边页等比缩放至约 2000px，无 `file` 块或 http(s) 外链，`callCount==1`，返回六字段候选且系统提示含六键；部署契约用例静态断言 Dockerfile 使用 Java 21 JRE noble 基础镜像且只复制 server jar、保留 fontconfig/DejaVu/wget，不含 `libglib2.0`/`LD_LIBRARY_PATH`/`/opt/wechat`/`wechat-ocr-runtime`，`.dockerignore` 无运行包例外，pom 无 JNA，`deploy/prepare-wechat-ocr-runtime.sh` 不存在，Jenkinsfile/`deploy/deploy-dev.sh` 无 OCR 运行包/微信/`wxocr`/`ocr_model`/`LD_LIBRARY_PATH` 逻辑，单应用容器计数保持，健康检查与资源限制保持；staging 用例断言当前部署片段仍可成功替换旧 jar。
- Coverage note: 页图测试未直接断言逐页资源释放/内存峰值与“无业务页数上限”（实现为逐页 `flush`、PDF try-with-resources 且无页数限制，经代码审查确认），也未验证真实模型对中文合同页面的语义识别；部署契约仅做仓库静态断言，未构建镜像或核对外部 Jenkins `pandora-actions-dev` 内联流水线；Dockerfile 的 `USER pandora` 为静态核对，未列为测试断言。

#### Scenario: 凭据、权限与角色隔离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionEndpointRequiresAdminAndValidReceipt
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptCrossScopeRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptScopeAndRoleMatrix
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingAndUserReceiptsAreNotInterchangeable
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
- Assertion scope: 两入口对员工/创始人/部门负责人/团队长等非管理员返回 403 且响应不含 `idCard`/`uploadReceipt`/`objectKey`；已有员工识别对无效/过期/目标不符/操作者不符/对象篡改凭据返回 400 且含 `error.fields.uploadReceipt`，待入职识别对空/伪造/过期/跨操作者/篡改/对象大小或摘要不符凭据返回 400 `VALIDATION_FAILED` 与 `uploadReceipt`，已有与待入职凭据双向跨入口/创建均拒绝；拒绝路径模型调用次数为 0 且无人员/合同/审计写入；仅管理员本人本范围有效凭据可识别，响应不含凭据/对象 Key。
- Coverage note: 已有员工入口的部分拒绝分支只断言 HTTP 400 与 `error.fields.uploadReceipt`，未逐项断言 `error.code=VALIDATION_FAILED`；待入职非法凭据列表断言了该业务码。

#### Scenario: 模型或整体不可解析失败不造数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionUpstreamFailureKeepsReceipt
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelFailureReturnsUpstreamError
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelHttpFailureMapsToUpstreamFailed
  - [X] pandora_server/src/com/pandora/server/tests/AIReportTest/ExternalModelClientTraceTest.java::upstreamFailureLogsOnlySafeMetadata
- Assertion scope: `recognitionUpstreamFailureKeepsReceipt` 断言模型失败返回 502 `AI_UPSTREAM_FAILED`、同一凭据重试成功、无人员/合同/审计写入；`recognitionModelFailureReturnsUpstreamError` 断言模型失败与未配置均返回 502 `AI_UPSTREAM_FAILED`、响应不含候选字段、重试成功；`recognitionModelHttpFailureMapsToUpstreamFailed` 用本地 HTTP 替身覆盖 500、非 JSON、空内容、`finish_reason=length`、非对象与重复键，均映射 `AI_UPSTREAM_FAILED` 且仅一次请求不重试、错误信息不含上游正文；报告侧共享层用例断言失败日志仅安全元数据。
- Coverage note: 未单独对失败响应做完整候选键集合断言（现有断言检查 `idCard` 不存在及错误码），失败不写数据由数据库计数与对象存在断言覆盖。

#### Scenario: 外部网络不占事务且不泄露内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionExternalCallsHoldNoTransactionOrLock
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionLogsExcludeSensitiveContent
- Assertion scope: `recognitionExternalCallsHoldNoTransactionOrLock` 在识别等待模型回调时断言当前无实际事务，并让同员工并发合同创建成功提交；`recognitionLogsExcludeSensitiveContent` 捕获识别/共享模型日志与失败错误响应，断言不含身份证号、姓名、手机号、薪资、模型原文、凭据、对象 Key、系统/用户提示词、页图 data URL 或 JPEG 前缀。
- Coverage note: 日志用例未单独构造含敏感 PDF 正文的夹具（当前 PDF 为空页，但页图 data URL 与提示词已作为敏感串断言）；实现仅记录白名单元数据经代码审查确认。

### Requirement: 合同识别统一截止时间与请求超时一致

#### Scenario: 剩余预算不足停止后续识别

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionDeadlineStopsBeforeNextPageOrModel
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::recognitionModelRequestTimeoutUsesRemainingDeadline
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::readVerifiedChecksObjectSizeAndDigest
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::readDeadlineCoversFullBodyAndClosesSlowStream
- Assertion scope: `recognitionDeadlineStopsBeforeNextPageOrModel` 以步进时钟使两页 PDF 在第二页前耗尽 deadline，断言 `AI_UPSTREAM_FAILED` 且模型 0 次调用，并断言已过期 deadline 立即失败；对服务注入 60/180/300 秒配置，断言已有员工与待入职两入口在 `readVerified` 与 `recognize` 收到同一绝对 deadline 且分别为 60/180/180 秒；`recognitionModelRequestTimeoutUsesRemainingDeadline` 以阻塞本地 HTTP 服务器断言模型实际超时取配置读取超时与剩余预算较小值（配置 30/预算 1 秒与配置 1/预算 30 秒均在 5 秒内失败、仅一次请求且含 2 页图）；`pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline` 断言待入职入口 4 页图一次请求且 timeout=180 秒；`EmployeeContractOssTest::readVerifiedChecksObjectSizeAndDigest` 断言 deadline 过期、大小/摘要不符与 OSS 超时映射，`OssStorageTest::readDeadlineCoversFullBodyAndClosesSlowStream` 断言慢流在 deadline 内中止并关闭、预算已耗尽时失败。
- Coverage note: 截止时间用例未直接计数“未渲染的后续页”或构造大量页/图片验证不截断，仅断言步进时钟下失败与模型 0 次调用（逐页检查 deadline、无页数上限/截断经代码审查确认）；`pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline` 未直接捕获 `readVerified` 的 deadline，该断言由 `recognitionDeadlineStopsBeforeNextPageOrModel` 的两入口 Mockito 捕获覆盖。

#### Scenario: 浏览器调用显式使用统一超时

- Test/check:
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::识别调用显式传递requestTimeout预算
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职识别调用显式传递requestTimeout预算
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::合同识别仅发送上传凭据并保留本地日期与空字段
- Assertion scope: `recognizeContract` 与 `recognizeOnboardingContract` 均显式传 `requestTimeout=Duration(seconds:180)`（`lastRequestTimeout==180s`），普通列表请求保持默认（`lastRequestTimeout==null`）；适配器同时断言识别请求仅发送 `uploadReceipt`、保留本地日期与 `null` 字段并携带认证头。

### Requirement: 新员工无 userId 的待入职上传与识别凭据

#### Scenario: 新员工上传与识别无需 userId

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadAndRecognitionWithoutUserId
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职上传走 multipart 单 file
  - [X] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::待入职识别发送凭据并解析六字段空值
- Assertion scope: 管理员向 `POST /api/employee-contract-uploads` 上传合法单个 PDF，断言返回既有 `uploadReceipt`/文件名/大小/到期时刻且响应不含对象 Key、数据库无用户/合同/草稿/审计新增；待入职 Key 形态为 `pending/{actorId}/{uuid}.pdf` 且 `actorId` 为上传管理员、UUID 为合法结构，凭据绑定操作者、待入职范围与时效；使用该凭据请求 `POST /api/employee-contract-recognitions` 断言返回六字段候选（HTTP 用例显式断言部分字段，缺失/无效为 `null`），一次提交全部 4 页 JPEG data URL 且模型超时预算为 180 秒，不要求也不创建 `userId`、不写草稿或合同记录；前端适配器断言待入职上传走 multipart 单 `file`、识别发送 receipt 并解析六字段及空值。
- Coverage note: `pendingUploadAndRecognitionWithoutUserId` 对六字段仅显式断言 name/salary 等部分字段，完整空值解析由 `pendingRecognitionSendsPageImagesAndUsesUnifiedDeadline`、已有员工识别用例与前端适配器覆盖；`readVerified` 前创建同一 deadline 的两入口捕获由截止时间场景的 `recognitionDeadlineStopsBeforeNextPageOrModel` 覆盖。

#### Scenario: 凭据作用域、角色与单文件约束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptScopeAndRoleMatrix
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingUploadSingleFileAndPdfLimits
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::pendingReceiptCrossScopeRejected
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingAndUserReceiptsAreNotInterchangeable
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractOssTest.java::pendingReceiptBindsActorScopeAndExpiry
- Assertion scope: 非管理员访问上传、两端识别与创建均被拒绝且不调用模型/不写数据；已有员工 v1 凭据与待入职 v2 凭据双向跨入口/创建均被拒绝，断言返回 `VALIDATION_FAILED` 且 `error.fields.uploadReceipt` 存在；过期、篡改、跨操作者、对象大小或摘要不符凭据被拒绝；上传缺少 `file`/字段名错误/重复文件部分/空文件/伪 PDF/超过 20 MiB 返回 400 `VALIDATION_FAILED` `error.fields.file` 且不写 OSS/凭据/审计；仅管理员本人有效待入职凭据用于待入职流程。

### Requirement: 待入职首份合同引用与待入职附件清理保护

#### Scenario: 提交失败后待入职对象安全清理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingGraceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingDatabaseOrDeleteFailureKeepsObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::createAtomicRollbackLeavesNoUserOrContract
- Assertion scope: 待入职上传后创建因校验/冲突/审计/数据库失败回滚，cleanup 在宽限期内保留对象；超过宽限期且在持上传管理员用户行锁事务内确认无合同时删除；数据库读取失败、删除失败或删除结果不明时不误删、对象仍存在时保留待后续轮次；断言待入职清理使用上传管理员用户行锁并在锁内二次查询引用，不伪造用户标识，无合同/用户残留。

#### Scenario: 已引用待入职对象不被清理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractHttpTest.java::createSuccessLinksPendingObject
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingGraceAndReferenceProtection
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingDisabledContractReferenceProtectsObject
- Assertion scope: 原子创建成功后合同 `attachment_object_key` 为待入职对象 Key，合同详情/附件下载读取同一对象；cleanup 持上传管理员用户行锁复核到已提交引用后跳过删除并保留对象与历史附件（含合同被停用后），后续可选新合同不重复引用同一对象。

#### Scenario: 创建与清理交错时按上传者行锁互斥

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractMysqlTest.java::pendingCreateAndCleanupSerializeOnUploaderRowLock
  - [X] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractCleanupTest.java::pendingCleanupLocksUploaderRowBeforeReferenceCheck
- Assertion scope: 使用可控交错（方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`，复用既有并发测试夹具与显式同步点/可控锁）在真实 MySQL 覆盖两种顺序：创建事务先持有上传管理员用户行锁并延迟提交时，清理事务等待同一锁，创建提交后清理在锁内查询到合同引用并跳过删除；清理事务先持有同一锁、锁内复核无引用并删除对象后提交，创建事务随后取得锁在锁内复核对象已不存在，返回 HTTP 400 `VALIDATION_FAILED` 定位 `contract.uploadReceipt`，不写入用户、合同或成功审计，不留下悬空引用。断言互斥来自数据库用户行锁并覆盖各自事务提交/回滚，不依赖 JVM 锁或仅加大宽限期。

## frontend--admin-personnel

### Requirement: 新增人员表单必传合同并自动识别预填

#### Scenario: 上传成功预填人员身份与首份合同字段

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::上传识别后预填人员与首份合同且可修改
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::新增表单显示首份合同区段并同步识别预填
- Assertion scope: 创建模式选择合法 PDF，断言先上传并自动调用待入职识别；识别返回姓名/身份证号/手机号/开始日期/结束日期/月薪非空值时对应输入预填且管理员可继续修改；合同编号保持建议值、签订日保持默认/可改、期限类型不被识别改写；对话框显示上传状态与首份合同区段并同步文本控制器。

#### Scenario: 识别失败或字段缺失保留并允许人工提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::识别失败保留附件凭据与表单并可重试或手填提交
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::选择/替换 PDF 上传失败与识别失败状态可见
- Assertion scope: 识别失败/超时/服务不可用时断言已选 PDF、有效 receipt、已填人员与合同字段不变，失败原因与重试入口可见；合法响应六字段全 `null`（无可识别字段）时断言显示无可识别字段提示并提供同凭据重试与人工手填入口、不预填、不显示失败原因；部分 `null` 且存在可识别字段时为成功态、仅将非 `null` 字段预填、其余保持可手填且不显示失败提示；`null` 字段不被填值；重试识别使用同一 receipt 不重新上传；重试或人工补齐必填项并具备有效 PDF 时可提交成功，失败/全空本身不阻断提交。

#### Scenario: 未上传或非法 PDF 阻断提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::新增人员必须上传合法 PDF 才可提交
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
- Assertion scope: 未选择 PDF、非 PDF/坏文件头/空文件/超过 20 MiB、上传未成功或失败时点击创建，断言附件字段旁就近提示错误、创建接口调用次数 0、其他人员与合同输入保留；识别失败本身不造成“未上传”提示或阻断有效表单。

#### Scenario: 人工字段、期限与编辑模式

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同固定期限日期校验与无固定期限清空
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::编辑资料不要求合同
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::编辑表单无首份合同区段
- Assertion scope: 断言表单可修改合同编号与默认业务当天签订日并提交；切换无固定期限清空/隐藏结束日期且请求 `endsOn=null`；固定期限缺结束日或结束早于开始显示字段错误且不请求；初始不填默认真实薪资；编辑模式不显示首份合同上传/合同字段、提交载荷不含 `contract`。

### Requirement: 新增人员原子提交与失败保留

#### Scenario: 完整表单提交原子创建成功

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::提交载荷包含首份合同字段规范化月薪与待入职凭据
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员请求嵌套首份合同与待入职凭据
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::新增成功后交付初始密码并保留继续分配
- Assertion scope: 断言控制器/适配器提交的 `POST /api/users` 请求同时含人员字段与 `contract`（编号、期限、日期、规范两位小数 `salary`、待入职 `uploadReceipt`）；页面测试断言成功响应后一次性初始密码对话框展示一次、继续分配归属入口保留、列表刷新且新员工与合同可见，不出现成功假象或半创建提示；既有 `PersonnelDraft`/模型/仓库默认实现相关测试同步 `firstContract` 后断言保持。

#### Scenario: 合同或人员字段错误就近回填并保留

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::合同字段与凭据错误回填并保留草稿
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::字段错误就近显示且保留输入
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::contract 字段错误映射到合同错误表
- Assertion scope: 服务端返回 `VALIDATION_FAILED`（`contract.salary`、`contract.uploadReceipt` 或人员字段）及网络/服务失败时，断言对应人员或合同字段旁显示错误、表单不关闭、已填内容/PDF/receipt 保留、不产生成功结果；适配器断言 `contract.*` 映射到 `contractFieldErrors` 而不丢失既有人员字段错误。

#### Scenario: 重复身份证冲突保留并走复职提示

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::重复身份证冲突保留表单与附件并展示复职入口
  - [X] pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart::新增人员重复身份证映射在岗离职提示与复职入口
- Assertion scope: 服务端返回在岗/离职冲突及 `existingUserId` 时，断言适配器/控制器显示对应“已有此人（仍然在岗）”或“请为其办理复职（已离职）”与复职入口，不产生创建成功结果，人员与合同输入、已上传 PDF/receipt 保留且合同未创建。

### Requirement: 新员工首份合同附件复用共享预览入口

#### Scenario: 上传成功可预览首份合同本地 PDF

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::上传成功首份合同附件名可打开共享预览且不发附件请求
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::首份合同本地预览不要求userId且关闭不丢草稿
- Assertion scope: 上传成功后（识别中/识别失败/识别完成未提交）首份合同附件文件名可点击，断言调用 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes: ..., closeSignal: controller, isCurrent: ...})` 的共享入口替身并传入本地文件名、字节与表单控制器关闭信号；不要求 `userId`/`contractId`、不调用合同附件 OSS 读取、不创建第二套渲染器；关闭预览后表单、已选文件、receipt 与识别状态保持；识别中/失败不阻断预览入口。

#### Scenario: 替换失败与提交后预览状态

- Test/check:
  - [X] pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::替换或失败后关闭旧预览并清空入口
  - [X] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::首份合同提交成功后附件预览切到已保存共享路径
- Assertion scope: 上传成功后替换 PDF、上传失败、清除/放弃或成功提交，断言通过共享入口 `closeSignal` + `isCurrent` 契约关闭旧预览/丢弃迟到资源、替换/失败后入口对应新状态或不可用、不显示旧字节；提交成功后首份合同按已保存合同的同一共享入口路径工作；已保存合同窗格预览/独立下载断言由 `preview-employee-contract-inline` 覆盖，本变更不重复修改其测试。
