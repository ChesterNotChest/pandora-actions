# backend--user 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 不泄露账号存在性且凭据失败先于准入 | 无枚举入口 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 不泄露账号存在性且凭据失败先于准入 | 凭据失败先于任何登录规则 | 已覆盖 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 不泄露账号存在性且凭据失败先于准入 | 有效凭据不因职位被额外拒绝 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 防护不改变职位、权限矩阵与登录规则 | 矩阵与职位集合不变 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 防护不改变职位、权限矩阵与登录规则 | 防护不分职位 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::accountThresholdBlocksCorrectCredentials | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 首次登录与后续登录使用同一权限来源 | 员工首次登录 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 首次登录与后续登录使用同一权限来源 | 伪造客户端职位 | 已覆盖 | [AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::missingOrForgedCredentialsAreUnauthenticated | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 请求体未知字段被拒绝 | 自助更新携带身份字段 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::unknownFieldsOnSelfUpdateAreRejected<br>[UserControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/UserControllerTest.java)::unknownFieldsOnUserRequestsAreRejectedOverHttp | 用户 DTO 与 HTTP 都整单 400；HTTP 使用生产 JacksonJsonHttpMessageConverter + 本模块。 |
| 请求体未知字段被拒绝 | 管理端更新携带已删除的年龄 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::legacyAgeIsRejected<br>[UserControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/UserControllerTest.java)::unknownFieldsOnUserRequestsAreRejectedOverHttp | 新增/更新 DTO 与 HTTP 更新都拒绝 age，且不写入。 |
| 请求体未知字段被拒绝 | 拼错的字段名 | 部分覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::unknownFieldsOnSelfUpdateAreRejected | 未知字段处理器按属性名统一拒绝；未单独构造 birthday/birthDay 的 HTTP 用例。 |
| 请求体未知字段被拒绝 | 非用户请求保持兼容 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::nonUserRequestsKeepUnknownFieldCompatibility | AuthDtos.LoginRequest 多传字段仍成功，证明严格性未全局扩大。 |
| 生日字段边界 | 生日空串 | 已覆盖 | [UserRequestJsonContractTest.java](../../../pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java)::blankBirthdayIsRejected | 三个用户写入形状都拒绝空串/纯空白；HTTP 由同一 converter 承接。 |
| 生日字段边界 | 生日不得在 JSON 读取时被改写 | 待复核 | — | 本轮未重跑 UserServiceTest/HTTP 非法日期用例；现有日期校验未在本次定向命令内。 |

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:26 +08:00（Asia/Shanghai）。
- 版本：`fix/rebuild-better-front-user` 工作树；后端修复 `1f18792`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`4A17A60DB96F67ABB2C81D4C5B081F7DAD9440D851A43E14710EA617B92904BF`。
- 命令与环境：`.\mvnw.cmd -B -ntp '-Dtest=UserRequestJsonContractTest,UserControllerTest' test`；Windows 10，JDK 21（release 17），standalone MockMvc。
- 结果：14 通过、0 失败、0 跳过（UserControllerTest 9，UserRequestJsonContractTest 5）。
- 限制：未跑真实 MySQL、独立测试库或全量后端；HTTP 用例是 standalone MockMvc，不是完整 Spring 上下文。

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`6e91d7dba74c680fb0169a5c56387a3f600ef9d3cbc92be222ec5f49b4661a06`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

## 头像映射（add-user-avatars，2026-11-07）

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

### Requirement: 用户记录职位联系信息与个人信息

#### Scenario: 用户的字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::资料读取形状里没有口令：列表与详情都不带
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 详情：返回有效部门/团队归属与团队所属部门标识
- Assertion scope: 详情及列表 DTO 不含口令字段；HTTP 详情返回有效部门和团队归属。
- Coverage note: 所列检查未完整断言详情返回姓名、身份证号、邮箱、生日、职位、电话、MBTI、在岗状态且不含年龄。

#### Scenario: 归属通过关系表表达

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：返回真实用户的有效部门/团队归属只读投影
- Assertion scope: 用户记录本身不存组织归属，详情只投影关系表里的有效成员归属，负责人事实单独给出。

#### Scenario: 未登记身份信息

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::MBTI：建立时空白按未填写保存
  - [ ] 覆盖缺口：身份证号、邮箱、电话在「建立时未登记即保存为空」的专测不存在；留空语义只在更新入口有空串清空用例。
- Assertion scope: 建立时空白 MBTI 按未填写保存；身份证/邮箱/电话未登记初始值的建立入口断言缺失。

### Requirement: 用户基础字段边界

#### Scenario: 姓名 64/65 字符边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::nameBoundaryUsesCodePointsAtAllWriteEntries
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::unknownFieldsOnSelfUpdateAreRejected
- Assertion scope: 创建与管理员更新时，姓名 trim 后按 Unicode 代码点计数，64 可入、65 拒绝；本人资料更新不接受姓名字段。

#### Scenario: 电话 32/33 字符与控制字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::电话边界：trim 后 32 可入、33/控制字符拒绝，两更新入口不留半写
- Assertion scope: trim 后 32 可入、33 与控制字符按字段拒绝，两更新入口均不留半写。

