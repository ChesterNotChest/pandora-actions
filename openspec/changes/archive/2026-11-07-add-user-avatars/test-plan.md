# Test Plan

Mapping only. Each concrete test/check locator has its own checkbox: `[X]` means the named
existing test/check was read and its declared assertions match the mapping; `[ ]` means the
test, mapping, or assertions are pending or unconfirmed. Checkboxes do not record execution,
pass/fail, or recency.

## backend--user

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

## frontend--field-profile

### Requirement: 点击「我的」现有头像即可更换

#### Scenario: 从头像直接进入选图

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 概览不渲染 `ProfileEditSection`；点击 `ProfileOverviewSection.avatarKey` 后 picker 调用 1 次并立即上传，不进入编辑表单。

#### Scenario: 资料表单之外仍可更换

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 同上；测试全程未打开编辑子页，仍完成选图和上传。

#### Scenario: 上传即生效且无审核

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::合法头像上传成功：无审核态、预览清除、版本递增
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 上传后 controller 回到 `idle`、错误为空、预览清空、版本递增；页面显示“头像已更新”和新图片。
- Coverage note: 测试没有显式断言页面上不存在“等待审核”文案；成功路径和 DTO 结构没有审核字段，但缺少负向文本断言。

### Requirement: 上传前预览、即时上传与失败保留

#### Scenario: 选择合法图片

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 上传中显示本地预览和“正在上传头像”；上传成功后显示新图，不需要先保存资料表单。

#### Scenario: 客户端格式或体积不合法

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::客户端预检：超限/伪格式不调用上传，旧头像与资料保留
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::客户端格式/体积预检失败不调用上传，旧资料与头像保持
  - [X] pandora_actions/test/shared/avatar_rules_test.dart::真实 PNG/JPEG 文件头通过；文本与超限文件被拒绝
  - [ ] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::客户端超 2 MiB 预检不调用上传并保留旧头像（planned, 未创建）
- Assertion scope: 伪格式时页面/控制器 `uploadAvatarCalls == 0`、显示格式错误、旧文字头像和姓名保留；`AvatarRules` 对文本、超 2 MiB、空字节分别返回错误。
- Coverage note: 页面与控制器用例都只注入 `not-an-image`；超 2 MiB 只在 `avatar_rules_test.dart` 的规则层验证，页面/控制器层未覆盖。待创建的计划用例需断言超 2 MiB 时 `uploadAvatarCalls == 0` 且旧头像/姓名不变。

#### Scenario: 服务端失败保留旧头像

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传中显示本地预览；失败后清预览并保留旧文字头像与重试
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::服务端失败保留旧头像并暴露错误；预览不残留
- Assertion scope: 服务端失败后预览清除、恢复旧文字头像，显示错误文案和重试按钮；版本不递增、错误被保留。
- Coverage note: 页面/控制器用例只注入 `ProfileFailureKind.server`；权限、格式、尺寸、网络失败未逐一注入，共用同一失败 UI 处理路径是当前实现假设。

#### Scenario: 重复点击

- Test/check:
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::上传进行中重复点击不发起第二次上传
  - [X] pandora_actions/test/field/profile/profile_avatar_controller_test.dart::上传进行中拒绝重复提交
  - [X] pandora_actions/test/shared/user_avatar_test.dart::上传中禁用重复点击并显示进度
- Assertion scope: 上传中第二次点击不增加 picker/upload 调用；controller 第二次上传返回 false 且仍保留预览；头像组件显示进度并阻止点击。

### Requirement: 头像认证读取与文字回退

#### Scenario: 认证读取头像

- Test/check:
  - [X] pandora_actions/test/core/api/backend_api_avatar_test.dart::读取头像复用 Bearer 认证，但不把字节当 JSON
  - [X] pandora_actions/test/shared/user_avatar_test.dart::有认证头图字节时显示真实图片，未设置时回退姓名首字
