# Test Plan

本计划按场景记录测试映射；勾选表示已核对测试正文与断言；测试执行记录见实际 CI/测试日志。范围覆盖公共存储协议、头像业务、事务补偿和静态部署契约，不执行云端写入或部署模拟。

## standard--backend-object-storage

### Requirement: 对象存取与业务文件准入分责

#### Scenario: Service 校验失败不触发存储

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidUploadOrPermissionNeverCallsOss
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadSizeBoundaryRejectsWithoutOss
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidFormatsNeverReachStorage
- Assertion scope: 非法字节或超限上传不增加 PUT；无权限读取不执行 GET；非法格式拒绝时旧 Key 与旧对象字节保持。
- Coverage note: `uploadSizeBoundaryRejectsWithoutOss` 未捕获或断言旧引用；旧引用保持由 `invalidFormatsNeverReachStorage` 单独覆盖。

#### Scenario: 不同业务使用同一存储能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::roundTripsDifferentValidatedContentTypes
- Assertion scope: 使用已校验 PNG 与普通文本测试输入，各自内容及 Content-Type 往返一致，共享层无头像白名单。

### Requirement: 存储位置和凭证由环境提供

#### Scenario: 外部配置决定目标

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::bindsExternalTargetsAndRejectsInvalidConfiguration
- Assertion scope: 分别装配两组位置；断言目标 Bucket/Region/前缀与 Endpoint 优先关系；缺项、非 HTTPS、凭证 URL、query、fragment、对象路径初始化失败。

#### Scenario: 临时凭证刷新及失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::refreshesCredentialsWithoutFallbackOrSecretLogs
- Assertion scope: 角色提供器轮换后新 token 用于后续请求；缺 token 或来源失败返回 `CREDENTIALS` 且不发请求；凭证模式保持 `ecs_ram_role`；日志不含 AccessKey、secret、token 或 Authorization。
- Coverage note: 未检查文件系统写入。

### Requirement: 对象命名空间按环境隔离

#### Scenario: 跨环境及非法 Key 被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::rejectsKeysOutsideConfiguredNamespace
- Assertion scope: 覆盖空/绝对 URL/控制字符/越界段、前缀边界 dev 与 development、UTF-8 1023 字节合法与超限 Key；非法输入不发请求。

#### Scenario: Key 冲突不覆盖不误删

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::conflictPreservesExistingObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::collisionNeverDeletesExistingObject
- Assertion scope: 确认禁覆盖请求和冲突异常，数据库保持旧引用，补偿不删除原已存在对象。


### Requirement: 存储错误保留可判别语义

#### Scenario: 缺失与故障分离

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::distinguishesNoSuchKeyFromStorageFailures
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::storageFailureIsInternalErrorNotMissingAvatar
- Assertion scope: NoSuchKey 才缺失；NoSuchBucket、AccessDenied、凭证、超时、限流及 5xx 保留原因并映射内部错误，不泄露云端信息。

#### Scenario: 幂等删除与上传结果不明

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::deleteMissingIsIdempotentAndLostPutResponseIsUnknown
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::putFailureAndLostResponseDoNotCommitReference
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
- Assertion scope: 重复删缺失对象成功；服务端接收 PUT 后断开响应产生结果不明，新引用不提交，旧引用保留。

### Requirement: 客户端与请求资源有明确生命周期

#### Scenario: 连续请求释放流并复用连接

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::closesResponsesAndReusesClientUntilShutdown
- Assertion scope: 成功、中途读异常及上传失败均释放流；同一客户端服务多次请求，停止时仅关闭一次。

#### Scenario: 存储不可用时有界失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::retriesWithinConfiguredTotalDeadline
- Assertion scope: 真实时钟与本地 HTTP 服务持续返回 500 时，调用在总耗时上界内终止，PUT 尝试次数不超过 3，且每次重试复用同一 Key、内容和禁覆盖头。
- Coverage note: 未分别断言连接预算与单次请求预算；只验证总耗时上界和尝试次数。

### Requirement: 清理枚举仅返回受限对象元信息