#### Scenario: 邮箱长度与地址形状边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 合法邮箱与身份证写入成功；非法形状按字段拒绝且不留半写。

#### Scenario: 非法更新不留半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::电话边界：trim 后 32 可入、33/控制字符拒绝，两更新入口不留半写
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 非法字段被拒时同一请求内的其他字段也不写入，两个更新入口一致。

### Requirement: 生日字段边界

#### Scenario: 生日不得在 JSON 读取时被改写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::生日空串/空白：被拒绝，不读成 null
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::生日缺省或 null：保持原值；合法日期照常解析
- Assertion scope: 空串/空白被拒绝而非读成 null；缺省或 null 保持原值；合法日期照常解析。

#### Scenario: 生日空串

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::生日空串/空白：被拒绝，不读成 null
- Assertion scope: 空串与空白都拒绝，不静默转成 null 清除原生日。

### Requirement: 请求体未知字段被拒绝

#### Scenario: 自助更新携带身份字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::本人资料请求携带身份/职位/生日字段：整单拒绝，不静默丢弃
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::本人资料请求单独携带生日：作为未知字段拒绝
- Assertion scope: 本人更新请求携带 realName/idCard/position/birthday 都整单拒绝，不静默丢弃。

#### Scenario: 管理端更新携带已删除的年龄

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::请求携带已删除的 age：新增与更新都拒绝
- Assertion scope: 新增与更新请求携带 age 都整单拒绝。

#### Scenario: 拼错的字段名

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 用户请求携带形状外字段：整单 400 且不写入
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::非用户请求仍忽略未知字段：严格性没有扩大到全局
- Assertion scope: 用户请求携带形状外字段整单 400 且不写入；严格性只作用于用户请求，其他请求保持未知字段兼容。

### Requirement: 本人资料更新仅写三个字段

#### Scenario: 本人更新三个字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人资料更新：电话/MBTI空串清空，生日不随本人请求改变
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 资料更新：电话/MBTI空串清空，生日省略保留
- Assertion scope: 本人更新只接受电话、邮箱、MBTI 三个可写项，空串清空、缺省保持，生日不随本人请求改变。

#### Scenario: 本人资料提交不改变身份或职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人改资料：可改字段里没有职位
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::本人资料请求携带身份/职位/生日字段：整单拒绝，不静默丢弃
- Assertion scope: 本人更新请求形状无职位字段，携带身份/职位/生日字段整单拒绝。

#### Scenario: 管理员本人资料入口同样受限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员资料更新：电话/MBTI空串清空，生日 null 保留
  - [ ] 覆盖缺口：「管理员经本人资料入口编辑自己仍只有三个可写项」没有以管理员身份走本人入口的专测；管理员更新入口的形状约束有上述用例。
- Assertion scope: 管理员更新入口同样空串清空、生日 null 保留；本人入口的管理员身份专测缺失。

### Requirement: 用户详情返回在职天数派生字段

#### Scenario: 按创建时间派生

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::在职天数派生：按业务日历日差，同日为 0，未来创建不为负
- Assertion scope: 按东八区业务日历自然日差派生，同日 0 天、未来创建不为负、缺失为 null。

#### Scenario: 只读派生不落库

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情返回在职天数派生字段：新建账号同日为 0
  - [X] pandora_server/src/com/pandora/server/schema/User.java（源码人工复核，非自动化断言）：实体没有 employmentDays 字段
- Assertion scope: 详情实时返回派生值且不落库；实体无对应列由源码人工复核佐证。

### Requirement: 本人资料更新不改变归属与密码

#### Scenario: 本人资料更新不改变归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情/资料更新：请求形状没有归属字段，更新不改变归属
- Assertion scope: 本人与管理员更新请求形状均无归属字段，更新不改变部门/团队归属。

#### Scenario: 本人资料更新不改变密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::本人资料请求携带身份/职位/生日字段：整单拒绝，不静默丢弃
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::资料读取形状里没有口令：列表与详情都不带
- Assertion scope: 本人更新请求形状不含口令字段，携带口令类字段按未知字段整单拒绝；读形状不带散列。

### Requirement: 职位集合与分层

#### Scenario: 职位取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位取值非法：指名字段且不保存
- Assertion scope: 集合外的职位取值按字段拒绝且不保存，证明取值闭合。

#### Scenario: 层级比较

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
  - [ ] 覆盖缺口：职位枚举的层级比较本身没有直接单元用例，只经由组织上限与负责人匹配用例间接体现。
- Assertion scope: 经组织上限与精确匹配用例间接体现层级序；比较器本身的直测缺失。

#### Scenario: 管理员与创始人仍是两个取值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::空库且配置完整：建立管理员，库中只有散列
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位取值非法：指名字段且不保存
- Assertion scope: 创始人以独立职位建立且非法职位被拒；两取值在枚举中并存由源码人工复核佐证。

### Requirement: 人员新增与离职仅限管理员