- Assertion scope: 头像 GET 路径为 `/api/users/{id}/avatar`，带 `Authorization: Bearer <token>`；返回字节按图片呈现，不当 JSON 解码。

#### Scenario: 未设置头像回退

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::有认证头图字节时显示真实图片，未设置时回退姓名首字
  - [X] pandora_actions/test/field/profile/profile_avatar_test.dart::概览现有头像直接选图并立即生效，不经过资料编辑表单
- Assertion scope: 无字节时显示姓名首字和 fallback key，不显示 `Image`；概览初始无头像时显示 `profile-avatar-initial`。

#### Scenario: 读取失败回退

- Test/check:
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::读取缓存、强制刷新与 404/403 回退为 null
  - [X] pandora_actions/test/core/api/backend_api_avatar_test.dart::读取 404 映射 NOT_FOUND，不返回空图
- Assertion scope: 网络/读取异常回退文字且不抛异常；404/403 映射为 null；404 映射 `FailureKind.notFound`，不返回空图。

### Requirement: 我的、人员列表与详情复用统一头像

#### Scenario: 人员列表读取头像

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
- Assertion scope: 人员行使用 `UserAvatar` 且显示真实 `Image`；无缓存后重建显示 `people-avatar-initial-1` 和姓名首字。
- Coverage note: 该测试没有断言姓名、副标题或点击目标在头像替换后保持不变；场景 THEN 的这部分未覆盖。

#### Scenario: 人员详情读取头像

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情已有头像槽使用统一头像组件并保留文字回退
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情从统一认证端口显示真实头像
- Assertion scope: `person-detail-avatar` 是 `UserAvatar`；存在头像时内部显示 `Image`，无头像时显示 `person-detail-avatar-initial` 和姓名首字。

#### Scenario: 不可见人员不泄露头像

- Test/check:
  - [X] pandora_actions/test/api_field/avatar_api_repository_test.dart::读取缓存、强制刷新与 404/403 回退为 null
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
  - [ ] pandora_actions/test/shared/people_lookup_avatar_test.dart::无权人员显示文字且不显示他人头像（planned, 未创建）
- Assertion scope: 403 在仓库层回退 null；通用头像组件在读取失败时回退文字。
- Coverage note: 没有 UI 测试把“无权人员”与“不得显示他人头像”直接绑定；现有覆盖只在仓库/通用组件层。

## frontend--field-person-calendar

### Requirement: 人员详情头像槽复用认证头像

#### Scenario: 详情显示真实头像

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情从统一认证端口显示真实头像
  - [ ] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::详情真实头像加载时姓名与职位保持原数据（planned, 未创建）
- Assertion scope: 人员详情头像槽内部渲染真实 `Image`，不出现文字回退，无异常；现有 locator 未断言姓名文本或职位。
- Coverage note: 同文件另一用例只断言 `person-detail-name` key 存在，未断言其文本；`person-detail-position` 没有断言。待创建的计划用例用于覆盖“姓名与职位仍按原数据呈现”。

#### Scenario: 无头像或失败

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情已有头像槽使用统一头像组件并保留文字回退
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
- Assertion scope: 人员详情无头像时显示 `person-detail-avatar-initial` 和姓名首字；通用组件读取失败时回退文字。
- Coverage note: 没有人员详情专用的“读取失败/无权限”用例；失败路径只由共享组件测试覆盖。

#### Scenario: 不影响日历内容

- Test/check:
  - [X] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::人员详情已有头像槽使用统一头像组件并保留文字回退
  - [ ] pandora_actions/test/field/person_calendar/person_detail_avatar_test.dart::头像三态下日历任务与滚动布局不变（planned, 未创建）
- Assertion scope: 头像测试在真实人员日历页中加载任务数据并断言 `takeException()` 为空；姓名存在。
- Coverage note: 只证明页面可加载、无异常；没有对日历几何、任务列表或滚动位置在头像三态下保持不变的断言。

## frontend--people-lookup

### Requirement: 人员列表复用认证头像与文字回退

