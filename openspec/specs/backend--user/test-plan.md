# backend--user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 生日字段边界

#### Scenario: 生日不得在 JSON 读取时被改写

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserContractPlanTest.java::test_生日不得在JSON读取时被改写`
- Assertion scope: 计划核对非法生日未被改写或写入。
- Coverage note: 该测试为计划项，尚未创建或确认。

#### Scenario: 生日空串

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::blankBirthdayIsRejected`
- Assertion scope: 原映射记载：三个用户写入形状都拒绝空串/纯空白；HTTP 由同一 converter 承接。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 请求体未知字段被拒绝

#### Scenario: 自助更新携带身份字段

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected`
  - [ ] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp`
- Assertion scope: 原映射记载：用户 DTO 与 HTTP 都整单 400；HTTP 使用生产 JacksonJsonHttpMessageConverter + 本模块。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 管理端更新携带已删除的年龄

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::legacyAgeIsRejected`
  - [ ] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp`
- Assertion scope: 原映射记载：新增/更新 DTO 与 HTTP 更新都拒绝 age，且不写入。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 拼错的字段名

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected`
- Assertion scope: 原映射记载：未知字段处理器按属性名统一拒绝；未单独构造 birthday/birthDay 的 HTTP 用例。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 首次登录与后续登录使用同一权限来源

#### Scenario: 员工首次登录

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 伪造客户端职位

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::missingOrForgedCredentialsAreUnauthenticated`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::credentialFailuresAreIndistinguishable`
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::loginFailuresLogoutAndDisabledSessions`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole`
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::employeeAdminLoginIsGrantedWithoutPositionGate`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 防护不改变职位、权限矩阵与登录规则