#### Scenario: 管理员新增或办理离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::离职：置 DISABLED 且记录保留
- Assertion scope: 管理员可新增人员并办理离职，离职置 DISABLED 且记录保留。

#### Scenario: 非管理员新增或办理离职

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::录入限管理员：创始人也不能录入
  - [ ] 覆盖缺口：非管理员办理离职的权限拒绝没有独立用例；离职与新增共用管理员入口（源码人工复核 UserController）。
- Assertion scope: 非管理员（含创始人）不能录入；离职入口同属管理员（人工复核），非管理员离职的专测缺失。

#### Scenario: 删除即离职且无 DELETE

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::离职：置 DISABLED 且记录保留
  - [X] pandora_server/src/com/pandora/server/controller/UserController.java:1-80（源码人工复核，非自动化断言）：无 DELETE 人员映射
- Assertion scope: 人员移除表达为离职（DISABLED），记录保留；HTTP 层无 DELETE 端点由人工复核。

### Requirement: 完整的人员生命周期

#### Scenario: 覆盖完整生命周期

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
- Assertion scope: MySQL 真库用例从真实会话建立、业务流使用到改密/退出后撤销串起主链路；创建→改密→离职的完整状态迁移无单一用例逐段断言。

#### Scenario: 离职不删除记录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::离职：置 DISABLED 且记录保留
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
- Assertion scope: 对不存在用户加锁不创建任何记录。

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
  - [ ] 覆盖缺口：「历史已停用关系不被重复改写」没有独立断言，只在重复清理用例中间接体现。
- Assertion scope: 有效部门/团队关系被失效；历史停用行的处理只有间接证据。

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
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::重复离职：每次都再次清理遗留组织引用，不因已 DISABLED 跳过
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
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::变更他人资料：矩阵里 user 的 edit 对自己以外不放行
- Assertion scope: 非管理员对他人资料更新被 FORBIDDEN 拒绝。

#### Scenario: 查看他人资料

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::查看他人资料：矩阵里 user 的 view 完全放行，任一职位都可查看
- Assertion scope: 任意职位都可查看他人资料详情。

#### Scenario: 个人信息变更不覆盖归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情/资料更新：请求形状没有归属字段，更新不改变归属
- Assertion scope: 资料更新请求形状无归属字段，部门/团队归属不受影响。

### Requirement: 人员列表支持内容关键词搜索

#### Scenario: 姓名、登录名、电话分别命中

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：姓名/登录名/电话分别命中，多字段命中按 userId 去重
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 内存假仓储与真实 SQLite SQL 都按三字段 OR 命中。

#### Scenario: 同一人员多字段命中只返回一次

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：姓名/登录名/电话分别命中，多字段命中按 userId 去重
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词在姓名/登录名/电话间 OR，大小写与空白归一，多字段命中只一条
- Assertion scope: 多字段同时命中同一人员只返回一条，total 不重复计数。

#### Scenario: 关键词与状态和权限 AND

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：关键词与状态/逻辑删除 AND，离职默认不命中
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：关键词与状态/逻辑删除 AND；无权限先拒绝
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：无查看权限时先拒绝，不执行内容查询
- Assertion scope: 关键词与状态、逻辑删除在同一谓词内 AND；无查看权限先拒绝且不执行内容查询。

#### Scenario: 分页和 total 使用同一最终集合

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：分页不重不漏，total 等于最终去重集合
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：分页不重不漏，total 与最终去重集合一致
- Assertion scope: 分页取自同一去重集合，total 与最终集合一致，不重不漏。

#### Scenario: 空关键词不限制内容

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：空白关键词不限制内容，状态仍生效
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：空关键词不限制内容，状态仍生效
- Assertion scope: 空白关键词不产生内容过滤，状态过滤仍生效。

#### Scenario: 特殊字符按字面匹配

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：%/_/! 按字面匹配，不展开为通配符
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：%/ /! 按字面匹配，不展开为通配符
- Assertion scope: LIKE 通配字符按字面匹配，不展开。

#### Scenario: 不搜索密码、散列、认证信息与职位枚举

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：密码散列与职位枚举不参与内容匹配
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：密码散列、认证信息与职位枚举不参与搜索
- Assertion scope: 口令散列、认证信息与职位枚举不出现在搜索谓词里。

### Requirement: 人员列表状态 ALL 使用统一查询

#### Scenario: 缺省仍只看在岗

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::列表默认只看在岗，显式指定后可看到离职者
- Assertion scope: 不传 status 时默认只返回 ENABLED。

#### Scenario: ALL 一次查询包含两种状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserSearchSqliteTest.java::真实 SQL：status=ALL 一次查询包含两种状态，统一排序与 total
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 列表：status=ALL 一次结果包含在岗与离职
- Assertion scope: status=ALL 用一次统一查询返回两种状态，排序与 total 同源。

#### Scenario: 非法状态被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：非法状态 400 且不执行内容查询
- Assertion scope: 非法 status 返回 400 且不执行内容查询。

### Requirement: 职位变更仅管理员且独立于 user.edit