#### Scenario: 分页清理不扫描其他用途

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::listsOnlyBoundedMetadataWithinResourcePrefix
- Assertion scope: 目标前缀 dev、其他前缀 development/other 及多页候选下，只返回限定 Key/时间/游标，页长上限生效，无正文下载。

#### Scenario: 枚举失败不执行猜测删除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupPreservesMalformedForeignAndUnresolvedObjects
- Assertion scope: batch=2、maxPages=1 时分页限额推进；list 失败本轮返回 0；测试中创建的待处理对象、他人/其他环境对象、错误 UUID 与无法解析归属对象均保留。
- Coverage note: 未断言该场景中合法孤儿被删除；未在同一用例中断言 list 失败后下一轮重新枚举成功。

## backend--user

### Requirement: 用户头像路径由服务端生成并持久化

#### Scenario: 本人首次上传生成受控路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadsToOssWithServerGeneratedKey
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::normalizedContentCommitsAndIsReadableImmediately
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 本人上传写入服务端生成的本人前缀 Key；服务返回 `/api/users/{id}/avatar?v=uuid`；HTTP 详情/列表对未设置或越界引用不返回 avatarUrl，对有效 Key 返回同一形状且不含 `avatars/`。
- Coverage note: 测试前缀为空或未显式断言 Key 的环境前缀；未逐项断言响应不含 Bucket、Endpoint、签名或 `avatar_object_key` 字段。

#### Scenario: 客户端不能提交路径

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::clientLocationNeverSelectsObject
- Assertion scope: 携带文件名、URL、跨用户和跨环境位置时不参与 Key 生成，实际对象只属于本人受管前缀；最后一次 PUT 使用本人 Key，客户端位置参数未触发 GET/DELETE，存储键不包含 intruder 或 `..`。
- Coverage note: 现有断言只检查最后一次 PUT 与对象前缀，未遍历全部 PUT Key 证明客户端指定 Key 从未写入。

#### Scenario: 未设置头像

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::dropsLegacyReferencesWithoutCopying
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unsetAvatarReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 旧有测试头像不复制，未设置头像的新列为 null；旧列不存在；HTTP 未设置时无 avatarUrl 且读取返回 404。
- Coverage note: 未断言本地磁盘查询或旧字段读取路径。

### Requirement: 本人头像上传与图片校验

#### Scenario: PNG/JPEG 合法上传

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::validContentIsNormalizedBeforePut
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::normalizedContentCommitsAndIsReadableImmediately
- Assertion scope: PNG/JPEG、伪扩展名和不准确声明 MIME 的真实合法图片均归一化为最长边不超过 512 的 PNG，PUT 类型 image/png；真实提交后认证读取返回该新 PNG 与 ETag，立即生效。

#### Scenario: 超过 2 MiB

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadSizeBoundaryRejectsWithoutOss
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::multipartLimitKeepsStructuredFailure
- Assertion scope: 体积上限前一点和上限合法写入 `image/png`；上限后一字节及 Multipart 超限返回 `VALIDATION_FAILED(file)`，PUT 计数不增加。
- Coverage note: `uploadSizeBoundaryRejectsWithoutOss` 在超限前有合法上传，但未捕获或断言旧 Key 与旧对象字节；`multipartLimitKeepsStructuredFailure` 未准备旧头像。

#### Scenario: 伪 MIME、GIF 与不可解码文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidFormatsNeverReachStorage
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::fakeImageReturnsFieldValidation
- Assertion scope: Service 对真实 GIF 与 4 字节随机内容返回 `VALIDATION_FAILED`，PUT 不增加，旧 Key 与旧对象保持；HTTP 文本伪 PNG 返回 400 且定位 `error.fields.file`。
- Coverage note: 现有测试未覆盖 WebP 与截断内容；文本伪 PNG 仅由 HTTP 测试覆盖。

#### Scenario: 尺寸过小或过大

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::dimensionAndPixelBoundariesRejectBeforeStorage
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::validContentIsNormalizedBeforePut
- Assertion scope: 宽高 15/4097、4000×4001 与 4096×4096 等非法尺寸返回 `VALIDATION_FAILED`，PUT 不增加，旧 Key 与旧对象保持；16–4096 边界及 4000×4000 合法上传后输出最长边不超过 512；PNG/JPEG 800×600 归一化保持 4:3。
- Coverage note: 未断言 `fields.file`，也未以解码计数证明非法尺寸在完整解码前被拒。