#### Scenario: 矩阵与职位集合不变

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 防护不分职位

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials`
- Assertion scope: 原映射未具体说明断言范围，待核对源码。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 用户头像路径由服务端生成并持久化

#### Scenario: 本人首次上传生成受控路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::uploadsOwnAvatar
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::uploadsOwnAvatarOverHttp
- Assertion scope: 数据库 `avatar_path` 以 `avatars/{本人 userId}/` 开头且文件存在；返回 URL 为 `/api/users/{userId}/avatar?v=<version>`，不包含 storage root 或 `avatars/`；HTTP 响应同样只暴露受控 `avatarUrl`。

#### Scenario: 客户端不能提交路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::clientCannotChoosePath
  - [X] pandora_server/src/com/pandora/server/tests/AvatarStorageTest.java::urlDoesNotLeakStorageRoot
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::multipartPathAndFilenameAreIgnored（planned, 未创建）
- Assertion scope: 服务端路径由 `AvatarPaths` 生成并按 userId 归属；`AvatarPaths.url` 对 `avatars/other/../../x.png`、`/etc/passwd`、跨用户路径返回 null。
- Coverage note: 现有测试证明 URL/路径生成层拒绝客户端路径，但没有测试在 multipart 中实际夹带 `path`/`filename` 并断言被忽略。

#### Scenario: 未设置头像

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::missingAvatarIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::missingAvatarReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 未设置头像时读取返回 `NOT_FOUND`/404；非法/越界路径时用户详情不返回 `avatarUrl`。
- Coverage note: 现有 `UserControllerTest` 只断言“设置后 URL”和“非法路径时缺失”，没有直接断言“从未设置时详情/摘要的 `avatarUrl` 为 null”；该 THEN 的一半未被覆盖。

### Requirement: 本人头像上传与图片校验

#### Scenario: PNG/JPEG 合法上传

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::normalizesPngToBoundedPng
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::normalizesJpegToPng
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::uploadsOwnAvatar
- Assertion scope: PNG/JPEG 输入被重编码为 PNG；输出宽高不超过 `OUTPUT_MAX_DIMENSION`；服务写入数据库和存储并返回新 URL。

#### Scenario: 超过 2 MiB

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::rejectsOversizedBytes
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::invalidImageDoesNotChangeAvatar
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::fakeImageReturnsFieldValidation
- Assertion scope: normalizer 拒绝超过 `MAX_UPLOAD_BYTES` 的字节；服务/HTTP 的 `VALIDATION_FAILED(file)` 与旧头像保持由伪图片用例覆盖（共享错误路径，不是超 2 MiB 专用）。
- Coverage note: 没有超 2 MiB 专用的服务/HTTP 用例，也没有超限时 `file` 字段错误与旧头像不变的断言；现有服务/HTTP 证据来自伪图片。

#### Scenario: 伪 MIME、GIF 与不可解码文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::rejectsSpoofedImage
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::rejectsGif
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::invalidImageDoesNotChangeAvatar
- Assertion scope: 文本伪图片和 GIF 被拒绝；伪图片经服务层返回 `VALIDATION_FAILED(file)` 并保留旧头像。
- Coverage note: 没有 WebP 专用用例；不可解码字节由文本伪图片覆盖。

#### Scenario: 尺寸过小或过大

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::rejectsTooSmall
  - [X] pandora_server/src/com/pandora/server/tests/AvatarImageNormalizerTest.java::rejectsTooLargeDimension
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::tooLargeDimensionReturnsFileValidationAndKeepsOldAvatar（planned, 未创建）
- Assertion scope: 8×8 与 4097×16 的 PNG 均抛出异常；现有 locator 只断言抛错，未断言 `VALIDATION_FAILED(file)`、拒绝发生在完整解码前、未落盘或旧头像不变。总像素超限没有独立用例。
- Coverage note: `rejectsTooLargeDimension` 的 DisplayName 虽写“在完整解码前拒绝”，测试体没有对应断言；`tooLargeDimensionReturns...` 是待创建的服务层计划用例，用于覆盖错误码与旧头像保持。未创建前不能把本场景视为完整覆盖。

#### Scenario: 上传不存在审核态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::uploadsOwnAvatar
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::uploadsOwnAvatarOverHttp
- Assertion scope: 上传成功立即写库并返回新 `avatarUrl`。
- Coverage note: 测试没有显式断言“不存在审核/待审/驳回字段”；`AvatarUpload` DTO 结构只有 `avatarUrl` 属实现检查，不构成行为断言。

### Requirement: 头像读取服从用户可见权限

#### Scenario: 有查看权限的同事读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::readsAvatarWithAuthenticationAndEtag
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::colleagueWithViewPermissionReadsTargetAvatar（planned, 未创建）
- Assertion scope: 已认证请求读取头像返回 `image/png`、PNG 字节和 ETag；相同 ETag 的第二次请求返回 304。
- Coverage note: 该测试的 actor 读取的是自己的 userId；没有测试另一个有查看权限的用户读取他人头像，因此“同事读取”未被直接覆盖。

#### Scenario: 无权限读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::deniedViewCannotRead
- Assertion scope: 无 `user:view` 权限时服务抛出 `FORBIDDEN`，不返回字节。
- Coverage note: 只有服务层 403；没有 HTTP 403 响应或“不返回图片字节”的响应体断言。

#### Scenario: 未认证读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::unauthenticatedIsRejected
- Assertion scope: 未带认证的上传和读取都返回 401 `UNAUTHENTICATED`。

#### Scenario: 未设置或文件缺失

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::missingAvatarIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::missingAvatarReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
- Assertion scope: `avatar_path == null` 返回 `NOT_FOUND`/404；越界/跨用户路径同样返回 `NOT_FOUND`；前端读取失败回退姓名首字且无异常。
- Coverage note: 没有“数据库路径存在但对应文件被删除”的专门测试；`missingAvatar` 覆盖的是 null 路径，不是已设置后文件缺失。

### Requirement: 头像替换失败保留旧值并补偿文件

#### Scenario: 数据库更新失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::failedDatabaseWriteKeepsOldAvatarAndCompensatesNewFile
- Assertion scope: 保存新路径抛错后旧 `avatar_path` 与旧字节仍在；新文件被删除，目录只保留一个常规文件。

#### Scenario: 新文件写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::storageWriteFailureKeepsOldAvatar
- Assertion scope: 存储写入抛错后旧 `avatar_path` 不变且旧文件仍存在。

#### Scenario: 提交后清理旧文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::replacementDeletesOldFileAfterSuccess
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::transactionCommitControlsOldFileCleanup
- Assertion scope: 第二次上传成功后旧文件不存在；事务提交前旧文件仍存在，执行 `afterCommit` 后才删除。
- Coverage note: 没有“旧文件删除失败只记录日志、不回滚新头像”的故障注入用例。

#### Scenario: 路径穿越

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarStorageTest.java::rejectsTraversalAndCrossUser
- Assertion scope: `../`、绝对路径和跨用户路径读取返回 `NOT_FOUND`/空；存储写入 `../escape.png` 抛 `IllegalArgumentException`。