#### Scenario: 非管理员持有普通编辑权也不能改职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：矩阵显式 mng:edit:user，非管理员仍不能改职位；不变职位可保存普通资料
- Assertion scope: 显式 mng:edit:user 也不放行职位变更；职位不变时普通资料仍可保存。

#### Scenario: 职位不变的普通资料保存不受影响

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：矩阵显式 mng:edit:user，非管理员仍不能改职位；不变职位可保存普通资料
- Assertion scope: 同一请求职位未变化时按普通资料保存成功。

#### Scenario: 管理员改职位仍受既有校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：管理员可改他人，非管理员改自己的职位被拦
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位取值非法：指名字段且不保存
- Assertion scope: 管理员可改他人职位，仍受取值校验与组织上限校验约束。

#### Scenario: 职位变更失败不留下半写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：已有团队归属时晋升部门老总 400，资料与关系均不变
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：现任负责人精确职位不兼容时原子拒绝，不自动摘除
- Assertion scope: 组织上限与负责人不兼容两类拒绝都原子完成，资料与关系不变。

### Requirement: 负责人职位精确匹配且可空

#### Scenario: 部门负责人改团队长被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：现任负责人精确职位不兼容时原子拒绝，不自动摘除
- Assertion scope: 现任部门负责人改任团队长因职位不匹配被原子拒绝。

#### Scenario: 团队负责人改员工被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：现任负责人精确职位不兼容时原子拒绝，不自动摘除
- Assertion scope: 现任负责人改任不匹配职位被拒，且不自动摘除负责人引用。

#### Scenario: 负责人精确职位允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：组织上限允许时完成变更
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 职位与组织要求精确匹配时变更允许；负责人匹配按精确职位而非层级。

#### Scenario: 负责人可空且可负责多个组织

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：普通成员上限不变，负责人必须精确匹配且可空/可负责多个组织
- Assertion scope: 负责人可为空，同一用户可负责多个组织。

### Requirement: 职位变更不得使既有组织关系超过层级上限

#### Scenario: 团队成员晋升部门老总被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：已有团队归属时晋升部门老总 400，资料与关系均不变
- Assertion scope: 团队成员晋升部门老总超过成员上限被 400 拒绝，零写入。

#### Scenario: 团队负责人晋升部门老总被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：现任负责人精确职位不兼容时原子拒绝，不自动摘除
- Assertion scope: 团队负责人晋升部门老总因负责人职位不匹配被拒；上限维度由团队成员用例覆盖。

#### Scenario: 普通部门成员晋升部门老总允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：组织上限允许时完成变更
- Assertion scope: 部门成员职位上限是部门老总，晋升不超限时允许。

#### Scenario: 部门成员晋升管理员被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：已有团队归属时晋升部门老总 400，资料与关系均不变
  - [ ] 覆盖缺口：部门成员晋升 stp（管理员）的专属用例不存在；上限逻辑经由部门老总反例覆盖。
- Assertion scope: 部门成员晋升部门老总被拒；晋升管理员的独立断言缺失。

#### Scenario: 无组织归属的职位变更允许

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：组织上限允许时完成变更
- Assertion scope: 无组织归属时职位变更不做组织上限检查，按取值校验正常完成。

#### Scenario: 相同职位不触发兼容性检查

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：职位未变化时不触发组织上限检查
- Assertion scope: 职位未变化时跳过组织上限检查，普通资料保存不受影响。

#### Scenario: 拒绝不自动清理关系

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位变更：现任负责人精确职位不兼容时原子拒绝，不自动摘除
- Assertion scope: 拒绝时不自动摘除负责人引用或成员关系。

#### Scenario: 失效关系不参与判定

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
  - [ ] 覆盖缺口：「已停用关系不参与职位变更上限判定」没有直接用例，只有归属投影只认有效关系的证据。
- Assertion scope: 投影只认有效关系；上限判定忽略失效关系的直接断言缺失。

### Requirement: 用户详情返回有效部门与团队归属

#### Scenario: 返回真实有效归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：返回真实用户的有效部门/团队归属只读投影
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 详情：返回有效部门/团队归属与团队所属部门标识
- Assertion scope: 详情返回真实用户的有效部门/团队归属与团队所属部门标识。

#### Scenario: 不存在归属返回空数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：无归属返回空数组而不是 null
- Assertion scope: 无归属时详情返回空数组而不是 null。

#### Scenario: 失效关系与失效组织不返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 停用关系与停用组织不出现在详情归属投影里。

#### Scenario: 用户不存在先返回 404

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：用户不存在时先 404，不读取归属
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：目标不存在返回 NOT_FOUND，不返回空对象
- Assertion scope: 用户不存在先返回 404 且不读取归属，不返回空对象。

#### Scenario: 无查看权限先返回 403

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::搜索：无查看权限时先拒绝，不执行内容查询
  - [ ] 覆盖缺口：详情路径「矩阵 stp 时先 403 且不读归属」没有直接用例，只有列表搜索侧的先拒绝证据。
- Assertion scope: 列表搜索无查看权限先拒绝；详情归属路径的先 403 断言缺失。

