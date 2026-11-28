# Test Plan

以下定位均为实施阶段计划新增或改写的测试，所有映射保持未勾选。公共替身覆盖协议和故障，真实 MySQL 覆盖事务与并发；真实 OSS/容器测试使用显式隔离配置，计划阶段不执行云端写入或部署。

## standard--backend-object-storage

### Requirement: 对象存取与业务文件准入分责

#### Scenario: Service 校验失败不触发存储

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidUploadOrPermissionNeverCallsOss
- Assertion scope: 伪格式、大小和权限拒绝发生在 Service；OSS 写调用为零、引用不变。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 不同业务使用同一存储能力

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::roundTripsDifferentValidatedContentTypes
- Assertion scope: 使用已校验 PNG 与普通文本测试输入，各自内容及 Content-Type 往返一致，共享层无头像白名单。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 存储位置和凭证由环境提供

#### Scenario: 外部配置决定目标

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::bindsExternalTargetsAndRejectsInvalidConfiguration
- Assertion scope: 分别装配两组位置；断言目标 Bucket/Region/前缀与 Endpoint 优先关系；缺项、非 HTTPS、凭证 URL、query、fragment、对象路径初始化失败。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 临时凭证刷新及失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::refreshesCredentialsWithoutFallbackOrSecretLogs
- Assertion scope: 用可控角色提供器模拟轮换/故障，断言新凭证生效、故障终止、模式不变、无磁盘写及日志密钥/签名。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 对象命名空间按环境隔离

#### Scenario: 跨环境及非法 Key 被拒

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::rejectsKeysOutsideConfiguredNamespace
- Assertion scope: 覆盖空/绝对 URL/控制字符/越界段、前缀边界 dev 与 development、UTF-8 1023/1024 字节；非法输入不发请求。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: Key 冲突不覆盖不误删

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::conflictPreservesExistingObject
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::collisionNeverDeletesExistingObject
- Assertion scope: 确认禁覆盖请求和冲突异常，数据库保持旧引用，补偿不删除原已存在对象。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 版本控制前提不满足

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::rejectsEnabledSuspendedOrUnknownVersioning
- Assertion scope: 未启用状态通过，Enabled/Suspended/状态查询失败拒绝；无更改 Bucket 设置或改用其他 Bucket 的调用。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 存储错误保留可判别语义

#### Scenario: 缺失与故障分离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::distinguishesNoSuchKeyFromStorageFailures
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::storageFailureIsInternalErrorNotMissingAvatar
- Assertion scope: NoSuchKey 才缺失；NoSuchBucket、AccessDenied、凭证、超时、限流及 5xx 保留原因并映射内部错误，不泄露云端信息。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 幂等删除与上传结果不明

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::deleteMissingIsIdempotentAndLostPutResponseIsUnknown
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::lostPutResponseKeepsOldReferenceAndSweepsNewObject
- Assertion scope: 重复删缺失对象成功；服务端接收 PUT 后断开响应产生结果不明，新引用不提交，旧引用保留。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 客户端与请求资源有明确生命周期

#### Scenario: 连续请求释放流并复用连接

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::closesResponsesAndReusesClientUntilShutdown
- Assertion scope: 成功、中途读异常及上传失败均释放流；同一客户端服务多次请求，停止时仅关闭一次。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 存储不可用时有界失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::retriesWithinConfiguredTotalDeadline
- Assertion scope: 可控时钟/传输注入持续超时与可重试错误，断言连接/单次/总预算和尝试数上限，无无限重试或本地替代。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 清理枚举仅返回受限对象元信息

#### Scenario: 分页清理不扫描其他用途

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageTest.java::listsOnlyBoundedMetadataWithinResourcePrefix
- Assertion scope: 两个环境、多种用途及多页候选下，只返回限定 Key/时间/游标，页长上限生效，无正文下载。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 枚举失败不执行猜测删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::pageFailureOrBudgetStopsWithoutGuessingReferences
- Assertion scope: 分页中断和页预算耗尽时停止，可继续/重启重扫，不从未返回页推导引用缺失或调用不明对象删除。
- Coverage note: 计划新增或改写的断言，待实施确认。

## backend--user

### Requirement: 用户头像路径由服务端生成并持久化