#### Scenario: 上传不存在审核态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::uploadSucceedsWithoutReviewState
- Assertion scope: 上传成功返回受控 `avatarUrl`，响应中不存在 `reviewStatus` 或 `pendingReview`。
- Coverage note: 现有测试未查询数据库或 schema，数据库侧无审核状态未验证。

### Requirement: 头像读取服从用户可见权限

#### Scenario: 有查看权限的同事读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::colleagueWithViewPermissionReadsTargetAvatar
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::authorizedReadReturnsPngAndPrivateVersionCaching
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::readsOwnAvatarWithVersionEtag
- Assertion scope: 认证同事按 `user:view` 读取返回 PNG、ETag 和 PNG 首字节；本人读取的 ETag 带引号并可用 `If-None-Match` 返回 304。
- Coverage note: HTTP 测试未断言 `Cache-Control: private, no-cache`，也未断言响应头、正文和 DTO 不含 OSS 地址、签名、`avatar_object_key` 或完整 Key。

#### Scenario: 无权限读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::deniedViewNeverReadsOss
- Assertion scope: 矩阵拒绝时返回 `FORBIDDEN`，GET 次数不增加。

#### Scenario: 未认证读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unauthenticatedReadNeverCallsOss
- Assertion scope: 缺失凭据的上传和读取都返回 401 `UNAUTHENTICATED`；读取的 GET 次数不增加。

#### Scenario: 未设置或文件缺失

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::nullReferenceAndNoSuchKeyReturnNotFound
- Assertion scope: null 引用返回 404；带对象 Key 但明确 NoSuchKey 时返回 404，并真实执行一次 GET。
- Coverage note: 未断言 null 引用不调用 OSS、磁盘查询或数据库引用不变。

#### Scenario: 非法对象引用与存储故障

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::invalidReferencesNeverDriveExternalDeletion
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::storageFailureIsInternalErrorNotMissingAvatar
- Assertion scope: 越界路径和跨用户 Key 的读取返回 `NOT_FOUND`；非法旧引用不驱动外部 DELETE；合法引用的云端拒绝、超时、凭证或不可用故障返回 `INTERNAL_ERROR`，且读取真实执行一次 GET。
- Coverage note: 未对非法引用断言 HTTP 404 或 OSS GET 次数；HTTP 只覆盖合法引用的存储故障。

### Requirement: 头像替换失败保留旧值并补偿文件

#### Scenario: 数据库更新失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::rollbackAfterSaveFlushOrCommitCompensatesOnlyNewObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::actualCommitFailureRollsBackAndCompensatesNewObject
- Assertion scope: 真实 MySQL 约束触发失败、显式 rollback-only 与实际 commit 失败三条路径均保留旧引用与旧对象，并补偿删除本次新对象。
- Coverage note: 保存与 flush 未单独注入失败；回滚路径未注入补偿删除失败，未断言删除失败时数据库异常仍为主错误。

#### Scenario: 新文件写入失败

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::putFailureAndLostResponseDoNotCommitReference
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::collisionNeverDeletesExistingObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
- Assertion scope: PUT 明确拒绝不写新对象；响应丢失后不提交新引用、旧引用保持、未知新 Key 保留；碰撞对象不被补偿删除；`sweepRecoversOrphansWithoutCallbackState` 在独立测试中对手工孤儿执行后续扫描删除。
- Coverage note: 这些是不同测试状态，未在同一对象链条上连续验证“丢响应后由后续扫描删除未知 Key”；扫描用例使用手工孤儿对象。

#### Scenario: 提交后清理旧文件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::replacementDeletesOldFileAfterSuccess
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::afterCommitDeleteFailureStillReturnsCommittedAvatar
- Assertion scope: 替换成功后删除旧对象；真实 MySQL 提交后删除失败时上传仍返回成功，新引用和新对象可读，旧对象保留。
- Coverage note: 未在提交后删除失败场景中断言旧对象由后续扫描回收。

