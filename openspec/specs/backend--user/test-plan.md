# backend--user Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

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
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::multipartPathAndFilenameAreIgnored
- Assertion scope: 服务端路径由 `AvatarPaths` 生成并按 userId 归属；无效 URL 路径被拒绝；HTTP 上传时附带穿越路径和文件名也只写入服务端生成的用户目录。

#### Scenario: 未设置头像

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::missingAvatarIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::missingAvatarReturnsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::avatarUrlIsExposedWithoutStoragePath
- Assertion scope: 未设置头像时 `avatar_path` 为 null，详情与列表摘要都不返回 `avatarUrl`；读取返回 `NOT_FOUND`/404，而不是空文件或外部素材。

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
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::tooLargeDimensionReturnsFileValidationAndKeepsOldAvatar
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::uploadAcceptsWidthBoundariesAndRejectsWidthBelowMinimum
- Assertion scope: 8×8 与 4097×16 的 PNG 被拒；4097×16 在服务层返回 `VALIDATION_FAILED(file)`，旧路径和字节不变且没有额外文件。高度固定 16 像素时，宽度 16、17、64、4095、4096 均生成可读取的版本资源，15 与 4097 均返回 file 校验错误并保留原图。
- Coverage note: 尚未直接断言拒绝发生在完整解码前；总像素超限没有独立用例。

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
  - [X] pandora_server/src/com/pandora/server/tests/AvatarHttpTest.java::colleagueWithViewPermissionReadsTargetAvatar
- Assertion scope: 本人和有查看权限的同事读取头像均返回 `image/png`、PNG 字节及 ETag；本人读取时相同 ETag 返回 304。
- Coverage note: 权限矩阵和用户仓储使用测试替身。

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
- Coverage note: 没有“数据库路径存在但对应文件已被删除”的专门测试；`missingAvatar` 覆盖 null 路径，`AvatarHttpTest::missingFileReturnsFieldValidation` 是上传请求缺少 multipart 文件，不是已设置后文件缺失。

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

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailExposesProfileFieldsWithoutAge
- Assertion scope: 详情 JSON 返回姓名、身份证号、邮箱、生日、职位、电话、MBTI 与在岗状态，且不含 age；列表与详情读形状均不含口令字段。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
- Assertion scope: 用户记录本身不存组织归属，详情只投影关系表里的有效成员归属，负责人事实单独给出。

#### Scenario: 未登记身份信息

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::unregisteredIdentityFieldsStayNullInDetail
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailWithoutIdentityFieldsKeepsThemNull
- Assertion scope: 未登记时详情 DTO 的身份证号、邮箱、生日为 null，HTTP 详情不返回这些字段；电话与 MBTI 同样按未填写保持空值。
- Coverage note: “画像上下文中的年龄显示「未填写」”属前端 `frontend--field-profile` 展示场景，本后端计划不映射。

### Requirement: 用户基础字段边界

#### Scenario: 姓名 64/65 字符边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建与更新合法五点为 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、空白、33 码点及其他非法字符拒绝，非身份资料不部分更新。本人入口不含姓名。

#### Scenario: 电话 32/33 字符与控制字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 三个写入口统一为合法大陆 11 位手机号；空白可清除；非法长度、号段及字符定位 phone，拒绝更新时原值保持。

#### Scenario: 邮箱长度与地址形状边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 128 个字符的合法邮箱可入、129 个字符返回 `VALIDATION_FAILED(email)`；非法地址形状按字段拒绝，且创建与管理员更新都不写入同请求的其他资料。

#### Scenario: 非法更新不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 电话非法、邮箱非法或姓名非法时，同请求的其他字段都不写入；管理员与本人入口一致。

### Requirement: 生日字段边界