#### Scenario: 本人首次上传生成受控路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadsToOssWithServerGeneratedKey
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 保存新字段中本环境本人 UUID Key；URL 形状不变，详情和列表不泄露 Key、Bucket、Endpoint 或签名。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 客户端不能提交路径

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::clientLocationNeverSelectsObject
- Assertion scope: 携带文件名、URL、跨用户和跨环境位置时不参与 Key 生成，实际对象只属于本人受管前缀；客户端指定对象未被 GET、PUT 或 DELETE 访问，不被读取、覆盖或删除。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 未设置头像

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::dropsLegacyReferencesWithoutCopying
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unsetAvatarReturnsNotFound
- Assertion scope: 旧有测试头像和未设置头像的新列均为 null；旧列不存在；API 无 avatarUrl 且读为 404，没有本地读取。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 本人头像上传与图片校验

#### Scenario: PNG/JPEG 合法上传

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::validContentIsNormalizedBeforePut
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::normalizedContentCommitsAndIsReadableImmediately
- Assertion scope: PNG/JPEG、伪扩展名和不准确声明 MIME 的真实合法图片均归一化为最长边不超过 512 的 PNG，PUT 类型 image/png；真实提交后认证读取返回该新 PNG 与新版本，立即生效。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 超过 2 MiB

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::uploadSizeBoundaryRejectsWithoutOss
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::multipartLimitKeepsStructuredFailure
- Assertion scope: 体积上限前一点、上限、上限后一字节；越限 400 file、无 PUT、旧值/对象不变；传输层超限仍返回结构化错误。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 伪 MIME、GIF 与不可解码文件

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::invalidFormatsNeverReachStorage
- Assertion scope: 文本伪 PNG、GIF、WebP、截断和随机字节均在 Service 拒绝，file 错误与零存储调用。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 尺寸过小或过大

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::dimensionAndPixelBoundariesRejectBeforeStorage
- Assertion scope: 宽高 15/16/17/4095/4096/4097，像素上限前一点/等于/超出，断言超限完整解码和 PUT 前拒绝；拒绝后旧 avatar_object_key 和旧 OSS 对象字节保持不变；合法尺寸及原比例保持。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 上传不存在审核态

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::uploadSucceedsWithoutReviewState
- Assertion scope: 成功后新头像立即可读，响应和数据库无新增审核状态。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 头像读取服从用户可见权限

#### Scenario: 有查看权限的同事读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::authorizedReadReturnsPngAndPrivateVersionCaching
- Assertion scope: 真实认证同事按 user:view 获取字节；PNG、带引号 ETag、private/no-cache 及条件请求行为保持，响应头、正文及 DTO 不包含 OSS 地址、签名、avatar_object_key 字段或完整对象 Key。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 无权限读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarServiceTest.java::deniedViewNeverReadsOss
- Assertion scope: 矩阵拒绝时 FORBIDDEN，GET 不被调用，引用不变。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 未认证读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::unauthenticatedReadNeverCallsOss
- Assertion scope: 无效/缺失凭据返回既有未认证响应，没有 GET 或对象泄露。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 未设置或文件缺失

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::nullReferenceAndNoSuchKeyReturnNotFound
- Assertion scope: null 引用无需调用 OSS，明确 NoSuchKey 返回 404；无磁盘查询、数据库不改写。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 非法对象引用与存储故障

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarHttpTest.java::storageFailureIsInternalErrorNotMissingAvatar
- Assertion scope: 他人/其他环境/URL/越界 Key 不访问 OSS、404；合法 Key 的云端拒绝/超时/故障为内部错误，引用不变。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 头像替换失败保留旧值并补偿文件

#### Scenario: 数据库更新失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::rollbackAfterSaveFlushOrCommitCompensatesOnlyNewObject
- Assertion scope: 真实 MySQL 保存、flush、提交明确回滚分别注入失败，其他连接观察旧引用与旧对象保留；新对象删除或可由扫描回收；删除失败不覆盖主异常。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 新文件写入失败

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::putFailureAndLostResponseDoNotCommitReference
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::collisionNeverDeletesExistingObject
- Assertion scope: 明确拒绝、服务端已写但丢响应及碰撞分别验证：无新引用、旧头像保持，不明新 Key 可清理、碰撞对象不被补偿删除。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 提交后清理旧文件

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::afterCommitDeleteFailureStillReturnsCommittedAvatar
- Assertion scope: 真实提交后才允许删旧对象；删除成功/失败下客户端均得到新头像成功，失败旧对象后续回收，新对象可读。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 路径穿越

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeysTest.java::rejectsForeignOrMalformedAvatarKeys
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::invalidReferencesNeverDriveExternalDeletion
- Assertion scope: 越界/绝对位置/他人引用读取 404；回调和扫描均不能据此删除外部对象。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 并发替换与结果不明

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::concurrentReplacementsUseUserLock
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::unknownCommitDefersDeletionUntilCurrentRead
- Assertion scope: 两连接控制竞争，后写见先提交事实；注入已提交/未提交但 STATUS_UNKNOWN，确认不即时删新对象，独立持锁刷新后只删无引用对象。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: 头像无引用对象可在退出后恢复清理