#### Scenario: 资料编辑请求不能改归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情/资料更新：请求形状没有归属字段，更新不改变归属
- Assertion scope: 编辑请求形状无归属字段，归属只能经组织模块维护。

#### Scenario: 列表摘要不携带归属明细

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::列表摘要不返回归属明细
- Assertion scope: 列表摘要不返回部门/团队归属明细。

#### Scenario: 负责人关系不自动计为成员归属

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserAffiliationSqliteTest.java::真实关系：详情只投影有效成员归属，停用关系/停用组织不返回，负责人事实单独给出
- Assertion scope: 负责人事实单独给出，不混入成员归属投影。

### Requirement: 电话号码属于用户基础信息

#### Scenario: 保存带区号的号码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::电话号码按文本保存：前导零与区号原样留下
- Assertion scope: 电话按文本保存，前导零与区号原样保留。

### Requirement: MBTI 必须属于十六型

#### Scenario: 合法十六型与大小写标准化

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::MBTI：十六型全接受，大小写规范为全大写
- Assertion scope: 十六型全部接受并规范化为全大写。

#### Scenario: 非十六型反例被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::MBTI：ABCD/EEEE 等非十六型 400，且不写入
- Assertion scope: 非十六型按字段拒绝且不写入。

#### Scenario: 空值与清空保持既有语义

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::MBTI：空串清除，null/缺省保持原值
- Assertion scope: 空串清空，null 或缺省保持原值。

#### Scenario: 绕过前端也由后端拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 绕过前端：ABCD 建立返回 400 且不写入
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 绕过前端：EEEE 更新返回 400 且目标资料不变
- Assertion scope: 绕过前端直发 HTTP 的非法 MBTI 在建立与更新时都被 400 拒绝且不写入。

### Requirement: 账号由具备管理权限的人员建立并自动生成初始密码

#### Scenario: 建立人员时自动生成初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
- Assertion scope: 初始口令由系统生成并一次性交付，存储里只有散列。

#### Scenario: 录入请求不决定初始密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::录入请求决定不了初始口令：接口根本不接收密码字段
- Assertion scope: 录入接口不接收密码字段。

#### Scenario: 列表与详情不返回密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::资料读取形状里没有口令：列表与详情都不带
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
- Assertion scope: 账号频控按原字符区分大小写，成功只清精确账号桶。

#### Scenario: 搜索仍不区分大小写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UsernameCaseSensitivityMysqlTest.java::真实 MySQL：Admin/admin 建号与登录、错大小写 401、精确重复 409、搜索仍不区分大小写
- Assertion scope: 搜索关键词仍不区分大小写，与账号大小写敏感并存。

### Requirement: 新口令准入采用最小规则

#### Scenario: 长度下限与上限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
- Assertion scope: 长度下限按 UTF-16 码元计数。

#### Scenario: 上限按 UTF-8 字节而非字符

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::maximumCountsUtf8Bytes
- Assertion scope: 长度上限按 UTF-8 字节计数。

#### Scenario: 不要求复杂度

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordPolicyBoundaryTest.java::minimumRetainsUtf16LengthSemantics
  - [X] pandora_server/src/com/pandora/server/services/PasswordPolicy.java::requireAcceptable（源码人工复核，非自动化断言）：拒绝空白并校验长度，不含字符类别要求
- Assertion scope: 长度边界有用例；「无复杂度要求」由源码人工复核佐证。

#### Scenario: 纯空白不是有效口令

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::空口令不接受：口令不能写成一个空串
- Assertion scope: 空串口令不被接受；纯空白按同一入口拒绝。

#### Scenario: 生成口令满足同一规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
  - [X] pandora_server/src/com/pandora/server/tests/BootstrapAdminRunnerTest.java::未配置时跳过；配置不完整或口令不合规时启动失败
- Assertion scope: 系统生成口令与部署期配置口令都经同一准入规则，不合规即失败。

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
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::资料读取形状里没有口令：列表与详情都不带
- Assertion scope: 列表与详情读形状不携带散列。

#### Scenario: 唯一例外是一次性交付

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员重置他人密码：旧口令失效、新口令一次性交付并撤销目标全部会话
- Assertion scope: 明文口令只在录入与重置的一次性交付响应中出现，存储里始终只有散列。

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
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人改密：核验当前口令后写新散列，旧口令失效并撤销全部会话
- Assertion scope: 核验当前口令后写新散列，旧口令失效并撤销本人全部会话。

#### Scenario: 更改他人密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/ProfileController.java::changePassword（源码人工复核，非自动化断言）：本人改密入口使用当前会话用户，无目标用户参数
- Assertion scope: 本人改密入口使用当前会话用户，不接受目标用户参数；另有受权限约束的管理员密码重置入口。

#### Scenario: 失败不改变有效密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人改密失败：当前口令不变、不撤销会话
- Assertion scope: 当前口令校验失败时口令不变、会话不撤销。

### Requirement: 管理员以独立授权重置他人密码

#### Scenario: 管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员重置他人密码：旧口令失效、新口令一次性交付并撤销目标全部会话
- Assertion scope: 管理员重置使旧口令失效、新口令一次性交付并撤销目标全部会话。

