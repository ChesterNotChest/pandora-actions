# standard--backend-object-storage Test Plan

Spec: [spec.md](spec.md)

## Current Mapping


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
