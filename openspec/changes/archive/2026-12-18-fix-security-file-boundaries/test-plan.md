# Test Plan

## backend--user

### Requirement: 头像上传只接受单个文件部分

#### Scenario: 缺失或错误字段名沿用绑定失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::missingFileReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 既有 `missingFileReturnsFieldValidation` 仅断言 `POST /api/profile/avatar` 无文件部分时返回 HTTP 400、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在；已实现的 `duplicateAndMultipleFilePartsRejected` 补充断言缺失 `file` 与字段名错误（仅有其他字段名文件部分）请求返回 HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在、无新增 OSS 对象、原头像 Key 与用户记录不变。
- Coverage note: 既有用例未断言无写入及旧头像/用户记录不变，也未覆盖错误字段名；这些 THEN 断言由已实现并勾选的 `duplicateAndMultipleFilePartsRejected` 覆盖，端到端由 `SecurityFileTest#file09SizeAndMultipartBoundaries` 佐证。

#### Scenario: 重复或多余文件部分在认证后被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::duplicateAndMultipleFilePartsRejected
- Assertion scope: 现有 FILE-09 用例提交头像重复同名 `file` 部分时断言响应为 400/413、存储对象数量不增加；已实现的 `duplicateAndMultipleFilePartsRejected` 覆盖错误字段名（400 `VALIDATION_FAILED`、`error.fields.file` 存在）、已认证重复同名 `file` 与 `file`+其他文件字段（HTTP 400、`success=false`、`error.code=VALIDATION_FAILED`、`error.fields.file` 存在、旧头像 Key 不变、OSS/DB 无新增、响应不含对象 Key 或存储路径）、无效令牌同类请求返回 401 且不写入。
- Coverage note: 现有 FILE-09 对头像重复部分只断言状态范围与存储计数，未单独断言业务码、字段、无效令牌优先级和旧引用；这些由已实现并勾选的 `duplicateAndMultipleFilePartsRejected` 覆盖，端到端由 `SecurityFileTest#file09SizeAndMultipartBoundaries` 佐证。头像入口现有 `MatrixRolePermissions` 对所有职位授予 `edit:user=slf`，无天然无权限账号，故不声明/测试头像无权限畸形优先级。

#### Scenario: 合法单文件上传保持成功

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::uploadSucceedsWithoutReviewState
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::clientLocationNeverSelectsObject
- Assertion scope: `uploadSucceedsWithoutReviewState` 断言单个 `file` PNG 上传返回 HTTP 200、`$.success=true`、`avatarUrl` 以 `/api/users/{id}/avatar?v=` 开头且不含 `avatars/`；`clientLocationNeverSelectsObject` 断言客户端路径/文件名参数不参与对象选择、`reviewStatus` 与 `pendingReview` 键不存在、用户记录 `avatarObjectKey` 写入 `avatars/{id}/` 新 Key 且属于本人、OSS 只新增一次 PUT 且无 GET/DELETE。
- Coverage note: 两个既有 HTTP 方法未直接断言缩放/归一化后的图片尺寸；该部分由既有 `AvatarServiceTest::validContentIsNormalizedBeforePut` 与 `dimensionAndPixelBoundariesRejectBeforeStorage` 覆盖，本变更不修改。`clientLocationNeverSelectsObject` 只断言响应 JSON 无 `reviewStatus`/`pendingReview` 键及用户 `avatarObjectKey` 与最后一次 PUT Key 一致，不断言数据库层原子写入。认证、权限与不存在语义保持不变由既有 `AvatarHttpTest::unauthenticatedReadNeverCallsOss`（未认证上传/读取 401）、`unsetAvatarReturnsNotFound`（无头像 NOT_FOUND）与 `colleagueWithViewPermissionReadsTargetAvatar` 覆盖。

### Requirement: 头像响应禁止 MIME 嗅探

#### Scenario: 头像 200 与 304 响应带 nosniff

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::authorizedReadReturnsPngAndPrivateVersionCaching
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::avatarResponsesSetNosniff
- Assertion scope: 现有 FILE-11 用例断言头像 200 响应的 `Content-Type=image/png` 与 `X-Content-Type-Options: nosniff` 存在；`authorizedReadReturnsPngAndPrivateVersionCaching` 断言头像读取 200 的 `Content-Type=image/png`、存在非空 ETag、PNG 魔数首字节，以及匹配 `If-None-Match` 再次读取返回 304；已实现的 `avatarResponsesSetNosniff` 断言 200 与 304 均含 nosniff、200 与 304 的 `Cache-Control` 同时包含 `private` 与 `no-cache`、304 无正文及版本 ETag，200 不泄露对象 Key/存储路径。
- Coverage note: FILE-11 未覆盖 304 分支的响应头，`authorizedReadReturnsPngAndPrivateVersionCaching` 未断言 `Cache-Control` 与 nosniff；这些断言由已实现并勾选的 `avatarResponsesSetNosniff` 覆盖。FILE-11 端到端在同步 dev 后运行通过。

## backend--employee-contract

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