#### Scenario: 路径穿越

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::traversalPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::crossUserPathIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::invalidReferencesNeverDriveExternalDeletion
- Assertion scope: Key 生成和 URL 拒绝绝对路径、`..`、他人归属与其他环境；越界/跨用户引用读取返回 `NOT_FOUND`；非法旧引用不触发外部 DELETE。
- Coverage note: 未断言非法引用的 HTTP 404 或 OSS GET 计数；回调/扫描删除只由 `invalidReferencesNeverDriveExternalDeletion` 的 DELETE 计数覆盖。

#### Scenario: 并发替换与结果不明

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::concurrentReplacementsUseUserLock
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::unknownCommitDefersDeletionUntilCurrentRead
- Assertion scope: 两连接控制竞争，后写见先提交事实；注入已提交/未提交但 STATUS_UNKNOWN，确认不即时删新对象，独立持锁刷新后只删无引用对象。

### Requirement: 头像无引用对象可在退出后恢复清理

#### Scenario: 崩溃与补偿失败后回收

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
- Assertion scope: 以真实数据库手工构造孤儿对象并注入删除失败；扫描不删除当前引用，删除失败时孤儿保留，恢复后下一轮删除。
- Coverage note: 未构造 PUT 后未提交、提交后未清旧或进程退出状态；现有用例只覆盖手工孤儿与删除失败重试。

#### Scenario: 清理不干扰在途替换

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupWaitsForWriterAndSkipsYoungOrUncertainObjects
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupLockTimeoutPreservesObject
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupQueryFailurePreservesObject
- Assertion scope: 真实并发上传持锁时清理等待；宽限期前、等于、后一时刻边界；真实锁超时与查库故障均跳过，恢复后下一轮可删，不误删引用对象。

#### Scenario: 未知命名与其他业务对象保留

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupPreservesMalformedForeignAndUnresolvedObjects
- Assertion scope: 混合他人用途、其他环境、错误 UUID、用户不存在及未知归属对象，均不删除。
- Coverage note: 未断言严格合法的无引用孤儿在本场景被删除；该测试只覆盖异常与无法解析对象的保留。

## standard--backend-containerized-deployment

> 两个 REMOVED Requirements（`头像存储 root 可配置且跨发布持久化`、`头像目录权限、示例配置与备份恢复可执行`）没有 Scenario，不再建立映射。

### Requirement: OSS 存储配置与环境隔离

#### Scenario: 外部配置决定 OSS 位置与角色凭证

- Test/check:
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_oss_configuration_is_external_and_environment_isolated
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::bindsExternalTargetsAndRejectsInvalidConfiguration
  - [X] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::refreshesCredentialsWithoutFallbackOrSecretLogs
- Assertion scope: 应用配置只从环境变量读取 Bucket、Region、前缀、Endpoint 和凭证模式；Jenkins 以非 root 用户及无代理变量启动应用，源码与 Jenkins 不写实际 Bucket 或角色名；配置缺失、非法 Endpoint 或凭证不可用时初始化失败，临时凭证可刷新且日志不记录密钥或签名。
- Coverage note: 未检查文件系统写入；部署契约覆盖静态文件和环境变量形状；真实 ECS RAM 角色获取与私有 OSS 内网访问未在本轮执行，由部署验收覆盖。

### Requirement: OSS 容器接入、清退与恢复说明可执行

#### Scenario: 旧列与挂载完全退役

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::freshAndLegacySchemasUseOnlyObjectKey
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_local_avatar_storage_is_retired
  - [X] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_persistent_volumes_and_no_avatar_mounts
- Assertion scope: 空库和存量头像库升级后新列 null、旧列消失、其他用户字段与业务表保留；Docker、Jenkins、init、env 无旧头像配置、旧挂载或备份目录；HealthEndpointDatabaseDownTest 等不再设置 pandora.avatar.storage-root。
- Coverage note: 迁移由真实 MySQL 测试验证；Docker、Jenkins、init、env 由静态部署契约验证，未实际启动容器或执行云端恢复。