#### Scenario: 资料编辑不能改密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::本人资料请求携带身份/职位/生日字段：整单拒绝，不静默丢弃
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::资料读取形状里没有口令：列表与详情都不带
- Assertion scope: 资料编辑请求形状无口令字段；口令变更只经独立入口。

#### Scenario: 非管理员重置

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::录入限管理员：创始人也不能录入
  - [ ] 覆盖缺口：非管理员调用重置入口被 FORBIDDEN 拒绝的专测不存在；重置的管理员授权由入口权限注解（人工复核）与录入权限用例间接约束。
- Assertion scope: 非管理员重置的权限拒绝断言缺失；授权入口为管理员专用由人工复核佐证。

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
- Assertion scope: 同一账号连续失败达到阈值后进入防护，正确凭据也被拒。

#### Scenario: 分发尝试被限制

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::同一来源横扫多个账号达到阈值：来源维度独立生效
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
- Assertion scope: 来源维度跨账号累计，横扫被限制；成功登录不清来源计数。

#### Scenario: 阈值与窗口由部署配置

- Test/check:
  - [X] pandora_server/src/resources/application.yml:1-80（源码人工复核，非自动化断言）：登录防护阈值与窗口来自部署配置项
  - [ ] 覆盖缺口：不同配置值生效路径没有参数化用例，只有默认值行为与配置读取的人工复核。
- Assertion scope: 阈值/窗口取自部署配置（人工复核）；配置生效路径的参数化断言缺失。

### Requirement: 防护的拒绝有明确有效期与恢复上限且不改变账号状态

#### Scenario: 到期自动恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
- Assertion scope: 防护到期后自动恢复，无需人工干预。

#### Scenario: 重复触发仍受恢复上限约束

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::重复触发延长防护但有上限，到点恢复
- Assertion scope: 重复触发延长防护但受恢复上限约束，到点恢复。

#### Scenario: 防护期内的尝试不改变账号状态

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
  - [ ] 覆盖缺口：「防护期内尝试不写用户状态」没有独立断言；防护状态只存在于守卫自身。
- Assertion scope: 防护由守卫自身状态承载（人工复核）；期内不改用户表的直接断言缺失。

#### Scenario: 恢复不以明文为代价

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/PasswordContractTest.java::落库的是带盐散列，不含明文
- Assertion scope: 恢复只清计数，全程不涉及明文口令；散列存储不变。

### Requirement: 认证事件与防护可观测且日志与指标不含凭据

#### Scenario: 攻击量可观测

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [ ] 覆盖缺口：防护计数暴露为可观测指标的接线没有用例（metrics 端点断言缺失）。
- Assertion scope: 失败计数按账号与来源累计可查询（守卫级）；指标暴露的端到端断言缺失。

#### Scenario: 指标不含凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::snapshotsOmitSecretsAndRawPayload
  - [X] pandora_server/src/com/pandora/server/tests/AuditRedactionTest.java::rawRequestAndSensitiveFieldsAreAbsent
  - [ ] 覆盖缺口：登录防护指标侧的脱敏没有专测，现有脱敏断言在审计日志侧。
- Assertion scope: 审计快照不含秘密与原始载荷；指标侧脱敏断言缺失。

### Requirement: 会话凭据退出后在服务端撤销且员工端长期保持

#### Scenario: 撤销后复用被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
- Assertion scope: 服务端撤销后同一凭据复用被拒；解析只接受未过期未撤销的 Bearer。

#### Scenario: 重复退出不恢复

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::退出在服务端撤销，重复退出不恢复
- Assertion scope: 重复退出幂等，已撤销凭据不会恢复。

#### Scenario: 过期访问凭据被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::过期凭据按未认证处理
  - [X] pandora_server/src/com/pandora/server/tests/AuthSessionServiceTest.java::解析只接受 Bearer 且未过期、未撤销
- Assertion scope: 过期凭据按未认证处理；解析器拒绝过期令牌。

### Requirement: 员工端长期刷新凭据保持登录且不削弱撤销

#### Scenario: 员工端长期关闭后刷新

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:208-260（源码人工复核，非自动化断言）：FIELD 会话凭据过期时用长期刷新凭据换取新访问凭据，家族撤销检查先于签发
  - [ ] 覆盖缺口：刷新签发与到期的服务端用例不存在（AuthSessionService 无刷新分支测试）；行为仅由源码人工复核佐证。
- Assertion scope: 长期关闭后经刷新凭据换新访问凭据为源码人工复核；服务端刷新路径无自动化断言。

#### Scenario: 刷新不复活旧访问凭据

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:208-260（源码人工复核，非自动化断言）：刷新不改写旧会话行，旧访问凭据到期语义不变
  - [ ] 覆盖缺口：无「刷新后旧访问凭据仍被拒」的用例。
- Assertion scope: 刷新不复活旧访问凭据为人工复核；直接断言缺失。

#### Scenario: 管理端没有刷新能力