#### Scenario: 生日不得在 JSON 读取时被改写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::blankBirthdayIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser`
- Assertion scope: 独立 birthday 键不在请求形状中，含 null、空串、合法或非法日期均整单拒绝；生日与同次提交的其他资料不变。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 生日空串

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::blankBirthdayIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser`
- Assertion scope: 空串与空白都拒绝，不静默转成 null 清除原生日；HTTP 更新同样返回 400 VALIDATION_FAILED，原生日保持。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

### Requirement: 请求体未知字段被拒绝

#### Scenario: 自助更新携带身份字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest`
- Assertion scope: 本人更新请求携带 realName/idCard/position/birthday 都整单拒绝，不静默丢弃；HTTP 自助更新同时携带姓名、身份证号与邮箱时返回 400 VALIDATION_FAILED，身份、职位和邮箱均保持原值。
- Coverage note: 生产请求转换与控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 管理端更新携带已删除的年龄

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::legacyAgeIsRejected
  - [X] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp`
- Assertion scope: 新增与更新请求携带 age 都整单拒绝；管理端 HTTP 请求同时携带 age 与邮箱时返回 400 VALIDATION_FAILED，姓名与邮箱不变。
- Coverage note: 生产请求转换与控制器覆盖 HTTP 路径，用户存储为内存测试替身。

#### Scenario: 拼错的字段名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::unknownFieldsOnUserRequestsAreRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::nonUserRequestsKeepUnknownFieldCompatibility
  - [X] `pandora_server/src/com/pandora/server/tests/UserControllerTest.java::misspelledBirthdayFieldIsRejectedWithoutChangingUser`
- Assertion scope: 用户请求携带形状外字段整单 400 且不写入；birthDay 拼写错误返回 400 VALIDATION_FAILED，原生日与同次提交的姓名不变；严格性只作用于用户请求，其他请求保持未知字段兼容。
- Coverage note: 生产请求转换和控制器覆盖 HTTP 路径，用户存储为内存测试替身。

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::blankTextClearsOverHttp
- Assertion scope: 本人更新只接受电话、邮箱、MBTI 三个可写项，空串清空、缺省保持，生日不随本人请求改变。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::selfUpdateOffersNoPositionField
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
- Assertion scope: 本人更新请求形状无职位字段，携带身份/职位/生日字段整单拒绝。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::selfUpdateWithIdentityFieldsRejectsEntireRequest
- Assertion scope: 管理员以当前会话走 `/api/profile` 提交姓名、身份证号、生日与邮箱时整单 400，姓名、身份证号、生日、邮箱与职位均保持原值。

### Requirement: 用户详情返回在职天数派生字段

#### Scenario: 按创建时间派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::employmentDaysUsesBusinessCalendarDays
- Assertion scope: 按东八区业务日历自然日差派生，同日 0 天、未来创建不为负、缺失为 null。

#### Scenario: 只读派生不落库

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailExposesEmploymentDays
  - [X] pandora_server/src/com/pandora/server/schema/User.java（源码人工复核，非自动化断言）：实体没有 employmentDays 字段
- Assertion scope: 详情实时返回派生值且不落库；实体无对应列由源码人工复核佐证。

### Requirement: 本人资料更新不改变归属与密码

#### Scenario: 本人资料更新不改变归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 本人与管理员更新请求形状均无归属字段，更新不改变部门/团队归属。

#### Scenario: 本人资料更新不改变密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 本人更新请求形状不含口令字段，携带口令类字段按未知字段整单拒绝；本人资料更新后密码散列保持原值；读形状不带散列。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 集合外的职位取值按字段拒绝且不保存，证明取值闭合。

#### Scenario: 层级比较

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PositionTest.java::levelsFollowTheDeclaredHierarchy
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 直接断言管理员与创始人同级、逐级高于部门老总/团队长/员工，同级与员工自我比较不为“更高”；组织事实测试再从职位上限与负责人精确匹配侧验证层级后果。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PositionTest.java::adminAndFounderRemainDistinctValues
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::空库且配置完整：建立管理员，库中只有散列
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 枚举中 ADMIN 与 FOUNDER 是不同取值但 level 相同，角色映射分别为 ADMIN/FOUNDER；引导器以管理员取值建立首个管理员，非法职位被拒。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
- Assertion scope: 管理员可新增人员并办理离职，离职置 DISABLED 且记录保留。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
- Assertion scope: 创始人不能录入；非管理员也不能办理离职，目标仍为 ENABLED，失败不改变状态。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
  - [X] pandora_server/src/com/pandora/server/controller/UserController.java:1-80（源码人工复核，非自动化断言）：无 DELETE 人员映射
- Assertion scope: 人员移除表达为离职（DISABLED），记录保留；HTTP 层无 DELETE 端点由人工复核。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
- Assertion scope: MySQL 真库用例从真实会话建立、业务流使用到改密/退出后撤销串起主链路；创建→改密→离职的完整状态迁移无单一用例逐段断言。

#### Scenario: 离职不删除记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::disableKeepsRecord
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职只置状态并清理组织引用，用户记录保留可查。

### Requirement: 生命周期写入口在事务内锁定用户行

#### Scenario: 同一用户两个生命周期写串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::同一用户两事务串行；后进入者在锁后看到对方提交，不读到旧职位/状态
- Assertion scope: 同一用户两个生命周期写事务串行，后进入者看到对方提交后的状态。

#### Scenario: 锁必须在已有事务内

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::锁必须在已有事务内，MANDATORY 不退化为进程内锁
- Assertion scope: 锁传播为 MANDATORY，事务外调用被拒绝，不退化为进程内锁。

### Requirement: 用户锁后使用数据库当前事实

#### Scenario: 锁后使用当前职位与状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::职位变更持用户锁时任命等待，提交后按锁后新职位拒绝任命
  - [X] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::同一用户两事务串行；后进入者在锁后看到对方提交，不读到旧职位/状态
- Assertion scope: 锁后读数据库当前职位/状态：任命等待职位变更提交后按新职位判定，不读缓存旧值。

### Requirement: 不存在用户只空锁且不泄露存在性

#### Scenario: 不存在用户只空锁

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserLifecycleLockSqliteTest.java::不存在用户只空锁，不创建记录
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserDisableReturnsNotFoundWithoutCreatingRow
- Assertion scope: 锁对不存在用户影响 0 行、不创建记录；服务入口随后返回 NOT_FOUND，不以锁结果泄露存在性。

### Requirement: 离职在同一事务置状态并清理组织引用

#### Scenario: 离职一次清理全部引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 同一事务内置 DISABLED 并清空部门/团队关系与负责人引用。

#### Scenario: 中途失败整体回滚

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::事务内注入失败：用户状态、部门/团队关系与负责人引用全部回滚
- Assertion scope: 清理中途失败时状态与全部引用回滚，不留部分离职。

### Requirement: 离职按关系类型清理部门与团队引用

#### Scenario: 只失效有效团队关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 有效部门/团队关系被失效；历史团队关系行仍保留为 disabled，不因本次清理复活或删除。
- Coverage note: 表没有 `updated_at`/写入次数，无法证明历史已停用行未被重复 UPDATE；现有断言只能确认其最终仍为 disabled 且行仍在。

### Requirement: 离职清空负责人并保留用户与组织记录

#### Scenario: 用户与组织记录保留

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职后部门、团队记录与负责人字段被清空但组织实体保留。

### Requirement: 离职无需改派且可重复清理

#### Scenario: 无需人工改派

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::组织先提交时离职随后清理：部门成员与团队成员均被移除
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职一次清理：部门/团队关系、全部负责人引用清空，用户与组织记录保留
- Assertion scope: 离职自动清空负责人引用，无需人工改派步骤。

#### Scenario: 重复离职幂等清理遗留引用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::重复离职：再次清理离职后遗留的有效关系与负责人引用，且不复活历史行
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::repeatedDisableCascadesAgain
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::repeatedDisableCascadesAgain
- Assertion scope: 重复离职再次清理遗留引用且不复活历史行。

### Requirement: 组织新增成员与任命先锁目标用户

#### Scenario: 离职持锁时新增成员等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时新增部门成员等待，提交后按已离职用户拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时新增团队成员等待，提交后按已离职用户拒绝
- Assertion scope: 部门与团队新增成员在离职持锁时等待，提交后按已离职拒绝。

#### Scenario: 任命先提交时离职随后清理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::组织先提交时离职随后清理：部门成员与团队成员均被移除
- Assertion scope: 任命先提交成功后，随后的离职清理把该引用移除。

### Requirement: 组织写锁序为用户、部门、团队

#### Scenario: 职位变更与任命串行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::职位变更持用户锁时任命等待，提交后按锁后新职位拒绝任命
- Assertion scope: 任命在职位变更持锁时等待，提交后按最新职位判定。

### Requirement: 组织任命锁后按最新职位状态校验

#### Scenario: 离职持锁时任命等待

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时部门任命等待，提交后按已离职负责人拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserDepartureCascadeSqliteTest.java::离职持用户锁时团队任命等待，提交后按已离职负责人拒绝
- Assertion scope: 部门与团队任命在离职持锁时等待，提交后按已离职拒绝。

### Requirement: 共享锁不改变授权与团队长边界

#### Scenario: 团队长边界不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamPermissionTest.java::团队长只在本人负责团队上放行
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::团队长不能维护其他负责人所负责的团队，即使同部门
- Assertion scope: 共享锁路径下团队长仍只维护本人负责团队，授权边界不变。

### Requirement: 用户读写采用用户资源权限

#### Scenario: 非管理员修改他人资料

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 非管理员对他人资料更新被 FORBIDDEN 拒绝。

#### Scenario: 查看他人资料

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::anyoneCanViewAnotherProfile
- Assertion scope: 任意职位都可查看他人资料详情。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 资料更新请求形状无归属字段，部门/团队归属不受影响。

### Requirement: 人员列表支持内容关键词搜索

#### Scenario: 姓名、登录名、电话分别命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::keywordMatchesEachFieldAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 内存假仓储与真实 SQLite SQL 都按三字段 OR 命中。

#### Scenario: 同一人员多字段命中只返回一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::keywordMatchesEachFieldAndDeduplicates
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 多字段同时命中同一人员只返回一条，total 不重复计数。

#### Scenario: 关键词与状态和权限 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::keywordAndStatusAreCombined
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词与状态/逻辑删除 AND；无权限先拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::listRequiresViewPermissionBeforeSearch
- Assertion scope: 关键词与状态、逻辑删除在同一谓词内 AND；无查看权限先拒绝且不执行内容查询。

#### Scenario: 分页和 total 使用同一最终集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::keywordPaginationAndTotalUseSameFinalSet
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：分页不重不漏，total 与最终去重集合一致
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::keywordPaginationAndTotalUseSameFinalSet
- Assertion scope: 分页取自同一去重集合，total 与最终集合一致，不重不漏。

#### Scenario: 空关键词不限制内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankKeywordDoesNotRestrictContent
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：空关键词不限制内容，状态仍生效
- Assertion scope: 空白关键词不产生内容过滤，状态过滤仍生效。

#### Scenario: 特殊字符按字面匹配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::searchSpecialCharactersAreLiteral
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：%/ /! 按字面匹配，不展开为通配符
- Assertion scope: LIKE 通配字符按字面匹配，不展开。

#### Scenario: 不搜索密码、散列、认证信息与职位枚举

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::searchDoesNotUsePasswordHashOrPosition
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：密码散列、认证信息与职位枚举不参与搜索
- Assertion scope: 口令散列、认证信息与职位枚举不出现在搜索谓词里。

### Requirement: 人员列表状态 ALL 使用统一查询

#### Scenario: 缺省仍只看在岗

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::listFiltersByStatus
- Assertion scope: 不传 status 时默认只返回 ENABLED。

#### Scenario: ALL 一次查询包含两种状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：status=ALL 一次查询包含两种状态，统一排序与 total
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::listAllStatusOverHttp
- Assertion scope: status=ALL 用一次统一查询返回两种状态，排序与 total 同源。

#### Scenario: 非法状态被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidStatusIsRejectedBeforeSearch
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidStatusIsRejectedBeforeSearch
- Assertion scope: 非法 status 返回 400 且不执行内容查询。

### Requirement: 职位变更仅管理员且独立于 user.edit

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::explicitMngEditDoesNotGrantPositionChange
- Assertion scope: 显式 mng:edit:user 也不放行职位变更；职位不变时普通资料仍可保存。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::explicitMngEditDoesNotGrantPositionChange
- Assertion scope: 同一请求职位未变化时按普通资料保存成功。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRequiresAdmin
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 管理员可改他人职位，仍受取值校验与组织上限校验约束。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRejectedWhenTeamAffiliationExceedsLimit
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 组织上限与负责人不兼容两类拒绝都原子完成，资料与关系不变。

### Requirement: 负责人职位精确匹配且可空

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 负责部门（或同时负责部门与团队）的人 `fitsPosition(TEAM_LEAD)` 为 false；服务层原子拒绝且不自动摘除负责人引用。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 负责部门或团队的人 `fitsPosition(STAFF)` 为 false；服务层对负责人不匹配的职位变更原子拒绝，不自动摘除引用。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 部门负责人 `fitsPosition(DEPT_HEAD)` 与团队负责人 `fitsPosition(TEAM_LEAD)` 为 true；服务层在组织事实允许时完成变更。

#### Scenario: 负责人可空且可负责多个组织

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 负责人可为空；同一用户可负责两个部门，也可同时负责部门与团队。

### Requirement: 职位变更不得使既有组织关系超过层级上限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeRejectedWhenTeamAffiliationExceedsLimit
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 同时具有部门/团队普通成员关系的人 `fitsPosition(DEPT_HEAD)` 为 false；服务层拒绝晋升部门老总并保持资料与关系不变。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 只负责团队或同时负责部门与团队的人 `fitsPosition(DEPT_HEAD)` 为 false，负责人精确职位要求阻止该晋升。
- Coverage note: 未经过 `UserService.update` 走完整 HTTP 路径；规则在权威组织事实层验证，服务层同类组织事实拒绝由“负责人不匹配时原子拒绝”用例间接覆盖（不是该具体晋升的端到端断言）。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
- Assertion scope: 仅具部门成员关系的人 `fitsPosition(DEPT_HEAD)` 为 true；服务层在组织事实允许时完成职位变更。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 仅部门成员或部门+团队普通成员的人 `fitsPosition(ADMIN)` 为 false，管理员超出普通成员上限。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::positionChangeAllowedWhenOrganizationFits
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 无组织关系的人 `fitsPosition(ADMIN)` 为 true，职位变更按取值校验正常完成。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::samePositionSkipsOrganizationCheck
- Assertion scope: 职位未变化时跳过组织上限检查，普通资料保存不受影响。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::leaderExactPositionChangeRejectedAtomically
- Assertion scope: 拒绝时不自动摘除负责人引用或成员关系。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：已停用的部门/团队关系不参与详情投影与职位上限判定
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 已停用的部门关系与团队关系不出现在归属投影中，也不再限制 `fitsPosition(ADMIN)`；停用关系与停用组织不混入有效归属。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailReturnsActiveAffiliationProjection
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::detailReturnsAffiliationProjectionOverHttp
- Assertion scope: 详情返回真实用户的有效部门/团队归属与团队所属部门标识。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailWithoutAffiliationsReturnsEmptyArrays
- Assertion scope: 无归属时详情返回空数组而不是 null。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 停用关系与停用组织不出现在详情归属投影里。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserDoesNotReadAffiliations
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserIsNotFound
- Assertion scope: 用户不存在先返回 404 且不读取归属，不返回空对象。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
- Assertion scope: 目标存在但当前身份无查看权限时先返回 FORBIDDEN，组织归属事实读取次数为 0。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::profileUpdatesCarryNoAffiliationFields
- Assertion scope: 编辑请求形状无归属字段，归属只能经组织模块维护。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::summaryCarriesNoAffiliationFields
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::listAllStatusOverHttp
- Assertion scope: 摘要 DTO 记录组件不含 departments/teams；HTTP 列表项同样不返回这两个字段。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 负责人事实单独给出，不混入成员归属投影。

### Requirement: 电话号码属于用户基础信息

#### Scenario: 保存带区号的号码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneIsTrimmedAndStoredAsText
- Assertion scope: 电话按文本保存，前导零与区号原样保留。

### Requirement: MBTI 必须属于十六型

#### Scenario: 合法十六型与大小写标准化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::allSixteenMbtiTypesAreAcceptedAndNormalized
- Assertion scope: 十六型全部接受并规范化为全大写。

#### Scenario: 非十六型反例被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidMbtiIsRejectedWithoutWrite
- Assertion scope: 非十六型按字段拒绝且不写入。

#### Scenario: 空值与清空保持既有语义

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankMbtiClearsAndNullPreserves
- Assertion scope: 空串清空，null 或缺省保持原值。

#### Scenario: 绕过前端也由后端拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::invalidMbtiOnCreateIsRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::invalidMbtiOnUpdateIsRejectedWithoutWriteOverHttp
- Assertion scope: 绕过前端直发 HTTP 的非法 MBTI 在建立与更新时都被 400 拒绝且不写入。

### Requirement: 账号由具备管理权限的人员建立并自动生成初始密码

#### Scenario: 建立人员时自动生成初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
- Assertion scope: 初始口令由系统生成并一次性交付，存储里只有散列。

#### Scenario: 录入请求不决定初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createRequestCarriesNoPassword
- Assertion scope: 录入接口不接收密码字段。

#### Scenario: 列表与详情不返回密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 列表与详情读形状均不含口令或散列。

### Requirement: 登录名按原字符区分大小写

#### Scenario: Admin 与 admin 是两个账号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写
- Assertion scope: 真实 MySQL 下 Admin/admin 是两个独立账号，错大小写登录 401。

#### Scenario: 查重与唯一约束区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：唯一索引按大小写敏感，仅大小写不同可并存
  - [X] pandora_server/src/com/pandora/server/tests/DuplicateUsernameMysqlTest.java::真库唯一键冲突：映射为 409 STATE_CONFLICT
- Assertion scope: 唯一索引大小写敏感，精确重复冲突映射为 409。

#### Scenario: 迁移不改写既有登录名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UsernameCaseMigrationMysqlTest.java::真实 MySQL：V19->V22 保留混合大小写登录名，仅 username 列变为 utf8mb4_bin
- Assertion scope: V19→V22 迁移保留混合大小写登录名，仅改 username 列序理为 utf8mb4_bin。

#### Scenario: 账号维度频控区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号维度区分大小写：Admin 的失败不锁 admin
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::成功只清原字符账号桶，不清另一个大小写账号
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::successClearsOnlyExactCaseAccountBucket
- Assertion scope: 账号频控按原字符区分大小写，成功只清精确账号桶。

#### Scenario: 搜索仍不区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写
- Assertion scope: 搜索关键词仍不区分大小写，与账号大小写敏感并存。

### Requirement: 新口令准入采用最小规则

#### Scenario: 长度下限与上限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMinimumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBelowMinimumRejected
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMaximumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordAboveMaximumRejected
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordNormal
- Assertion scope: 长度下限按 UTF-16 码元计数。ASCII 五点样本接受 8、9、40、71、72，越界的 7、73 被拒绝并定位 newPassword。

#### Scenario: 上限按 UTF-8 字节而非字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::maximumCountsUtf8Bytes
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteMaximumBoundary
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordMultibyteOverflowRejected
- Assertion scope: 长度上限按 UTF-8 字节计数。24 个汉字恰好 72 字节，接受；25 个汉字为 75 字节，定位 newPassword。

#### Scenario: 不要求复杂度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/services/PasswordPolicy.java::requireAcceptable（源码人工复核，非自动化断言）：拒绝空白并校验长度，不含字符类别要求
- Assertion scope: 纯小写 8 字符口令与 emoji 口令均被接受，说明没有大写/数字/符号复杂度要求；源码人工复核确认策略只校验非空与长度。

#### Scenario: 纯空白不是有效口令

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::空口令不接受：口令不能写成一个空串
  - [X] pandora_server/src/com/pandora/server/tests/CoreInputPartitionTest.java::passwordBlankRejected
- Assertion scope: 只含空格的 8 个 UTF-16 单元口令被策略拒绝；空串与 null 在仓储入口被拒绝。

#### Scenario: 生成口令满足同一规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::未配置时跳过；配置不完整或口令不合规时启动失败
- Assertion scope: 系统生成的初始口令长度至少 8 个字符且 UTF-8 不超过 72 字节；部署期配置口令过短或超过 72 字节时引导失败。

### Requirement: 密码只以带盐不可逆散列持久化并统一经仓储入口转换

#### Scenario: 持久化的是带盐散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::落库的是带盐散列，不含明文
- Assertion scope: 落库值是带盐散列，不含明文。

#### Scenario: 所有写入路径同一入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::不双重散列：重写一次后仍只有一个散列层
  - [X] pandora_server/src/com/pandora/server/repositories/UserRepository.java::saveWithPassword（源码人工复核，非自动化断言）：仓储入口负责散列转换
- Assertion scope: 重复写入不叠加散列层；统一入口由源码人工复核佐证。
- Coverage note: 未逐路径追踪录入、引导、本人改密与管理员重置四条调用链，只验证仓储入口本身不双重散列。

#### Scenario: 同一密码两次入库不可比

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::同一口令两次入库不可比：盐不同，散列不同
- Assertion scope: 同一口令两次入库盐不同、散列不同。

#### Scenario: 不双重散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::不双重散列：重写一次后仍只有一个散列层
- Assertion scope: 已散列值重写不产生第二层散列。

#### Scenario: 读取不带出散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 列表与详情读形状不携带散列。

#### Scenario: 唯一例外是一次性交付

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetPasswordRevokesTargetSessions
- Assertion scope: 明文口令只在录入与重置的一次性交付响应中出现，存储里始终只有散列；交付记录的 toString 不带出口令，列表/详情读形状也不带口令。
- Coverage note: 未检查日志、指标与 URL 中不出现一次性口令；这些仅由源码复核与审计脱敏测试间接佐证。

### Requirement: 密码校验以存储散列不可逆比对且散列参数可升级

#### Scenario: 校验针对散列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::校验以存储散列比对：正确接受、错误拒绝
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::对不存在的账号做等价比对：结果恒为否，但会真的跑一次散列
- Assertion scope: 校验只针对存储散列；不存在账号恒为否且消耗等价时间。

#### Scenario: 参数可升级

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::低于当前工作因子的旧散列会被标记为需要升级
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::登录成功时按当前参数重散列旧口令
- Assertion scope: 旧参数散列被标记需升级，登录成功时按当前参数重散列。

### Requirement: 用户可修改自己的密码

#### Scenario: 本人改密

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordRevokesAllSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordAcceptsMinimumLengthBoundary
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordAcceptsMaximumUtf8ByteBoundary
- Assertion scope: 核验当前口令后写新散列，旧口令失效并撤销本人全部会话。

#### Scenario: 更改他人密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/ProfileController.java::changePassword（源码人工复核，非自动化断言）：本人改密入口使用当前会话用户，无目标用户参数
- Assertion scope: 本人改密入口使用当前会话用户，不接受目标用户参数；另有受权限约束的管理员密码重置入口。

#### Scenario: 失败不改变有效密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::failedPasswordChangeChangesNothing
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::changeOwnPasswordRejectsAboveMaximumWithoutRevocation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::failedPasswordChangeChangesNothing
- Assertion scope: 当前口令校验失败时口令不变、会话不撤销。

### Requirement: 管理员以独立授权重置他人密码

#### Scenario: 管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetPasswordRevokesTargetSessions
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::repeatedResetInvalidatesPreviousDeliveredPassword
- Assertion scope: 管理员重置使旧口令失效、新口令一次性交付并撤销目标全部会话。连续重置两次时第一次交付的口令失效，第二次有效，记录两次会话撤销。

#### Scenario: 资料编辑不能改密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::readShapesCarryNoPassword
- Assertion scope: 资料编辑请求形状无口令字段；口令变更只经独立入口。

#### Scenario: 非管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminCannotDisableOrResetPassword
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createIsAdministratorOnly
- Assertion scope: 创始人调用重置口令返回 FORBIDDEN，目标旧口令仍可用且没有会话被撤销；录入同样限管理员。

### Requirement: 登录失败对外只呈现统一结果

#### Scenario: 三种输入结果一致

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::账号不存在、口令错误、账号停用：同一 code、状态与文案
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::管理端登录的未知账号、错误密码与停用账号统一 401
- Assertion scope: 未知账号、错误口令、停用账号在同一端点返回同一 code、HTTP 状态与文案。

#### Scenario: 不转述可区分的服务端原话

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::登录失败统一 401；退出后同一凭据 401；停用账号 401
- Assertion scope: 失败响应统一 401 文案，不携带可区分账号存在性的服务端原话。

### Requirement: 登录失败按账号与来源两个维度频控且阈值由部署配置

#### Scenario: 连续失败触发防护

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::accountLockExpires
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::accountThresholdBlocksCorrectCredentials
- Assertion scope: 同一账号连续失败达到阈值后进入防护，正确凭据也被拒。领域测试中第一次失败返回 false、第二次返回 true，锁定后续失败返回 false；认证入口返回 429，并保留账号状态及口令。

#### Scenario: 分发尝试被限制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一来源横扫多个账号达到阈值：来源维度独立生效
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
- Assertion scope: 来源维度跨账号累计，横扫被限制；成功登录不清来源计数。

#### Scenario: 阈值与窗口由部署配置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一来源横扫多个账号达到阈值：来源维度独立生效
  - [X] pandora_server/src/resources/application.yml:136-147（源码人工复核，非自动化断言）：登录防护阈值与窗口来自部署配置项
- Assertion scope: 以不同阈值构造的守卫分别按账号 2 次、来源 2 次触发防护，证明阈值参数实际生效；配置项来源由源码复核。
- Coverage note: 未通过 Spring 配置绑定启动上下文验证 `application.yml` 到守卫参数的注入链，只验证守卫对不同参数值的行为。

### Requirement: 防护的拒绝有明确有效期与恢复上限且不改变账号状态

#### Scenario: 到期自动恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::accountLockExpires
- Assertion scope: 防护到期后自动恢复，无需人工干预。10 秒锁定配置下，第 9999 毫秒剩余 1 毫秒，第 10000 与 10001 毫秒均返回空。

#### Scenario: 重复触发仍受恢复上限约束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::重复触发延长防护但有上限，到点恢复
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::repeatedTriggersHaveRecoveryCap
- Assertion scope: 重复触发延长防护但受恢复上限约束，到点恢复。

#### Scenario: 防护期内的尝试不改变账号状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
- Assertion scope: 防护期间正确凭据也返回 429，但用户仍为 ENABLED、原口令仍可校验；防护状态只存在于守卫自身，不改账号状态。

#### Scenario: 恢复不以明文为代价

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::落库的是带盐散列，不含明文
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一账号连续失败达到阈值后，正确凭据也被拒绝
- Assertion scope: 恢复只清计数；防护前后用户存储仍是带盐散列，原口令校验仍通过，不涉及明文恢复。

### Requirement: 认证事件与防护可观测且日志与指标不含凭据

#### Scenario: 攻击量可观测

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::失败潮的防护计数可观测，指标与日志不含口令和令牌
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryFiltersByHalfOpenTimeRangeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::queryTreatsFromInclusiveAndToExclusive
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::truncationRespectsSourceFilter
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::concurrentOverflowAtSameTimestampReportsTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::overwrittenSampleNewerThanOldestRetainedIsReported
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::droppedSourceTrackingOverflowNeverHidesTruncation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::longSourceIsBoundedAndFilteredByExactValue
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::controlCharactersInSourceAreEscapedInLogsAndFilterable
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsQueryTest.java::concurrentWritesAndQueriesRemainConsistent
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminQueriesAuthMetricsByTimeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminFiltersByStableSourceKey
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::sourceAndSourceKeyAreMutuallyExclusive
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::malformedSourceKeyReturnsFieldValidation
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::emptyBufferReturnsNullOldestAndZeroCounts
- Assertion scope: 连续失败、触发防护、被拒绝与成功可由 `AuthMetrics.snapshot()` 的 ATTEMPT/FAILURE/GUARD_TRIGGERED/REJECTED/SUCCESS 计数看出；HTTP 查询按半开 `[from,to)` 与精确来源过滤并返回有界采样元数据；同毫秒/并发覆盖、时钟回拨和来源范围淘汰时 `truncated` 不漏报；日志 `sourceKey` 是固定长度 SHA-256、可直接筛选且不含原文，`sourceDisplay` 可能截断/转义、不能作为筛选值，`source` 与 `sourceKey` 互斥；写入与查询同时运行的用例保持计数、截断和最终快照一致；空缓冲返回 null `oldestRetainedAt` 与 0 计数。
- Coverage note: 指标是进程内、固定容量的最近样本，不是跨重启/多实例的持久聚合；容量覆盖后查询计数不完整，`truncated` 只表示“可能不完整”，来源范围淘汰后可能保守多报。HTTP 端点复用 `audt:view`，仅 ADMIN 可读；矩阵由 `RolePermissionMysqlTest` 覆盖。

#### Scenario: 指标不含凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::失败潮的防护计数可观测，指标与日志不含口令和令牌
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminQueriesAuthMetricsByTimeAndSource
  - [X] pandora_server/src/com/pandora/server/tests/AuthMetricsApiTest.java::adminFiltersByStableSourceKey
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::oneTimePasswordIsNotLoggedOnCreateOrReset
  - [X] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::snapshotsOmitSecretsAndRawPayload
  - [X] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [X] pandora_server/src/com/pandora/server/tests/CredentialAccessLogTest.java::accessLogOmitsCredentialsButShowsQueryStringProbe
- Assertion scope: 认证日志与 `AuthMetrics.snapshot()` 不含明文口令、错误口令、访问令牌或刷新令牌；建立/重置的一次性口令不出现在日志；测试专用访问日志不含正常请求中的口令、令牌及一次性口令，正常 URL 不携带凭据；认证指标 HTTP 响应白名单不含来源原值、来源键、账号、密码、散列或令牌；审计快照同样不含秘密与原始载荷。
- Coverage note: 测试专用 Tomcat access log 检查正常认证请求的请求行、口令与令牌；测试需要隔离 MySQL，生产默认未启用 access log。查询字符串会被记录，本测试不证明主动将凭据放入 URL 时会被脱敏。一次性交付值已补日志断言；认证指标查询路径本身不接收该值，不存在可再断言的指标输入路径。认证指标查询路径不接收凭据，除响应白名单和日志脱敏外没有可有意义新增的凭据断言；`adminFiltersByStableSourceKey` 已补“稳定键与原文均不回显”。来源/账号控制字符转义由 `AuthMetricsQueryTest::controlCharactersInSourceAreEscapedInLogsAndFilterable` 覆盖，属于日志注入防护而非凭据泄露断言。

### Requirement: 会话凭据退出后在服务端撤销且员工端长期保持

#### Scenario: 撤销后复用被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeNormal
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeAllNormal
- Assertion scope: 服务端撤销后同一凭据复用被拒；解析只接受未过期未撤销的 Bearer。

#### Scenario: 重复退出不恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::logoutRevokesAndRepeatedLogoutDoesNotRestore
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::revokeRepeated
- Assertion scope: 重复退出幂等，已撤销凭据不会恢复。

#### Scenario: 过期访问凭据被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::过期凭据按未认证处理
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveOneMillisecondBeforeExpiry
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveExactlyAtExpiry
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::resolveMalformedHeader
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::expiredSessionIsRejected
- Assertion scope: 过期凭据按未认证处理；解析器拒绝过期令牌。60 秒会话的到期前 1 毫秒仍可解析，到期时及之后均返回空；仓储唯一会话仍未撤销。

### Requirement: 员工端长期刷新凭据保持登录且不削弱撤销

#### Scenario: 员工端长期关闭后刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::refreshAfterExpiryIssuesNewAccessAndKeepsRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::refreshAfterAccessExpiryRotatesAccess
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshNormal
  - [X] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::normalRefreshPersistsFamilyAcrossTransactions
- Assertion scope: 访问凭据过期后使用刷新凭据换取新访问凭据；刷新凭据本身保持同值，新访问记录写入摘要，旧访问凭据仍过期；真实 MySQL 下通过 `refresh_digest` 查找锚点并完成刷新。
- Coverage note: 单元用例使用进程内刷新索引构造器；`AuthSessionRefreshMysqlTest` 覆盖生产仓储构造器与真实事务路径，但未覆盖进程重启后的会话恢复。

#### Scenario: 刷新不复活旧访问凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::refreshAfterExpiryIssuesNewAccessAndKeepsRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::refreshAfterAccessExpiryRotatesAccess
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::refreshUsesDatabaseRefreshIndexAndRevokesFamily
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshAfterAccessExpiry
  - [X] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::expiredAccessStillRefreshesAtBoundary
- Assertion scope: 刷新只新增访问记录，不改写旧访问记录；旧访问凭据刷新后仍不可用，刷新凭据也不能当访问凭据使用。MySQL 中旧访问恰好到期，刷新后旧行到期时间保持，新访问到期时间为当前加 60 秒。

#### Scenario: 管理端没有刷新能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::adminSessionHasNoRefreshCredential
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:81-85（源码人工复核，非自动化断言）：刷新入口仅调用服务层，不按通道另行放行
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::issueWithOneSecondAccessTtl
- Assertion scope: 管理端签发结果没有刷新凭据；拿管理端访问凭据调用刷新同样返回 401/UNAUTHENTICATED。访问有效期设为 1 秒时，ADMIN 签发结果仍没有刷新凭据，用户与通道正确且记录增加一条。

#### Scenario: 撤销后刷新被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::revokedFamilyCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::logoutRejectsRefreshFamily
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::disabledUserRefreshIsRejectedAndRevokesAccess
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::revokeAllOfUsesDatabaseAndRejectsRefresh
  - [X] pandora_server/src/com/pandora/server/tests/SessionBoundaryContractTest.java::refreshRevokedFamily
  - [X] pandora_server/src/com/pandora/server/tests/RefreshTransactionMysqlTest.java::disabledRefreshRevokesFamilyPersistently
- Assertion scope: 退出撤销整族、`revokeAllOf` 或停用账号后，刷新凭据返回空/401；真实 MySQL 的 `revokeAllOf` 同样使刷新被拒；访问凭据同时不可用，重复刷新仍被拒。撤销会话族后拒绝刷新且记录不增加；停用账号的刷新请求返回 401，撤销在事务外可见且其他用户会话仍有效。

#### Scenario: 并发撤销与同毫秒并列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::revokeDuringRefreshDoesNotIssueUsableCredential
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:205-270（源码人工复核，非自动化断言）：READ_COMMITTED 预检、签发后复查与并发撤销的补偿处理
- Assertion scope: 在刷新签发写入被阻塞期间执行撤销，刷新返回空并撤回刚签发的访问记录；不会把撤销后的长期会话交给客户端。
- Coverage note: 未真实构造“同毫秒并列”的两次事务排序，也未在真实 MySQL 上强制并发竞争；确定性单元用例只覆盖撤销发生在刷新保存期间的补偿路径。

#### Scenario: 历史会话不能刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-23（源码人工复核，非自动化断言）：存量会话 refresh_digest 为空，不迁移、不补发刷新凭据
- Assertion scope: 无 `refresh_digest` 的 FIELD 会话在到期前仍可按访问凭据解析，但不能刷新；真实 MySQL 下同样返回空。

#### Scenario: 升级时仍有效的旧会话

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionRefreshMysqlTest.java::adminAndLegacySessionsCannotRefresh
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-23（源码人工复核，非自动化断言）：升级不撤销仍有效的旧会话，只在原到期时刻自然失效
- Assertion scope: 改造前的旧会话仍按原到期时刻可用，不被迁移撤销；到期后按未认证处理，且没有补发刷新凭据。

### Requirement: 凭据形式由实现选择但受本规格合同约束

#### Scenario: 更换令牌机制不改变合同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::签发只存摘要；toString 不输出令牌
- Assertion scope: 签发只存摘要、令牌不进日志/toString 是与实现无关的合同；更换机制时合同用例仍适用。

#### Scenario: 不引入外部通道

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:1-90（源码人工复核，非自动化断言）：凭据只经本服务 HTTP 端点交换，无外部投递通道
- Assertion scope: 凭据不经短信/邮件等外部通道（人工复核）；合同由端点清单佐证。

### Requirement: 首次登录与后续登录使用同一权限来源

#### Scenario: 员工首次登录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
  - [X] `pandora_server/src/com/pandora/server/tests/GoalFirstLoginAuthorizationTest.java::firstEmployeeLoginStillCannotEditEvenWithForgedRoleHeader`
- Assertion scope: 首次登录签发会话并返回身份字段，权限来自服务端矩阵；员工首次登录后携带真实会话及伪造管理员请求头修改目标，返回 403 FORBIDDEN，目标仓储未被访问。
- Coverage note: 用户、权限矩阵和目标仓储使用测试替身；测试使用生产会话、认证、权限和目标服务。

#### Scenario: 伪造客户端职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::管理员登录通道不能拿员工端令牌冒充
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] `pandora_server/src/com/pandora/server/tests/GoalMysqlTest.java::httpUsesTrustedIdentityAndRejectsInvalidRequestsWithoutMutation`
- Assertion scope: 客户端声明的职位不参与授权判定；伪造/缺失凭据一律 401；用户职位变为员工后，请求携带伪造管理员头仍返回 403，原目标保持不变，读取仍成功。
- Coverage note: 集成测试的认证身份由测试身份提供器生成；权限按变更后的用户事实判定。

### Requirement: 首次登录不设授权引导或强制改密

#### Scenario: 初始密码可直接首次登录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminCreatesUserWithGeneratedPassword
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 初始口令按原样可完成首次登录，无强制改密拦截。

#### Scenario: 首次登录仍按矩阵授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 首次登录会话与后续会话使用同一矩阵授权，无新手放宽。

#### Scenario: 登录响应无强制阻塞标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
- Assertion scope: 登录与 me 响应不包含 `mustChangePassword` 分支字段（data 与 data.user 均显式负断言），也没有密码散列字段。

### Requirement: 首个管理员沿用部署期授权初始化

#### Scenario: 部署期建立首个管理员

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::空库且配置完整：建立管理员，库中只有散列
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::首个管理员保留配置中的原字符大小写
- Assertion scope: 空库且配置完整时按配置建立管理员，保留原字符大小写，存储只有散列。

#### Scenario: 可选配置不是本轮必须功能

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::已有任何用户时不再引导，避免重启覆盖既有账号
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::未配置时跳过；配置不完整或口令不合规时启动失败
- Assertion scope: 未配置或已有用户时引导器跳过；登录期建号入口不存在（见下一场景）。

#### Scenario: 不存在登录期建号入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:1-90（源码人工复核，非自动化断言）：无注册/自助建号端点
- Assertion scope: 登录期无建号入口由人工复核佐证。

### Requirement: 在岗人员计数排除已离职用户

#### Scenario: 全公司范围计数不按组织过滤

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountHttpTest.java::在职员工：读取全公司 ENABLED 计数，DISABLED 不计入
- Assertion scope: 五职位读取同一全公司 ENABLED 计数，不按组织过滤。

#### Scenario: 离职后不计入在岗人数

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::activeCountExcludesDisabled
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属
- Assertion scope: DISABLED 不计入在岗人数，不读组织归属。

#### Scenario: 空集合与查询失败不同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::真空人员集合返回 0
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::计数查询失败向外传播，不伪装成 0
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::emptyCompanyReturnsZero
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::countFailurePropagatesInsteadOfZero
- Assertion scope: 空集合返回 0；查询失败向外传播，不伪装成 0。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::duplicateUsernameIsConflict
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::positionChangeRejectedOverHttp
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::invalidPositionIsValidationFailure
- Assertion scope: 重复登录名映射 409、组织上限映射 400 指名 position、取值非法 400 指名字段，错误码稳定。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetMissingUserDeliversNothing
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::failedPasswordChangeChangesNothing
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::resetMissingUserDeliversNothing
- Assertion scope: 目标不存在时重置返回 NOT_FOUND，没有交付响应、没有新口令写入且不撤销会话；本人改密失败同样保持旧口令。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::missingUserIsNotFound
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::detailRequiresViewPermissionBeforeAffiliationRead
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::updateOthersIsForbiddenForNonAdmin
- Assertion scope: 目标不存在映射 NOT_FOUND，存在但无查看权限映射 FORBIDDEN，非管理员改他人资料映射 FORBIDDEN，三者不互相冒充。

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable`
  - [X] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::credentialFailuresAreIndistinguishable`
- Assertion scope: 登录端点对未知账号返回与失败一致的 401，无账号存在性差异；服务层不存在账号、错误口令与停用账号均返回统一认证失败，管理端 HTTP 响应不返回用户资料或准入标记。
- Coverage note: 测试覆盖登录接口，其他公开入口是否存在账号枚举仍需单独核查。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::credentialFailuresAreIndistinguishable`
  - [X] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::invalidOrDisabledCredentialsNeverReadPosition`
  - [X] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable`
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
- Assertion scope: 凭据校验先于防护/准入规则执行，失败计数在凭据校验之后累计；管理端未知账号、错误凭据和停用账号均返回 UNAUTHENTICATED，HTTP 不包含用户数据或准入标记；错误口令和停用路径不读取用户职位。
- Coverage note: 登录规则的内部访问未单独探测。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::有效凭据不因职位而拒绝；职位变化后管理端会话仍有效
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::职位变化不使管理端会话失效，资源仍按当前职位判定
  - [X] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::employeeCanLoginToAdminConsole`
  - [X] `pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::employeeAdminLoginIsGrantedWithoutPositionGate`
- Assertion scope: 有效凭据登录不设职位门槛；职位变化不失效既有会话；员工凭有效凭据获得管理端会话与准入，后续 me 返回员工职位。

### Requirement: 防护不改变职位、权限矩阵与登录规则

#### Scenario: 矩阵与职位集合不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [X] `pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java::employeeHierarchyDegeneratesToSelfForEveryRelationship`
- Assertion scope: `PermissionEvaluatorTest` 验证用户层级判定对员工在所有关系下退化为本人；`LoginAttemptGuardTest` 只验证失败计数与防护状态，不读取或改写矩阵。
- Coverage note: 未在“防护开启前后”对同一矩阵调用做 A/B 对照；该测试只证明矩阵判定本身，`LoginAttemptGuardTest` 也不触碰矩阵。

#### Scenario: 防护不分职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号维度区分大小写：Admin 的失败不锁 admin
  - [X] `pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::failedLoginThresholdAppliesToAdministratorsAndEmployees`
- Assertion scope: 防护桶只按账号与来源，不分职位（人工复核）；管理员和员工连续两次认证失败后，正确凭据均返回 429 RATE_LIMITED；五个职位一致生效的参数化断言仍缺失。
- Coverage note: 现有用例只覆盖管理员与员工两个职位，未对五个职位做参数化断言。

### Requirement: 姓名与身份证号仅管理员可改

#### Scenario: 非管理员改自己的姓名被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员在管理端更新接口改自己的姓名返回 FORBIDDEN，姓名保持原值；该用例与身份证权限共用同一字段权限入口。

#### Scenario: 非管理员清空身份证号被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员提交空串清空身份证号返回 FORBIDDEN，身份证号保持原值，且拒绝先于唯一性检查。

#### Scenario: 原值回填不算改动

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 非管理员回填与现值相同的身份证号并同时修改电话时请求成功，电话写入，身份证号保持原值。

#### Scenario: 管理员可改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 管理员更新入口接受姓名与身份证号并写入规范化后的值（姓名按代码点校验，末位小写 x 规范为 X）。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 形状校验按规则接受末位小写 x（合法形状集合内）。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 长度或字符非法按字段拒绝且不留半写。

#### Scenario: 邮箱形状非法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
- Assertion scope: 非法邮箱形状按字段拒绝。

#### Scenario: 生日越界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 证件出生日期不得晚于业务当天；合法证件按业务时区推导生日。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardBirthdayTodayUsesBusinessZone
- Assertion scope: 容器时区为 UTC 时仍按业务时区判定「今天」。

#### Scenario: 身份证号已被占用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 管理员录入和更新为已被占用的身份证号都返回 STATE_CONFLICT，且不写入目标字段；非管理员路径先在字段权限处拒绝，不泄露号码是否已登记。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserIdCardMysqlTest.java::真库：多个 NULL 身份证号可并存，非 NULL 重复触发唯一约束
- Assertion scope: 真实 MySQL 唯一索引下两名用户的身份证号都为 NULL 时可并存；同一非 NULL 号码再次写入触发唯一约束异常。

### Requirement: 新字段的留空语义

#### Scenario: 空串清除文本字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::blankTextClearsAndSelfUpdateKeepsBirthday
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminBlankTextClearsAndNullBirthdayPreserves
- Assertion scope: 本人与管理员入口的邮箱、电话、MBTI 空串都清空，生日不受空串影响。

#### Scenario: 缺省保持原值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::adminBlankTextClearsAndNullBirthdayPreserves
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
- Assertion scope: 省略 birthday 且证件不变时保留历史生日；显式 birthday 键包含 null 时整单拒绝。

#### Scenario: 不因空串清空生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::blankBirthdayIsRejected
- Assertion scope: 生日空串被拒绝而非读成 null 清除。

### Requirement: 员工姓名按字符集与码点长度校验

#### Scenario: 姓名五点边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。

#### Scenario: 姓名空值与非法字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。

#### Scenario: 只允许汉字与间隔号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::createAndUpdateAcceptFiveRepresentativeNameLengths
- Assertion scope: 创建及更新验证 1、2、16、31、32 个汉字；只允许汉字与 ·，拉丁字母、空格、连字符、撇号、数字、emoji 与控制字符拒绝，原姓名保持。



#### Scenario: 存量姓名未改写时不阻断其他字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyNameDoesNotBlockUnrelatedUpdates
- Assertion scope: 历史姓名（如 `Anne-Marie`）在未改写时只改手机号与邮箱可成功，原姓名保持；把姓名改成另一个不符合规则的值仍按 realName 返回 400，整单不写入。

### Requirement: 身份证必填、真实出生日期与校验位

#### Scenario: 合法证件推导生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 缺省、空白与历史数据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 非法证件与重复证件

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

#### Scenario: 身份修改权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::identityAndEmailValidation
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::legacyMissingOrInvalidIdCardDoesNotLockProfileUpdates
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nonAdminIdentityChangeForbidsBeforeUniquenessCheck
- Assertion scope: 覆盖必填、形状、真实日期、上下限、校验位、X 归一、重复冲突、非管理员拒绝、换证推导及历史非身份资料更新。

### Requirement: 生日只读且仅由身份证推导

#### Scenario: 独立生日写入被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

#### Scenario: 换证同步生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnCreateOrUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::birthdayOnSelfUpdateIsRejected
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::independentBirthdayIsRejectedWithoutChangingUser
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::idCardRequiredDateAndChecksumRules
- Assertion scope: 生日独立写入含 null 均拒绝且整单不写；合法新证件推导生日，改证同步，缺省保留历史资料。

### Requirement: 手机号统一为可空中国大陆 11 位

#### Scenario: 合法手机号与空清除

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。

#### Scenario: 非法手机号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::phoneBoundaryAtAllWriteEntries
- Assertion scope: 创建/管理员更新/本人更新共用手机号校验；合法号码、非法分区与空清除断言按实际入口覆盖，拒绝时不留半写。

### Requirement: 用户详情提供真实日历工龄

#### Scenario: 日历年月日与业务时区

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmploymentDurationTest.java::calendarDuration
- Assertion scope: 断言闰年、月末、跨年、业务时区、同日及未来/缺失起点，原天数不变

#### Scenario: 只读并实时派生

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmploymentDurationTest.java::detailContract
- Assertion scope: 断言详情随后端日期变化、更新返回派生值；未知写字段拒绝且不写资料；实体无工龄列