#### Scenario: 崩溃与补偿失败后回收

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::sweepRecoversOrphansWithoutCallbackState
  - [ ] pandora_server/src/com/pandora/server/tests/integration/AvatarOssContainerTest.java::restartRecoversInterruptedAvatarWrites
- Assertion scope: 以真实数据库构造 PUT 后无提交、提交后未清旧及删除失败；容器终止/重启丢失全部内存后扫描回收无引用对象，当前头像保留，失败下一轮重试。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 清理不干扰在途替换

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupWaitsForWriterAndSkipsYoungOrUncertainObjects
- Assertion scope: 真实并发上传持锁时清理等待，宽限期前一点/等于/后一时刻；锁超时和数据库故障安全跳过，不误删引用对象。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 未知命名与其他业务对象保留

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarOssMysqlTest.java::cleanupPreservesMalformedForeignAndUnresolvedObjects
- Assertion scope: 混合他人用途、其他环境、错误 UUID、用户不存在及未知归属对象，均不删除；只有严格合法、持锁查明未引用的对象可删。
- Coverage note: 计划新增或改写的断言，待实施确认。

## standard--backend-containerized-deployment

### Requirement: OSS 存储配置与环境隔离

#### Scenario: 发布不丢对象头像

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/integration/AvatarOssContainerTest.java::recreatedApplicationReadsExistingAvatar
- Assertion scope: 同一数据库/OSS 下重建镜像容器，头像仍可经认证读取，运行配置无本地头像挂载或目录初始化，也未清空 OSS。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: dev 与 master 隔离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageConfigurationTest.java::rejectsOverlappingEnvironmentTargets
  - [ ] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_oss_configuration_is_external_and_environment_isolated
- Assertion scope: 同 Bucket 同/父子前缀拒绝，段边界分离或不同 Bucket 接受；部署外置两环境配置，不写实际 URL/Bucket/角色名。
- Coverage note: 计划新增或改写的断言，待实施确认。

### Requirement: OSS 容器接入、清退与恢复说明可执行

#### Scenario: 容器临时凭证与对象往返

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/shared/oss/OssStorageLiveTest.java::roleCredentialsRoundTripPrivateObjects
  - [ ] pandora_server/src/com/pandora/server/tests/integration/AvatarOssContainerTest.java::candidateContainerUsesRoleAndPrivateOss
- Assertion scope: 真实角色/内网与候选容器分别 PUT/GET 内容比对/DELETE；容器身份网络与应用相同，无签名或凭证日志，失败门禁停止且未换公开/静态密钥/本地方式。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 旧列与挂载完全退役

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AvatarObjectKeyMigrationMysqlTest.java::freshAndLegacySchemasUseOnlyObjectKey
  - [ ] scripts/ci/tests/test_deployment_contract.py::DeploymentContractTest.test_local_avatar_storage_is_retired
- Assertion scope: 空库和存量头像库升级后新列 null、旧列消失、其他用户字段/业务表保留；当前源码与测试装配及 Docker/Jenkins/init/env 无本地驱动、旧配置或 bind mount；init、根 .env.example 与现行 deploy 文档不再含 AVATAR_ROOT、avatars-backup-、旧本地成对目录备份提示或 deploy/avatar-storage.md 引用，HealthEndpointDatabaseDownTest 等测试不再设置 pandora.avatar.storage-root；新指引指向 OSS 对象与数据库的备份恢复。
- Coverage note: 计划新增或改写的断言，待实施确认。

#### Scenario: 数据与对象共同恢复

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/integration/AvatarOssContainerTest.java::restoredDatabaseAndObjectsResolveSameAvatar
- Assertion scope: 隔离库/专用前缀备份后在匹配配置恢复引用和对象，经认证读取相同头像；验证文档命令可执行且不依赖旧目录。
- Coverage note: 计划新增或改写的断言，待实施确认。