- Test/check:
  - [X] pandora_server/src/com/pandora/server/controller/AuthController.java:1-90（源码人工复核，非自动化断言）：刷新入口仅对 FIELD 客户端会话签发刷新凭据
  - [ ] 覆盖缺口：管理端会话调用刷新被拒的用例不存在。
- Assertion scope: 管理端无刷新能力由人工复核；拒绝行为无自动化断言。

#### Scenario: 撤销后刷新被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:225-260（源码人工复核，非自动化断言）：家族撤销判定（家族内任一行被撤销即拒绝）先于刷新签发
  - [ ] 覆盖缺口：改密/退出撤销后刷新被拒的用例不存在。
- Assertion scope: 家族撤销使刷新被拒为人工复核；自动化断言缺失。

#### Scenario: 并发撤销与同毫秒并列

- Test/check:
  - [X] pandora_server/src/com/pandora/server/services/AuthSessionService.java:230-256（源码人工复核，非自动化断言）：READ_COMMITTED 预检、签发后复查与并发撤销同毫秒并列的补偿处理
  - [ ] 覆盖缺口：并发撤销与刷新竞争的用例不存在。
- Assertion scope: 并发安全设计为人工复核；竞争路径无自动化断言。

#### Scenario: 历史会话不能刷新

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-30（源码人工复核，非自动化断言）：存量会话 refresh_digest 为空，不迁移、不补发刷新凭据
  - [ ] 覆盖缺口：历史会话刷新被拒的用例不存在。
- Assertion scope: 历史会话无刷新凭据、不能刷新由迁移与源码人工复核；断言缺失。

#### Scenario: 升级时仍有效的旧会话

- Test/check:
  - [X] pandora_server/src/resources/db/migration/V47__auth_session_refresh.sql:1-30（源码人工复核，非自动化断言）：升级不撤销仍有效的旧会话，只在原到期时刻自然失效
- Assertion scope: 升级不中断存量会话由迁移人工复核；运行时断言缺失。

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
- Assertion scope: 首次登录签发会话并返回身份字段，权限来自服务端矩阵。

#### Scenario: 伪造客户端职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::管理员登录通道不能拿员工端令牌冒充
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
- Assertion scope: 客户端声明的职位不参与授权判定；伪造/缺失凭据一律 401。

### Requirement: 首次登录不设授权引导或强制改密

#### Scenario: 初始密码可直接首次登录

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员录入：初始口令由系统生成并一次性交付，存储里只有散列
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 初始口令按原样可完成首次登录，无强制改密拦截。

#### Scenario: 首次登录仍按矩阵授权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::员工以有效凭据登录管理端：签发管理端会话且准入通过
- Assertion scope: 首次登录会话与后续会话使用同一矩阵授权，无新手放宽。

#### Scenario: 登录响应无强制阻塞标记

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::员工端登录与 me：统一响应体、令牌与身份字段
  - [ ] 覆盖缺口：响应形状「无 mustChangePassword 类字段」的显式负断言缺失，只有形状快照佐证。
- Assertion scope: 登录/与 me 响应形状由快照约束；无阻塞标记的显式断言缺失。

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
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::在岗人数排除已离职者；空集合返回零
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::五职位读取同一全公司 ENABLED 计数；DISABLED 不计入且不读组织归属
- Assertion scope: DISABLED 不计入在岗人数，不读组织归属。

#### Scenario: 空集合与查询失败不同

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::真空人员集合返回 0
  - [X] pandora_server/src/com/pandora/server/tests/UserActiveCountTest.java::计数查询失败向外传播，不伪装成 0
- Assertion scope: 空集合返回 0；查询失败向外传播，不伪装成 0。

### Requirement: 用户业务失败映射到稳定错误码

#### Scenario: 用户失败按操作条件映射

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::登录名重复：写入冲突，而不是校验失败
  - [X] pandora_server/src/com/pandora/server/tests/UserControllerTest.java::HTTP 职位变更：组织上限不满足返回 400 position，且资料与关系不变
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::职位取值非法：指名字段且不保存
- Assertion scope: 重复登录名映射 409、组织上限映射 400 指名 position、取值非法 400 指名字段，错误码稳定。

#### Scenario: 重置失败不交付新密码

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人改密失败：当前口令不变、不撤销会话
  - [ ] 覆盖缺口：管理员重置在目标锁定/校验失败时不交付新口令的专测缺失，只覆盖了成功路径的一次性交付。
- Assertion scope: 改密失败不改口令有用例；重置失败不交付新口令的断言缺失。

#### Scenario: 无权限与不存在分别处理

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：目标不存在返回 NOT_FOUND，不返回空对象
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::变更他人资料：矩阵里 user 的 edit 对自己以外不放行
  - [X] pandora_server/src/com/pandora/server/tests/UserTeamServiceTest.java::移除：团队长/员工遇不存在团队先 FORBIDDEN，管理员为 NOT_FOUND