#### Scenario: 可见人员显示真实头像

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
- Assertion scope: 人员行使用 `UserAvatar`，内部显示真实 `Image`，不显示文字回退。
- Coverage note: 没有断言该人员行的名称、副标题或点击目标在头像存在时保持不变。

#### Scenario: 无头像或读取失败

- Test/check:
  - [X] pandora_actions/test/shared/people_lookup_avatar_test.dart::人员行复用认证头像；无图回退姓名首字
  - [X] pandora_actions/test/shared/user_avatar_test.dart::读取失败回退文字，不显示破图
- Assertion scope: 无缓存时人员行显示 `people-avatar-initial-1` 和姓名首字；通用组件读取失败时显示文字。
- Coverage note: 人员列表没有专门的读取失败/无权限 UI 用例；只覆盖“无数据”回退。

#### Scenario: 分组行不伪造头像

- Test/check:
  - [ ] pandora_actions/test/shared/people_lookup_avatar_test.dart::分组行使用原分组图标且不请求人员头像（planned, 未创建）
- Assertion scope: 无现有断言可核对；`PeopleLookupPage` 的分组行渲染代码需要人工复核。
- Coverage note: 三个分组行的“不请求头像”缺少测试证据。

## standard--backend-containerized-deployment

### Requirement: 头像存储 root 可配置且跨发布持久化

#### Scenario: 发布不丢头像

- Test/check:
  - [ ] rg -n 'AVATAR_STORAGE_ROOT|/srv/pandora/avatars|avatar_dir' Dockerfile Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置声明容器内 `/var/lib/pandora/avatars`、宿主持久目录和 bind mount；未验证实际容器重启后文件仍在。
- Coverage note: 无自动化容器/卷持久化测试；本场景不能仅凭静态文件宣称通过。

#### Scenario: dev/master 隔离

- Test/check:
  - [ ] rg -n 'avatars/(dev|master)|avatar_dir' Jenkinsfile deploy/init-ecs.sh deploy/avatar-storage.md
- Assertion scope: 静态配置把 dev/master 映射到 `/srv/pandora/avatars/dev` 和 `/srv/pandora/avatars/master`；未执行双环境运行验证。
- Coverage note: 无运行时隔离测试。

#### Scenario: 目录不可写

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::storageWriteFailureKeepsOldAvatar
  - [ ] pandora_server/src/com/pandora/server/tests/AvatarServiceTest.java::unwritableRootFailsWithoutTempFallback（planned, 未创建）
- Assertion scope: 存储写入异常时旧头像和旧路径保持不变；服务层不会把异常当成成功。
- Coverage note: 只覆盖写入阶段异常，没有覆盖 root 不存在/不可创建、运行用户无权限或“禁止回退临时目录”的配置层行为。

### Requirement: 头像目录权限、示例配置与备份恢复可执行

#### Scenario: 首次部署创建目录

- Test/check:
  - [ ] rg -n 'mkdir -p|chown 100:101|chmod 700' deploy/init-ecs.sh
- Assertion scope: 脚本静态包含创建 dev/master 目录并设置属主/权限；未在目标宿主执行。
- Coverage note: 无脚本执行或目录权限验收测试。

#### Scenario: 重复部署

- Test/check:
  - [ ] rg -n 'mkdir -p|chown|chmod|rm -rf' deploy/init-ecs.sh Jenkinsfile
- Assertion scope: 脚本只创建/校正目录，不含递归删除；未在已有头像文件上执行验证。
- Coverage note: 无“已有文件内容不变”的执行证据。

#### Scenario: 备份与恢复

- Test/check:
  - [ ] rg -n '备份|恢复|avatars-backup|chown -R' deploy/avatar-storage.md deploy/init-ecs.sh
- Assertion scope: 文档要求数据库与头像目录成对备份、恢复目录权限后再启动；未执行备份/恢复演练。
- Coverage note: 仅文档级证据；没有恢复流程或一致性校验测试。