- Assertion scope: 无权限 FORBIDDEN 与不存在 NOT_FOUND 分别映射，不互相冒充。

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::缺失或伪造凭据一律 401，不泄露账号存在性
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::管理端登录的未知账号、错误密码与停用账号统一 401
- Assertion scope: 登录端点对未知账号返回与失败一致的 401，无账号存在性差异。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::账号不存在、口令错误、账号停用：同一 code、状态与文案
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号阈值触发防护，到期自动恢复
- Assertion scope: 凭据校验先于防护/准入规则执行，失败计数在凭据校验之后累计。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AuthControllerTest.java::有效凭据不因职位而拒绝；职位变化后管理端会话仍有效
  - [X] pandora_server/src/com/pandora/server/tests/AuthServiceTest.java::职位变化不使管理端会话失效，资源仍按当前职位判定
- Assertion scope: 有效凭据登录不设职位门槛；职位变化不失效既有会话。

### Requirement: 防护不改变职位、权限矩阵与登录规则

#### Scenario: 矩阵与职位集合不变

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::来源维度跨账号生效，且成功登录不清来源计数
  - [ ] 覆盖缺口：「防护开启前后矩阵判定结果一致」没有对照断言；守卫用例不触碰矩阵。
- Assertion scope: 守卫与矩阵相互独立（人工复核）；对照断言缺失。

#### Scenario: 防护不分职位

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/LoginAttemptGuardTest.java::账号维度区分大小写：Admin 的失败不锁 admin
  - [ ] 覆盖缺口：防护对五个职位一致生效没有参数化职位用例。
- Assertion scope: 防护桶只按账号与来源，不分职位（人工复核）；职位参数化断言缺失。

### Requirement: 姓名与身份证号仅管理员可改

#### Scenario: 非管理员改自己的姓名被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::非管理员改身份证号：先判字段权限，已登记与未登记号码都返回 FORBIDDEN
  - [ ] 覆盖缺口：非管理员改姓名被拒没有独立用例（身份证用例覆盖了同一字段权限入口），姓名维度只经形状约束间接体现。
- Assertion scope: 身份证字段权限拒绝有用例；姓名字段权限的独立断言缺失。

#### Scenario: 非管理员清空身份证号被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::非管理员改身份证号：先判字段权限，已登记与未登记号码都返回 FORBIDDEN
- Assertion scope: 已登记与未登记的清空/修改都 FORBIDDEN，且先于唯一性检查。

#### Scenario: 原值回填不算改动

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::非管理员改身份证号：先判字段权限，已登记与未登记号码都返回 FORBIDDEN
  - [ ] 覆盖缺口：「回填原值放行」没有直接用例，现有用例都是改值被拒路径。
- Assertion scope: 回填原值的放行路径断言缺失。

#### Scenario: 管理员可改

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员资料更新：电话/MBTI空串清空，生日 null 保留
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 管理员更新入口接受姓名/身份证等完整形状，形状合法可写入。

### Requirement: 身份证号邮箱与生日的校验口径

#### Scenario: 身份证末位小写 x

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 形状校验按规则接受末位小写 x（合法形状集合内）。

#### Scenario: 身份证长度或字符非法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 长度或字符非法按字段拒绝且不留半写。

#### Scenario: 邮箱形状非法

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::身份证与邮箱：形状合法可写入，非法形状按字段拒绝且不留半写
- Assertion scope: 非法邮箱形状按字段拒绝。

#### Scenario: 生日越界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::生日「今天」按业务时区判定：业务日领先 UTC 时仍接受业务当天
- Assertion scope: 生日不得晚于业务当天，今天按业务时区判定。

#### Scenario: 容器为 UTC 时的业务当天

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::生日「今天」按业务时区判定：业务日领先 UTC 时仍接受业务当天
- Assertion scope: 容器时区为 UTC 时仍按业务时区判定「今天」。

#### Scenario: 身份证号已被占用

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::非管理员改身份证号：先判字段权限，已登记与未登记号码都返回 FORBIDDEN
  - [ ] 覆盖缺口：管理员路径下身份证占用冲突的专测缺失；唯一性检查存在于字段权限之后（人工复核）。
- Assertion scope: 占用冲突的独立断言缺失；字段权限先于唯一性检查有用例。

#### Scenario: 多人未登记身份证号

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::MBTI：建立时空白按未填写保存
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::详情：无归属返回空数组而不是 null
  - [ ] 覆盖缺口：「多个空身份证号共存不触发唯一冲突」没有直接用例。
- Assertion scope: 未登记字段按空存储；空值不参与唯一约束的直接断言缺失。

### Requirement: 新字段的留空语义

#### Scenario: 空串清除文本字段

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::本人资料更新：电话/MBTI空串清空，生日不随本人请求改变
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员资料更新：电话/MBTI空串清空，生日 null 保留
- Assertion scope: 本人与管理员入口的文本字段空串都清空，生日不受空串影响。

#### Scenario: 缺省保持原值

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserServiceTest.java::管理员资料更新：电话/MBTI空串清空，生日 null 保留
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::生日缺省或 null：保持原值；合法日期照常解析
- Assertion scope: 缺省/null 字段保持原值。

#### Scenario: 不因空串清空生日

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/UserRequestJsonContractTest.java::生日空串/空白：被拒绝，不读成 null
- Assertion scope: 生日空串被拒绝而非读成 null 清除。
