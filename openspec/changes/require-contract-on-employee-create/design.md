# Design

## Context

**人员创建路径核实。** 后端 `UserController` 类级 `@RequestMapping("/api/users")`，其 `@PostMapping` 方法 `create(...)` 即 `POST /api/users`，调用 `UserService.create` → `UserModule/UserOperations.create`；前端仅由管理员人员页 `pandora_actions/lib/admin/pages/admin_personnel_page.dart._openCreate` 打开 `widgets/personnel_form_dialog.dart`，经 `PersonnelFormController.submit` → `AdminPersonnelRepository.createPersonnel` → `backend_personnel_repository.dart` 的生成客户端 `client.apiUsersPost`（`POST /api/users`）调用。`UserOperations.create` 校验管理员、登录名唯一、身份证必填/校验/查重、邮箱/电话/MBTI，保存 `User` 并写 `USER_CREATE` 审计，返回 `InitialPasswordDelivered(userId, username, initialPassword)`；目标既有用户行不参与锁（待入职创建的上传管理员行锁见 D3）。`UserService.create` 当前在 `@Transactional` 入口调用 `invalidateAuthorization()`（`ConditionalReadRevisions.Scope.AUTHORIZATION`），该方法要求可写活动事务。

**不受影响路径核实。**
- 首次管理员注册初始化是独立端点：`AdminSetupController` 的 `GET/POST /api/admin/auth/setup` → `AdminSetupService.pending()/register(...)`，不经过 `POST /api/users`，不创建员工合同；本变更 MUST NOT 修改该路径或要求合同上传。
- 既有人员资料编辑为 `UserController.update` 的 `PUT /api/users/{userId}`，复职为 `OrganizationPersonnelController` 的 `POST /api/users/{userId}/restore`，离职为 `POST /api/users/{userId}/disable`，密码重置为 `POST /api/users/{userId}/password-reset`；均 MUST 保持原契约，不要求 `contract`。

**合同与前端现状。** `EmployeeContractAttachments.upload(actorId, userId, file)` 的 v1 凭据绑定 `userId`，对象 Key 为 `employee-contracts/{userId}/{uuid}.pdf`；`EmployeeContractOperations.create` 要求目标用户存在、锁目标用户行（新建目标用户行由提交事务建立）、校验对象摘要、按对象 Key 幂等、检查重叠、保存合同并写 `EMPLOYEE_CONTRACT_CREATE`；`EmployeeContractCleanupService` 只识别 `{userId}/{uuid}.pdf` 并持用户锁清理。新员工无 `userId`，不能直接调用现有上传入口，也不能先建用户后补合同。前端 `PersonnelFormController`/`personnel_form_dialog.dart` 只有身份/联系字段，`pandora_actions/lib/admin/pages/admin_personnel_page.dart._openCreate` 在成功后交付一次性初始密码、续接归属分配并刷新列表；资料编辑走 `PersonnelDetailPane` 原位编辑。

**共享预览依赖。** 附件同页弹窗预览由 `preview-employee-contract-inline` 的共享入口 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})`（`pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart`）提供；该共享入口与既有多组件接入/关闭契约由其负责。新员工表单上传成功后直接调用同一入口并传 `bytes: selectedContractFile!.bytes` 与 `closeSignal: controller`，不另造 PDF 渲染器、预览弹窗或 Blob/iframe 生命周期，不修改 `preview-employee-contract-inline` 文件。

**基础依赖。** 薪资按旧测试合同清退后单向升级；OCR 采用基础变更已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime（glibc 业务镜像与 CD 运行包/`ocr_model` 由基础变更统一交付，空闲无 OCR 子进程），字段提取继续复用原 `AI_MODEL`/DeepSeek 接口。本变更复用基础识别契约与统一薪资模型。

## Goals / Non-Goals

**Goals:**

- 为尚无 `userId` 的新员工首份合同提供与现有凭据/时效/PDF/对象校验一致的待入职上传凭据与待入职对象 Key，不新增草稿表/草稿平台。
- 用单个待入职凭据把“新员工人员记录 + 首份合同（含月薪）+ 两个审计”放入同一数据库事务；创建事务在数据库写事务内持上传管理员用户行锁并复核对象，与清理互斥，任一步失败整体回滚；保留 `UserService.create` 的 `invalidateAuthorization()` 缓存失效语义（在可写事务内执行）。
- 新员工表单必须上传合同 PDF、上传成功复用 `preview-employee-contract-inline` 的同一共享预览入口、自动上传+识别并预填人员身份与首份合同字段，管理员可修改；识别失败/超时/缺失保留 PDF、有效凭据与表单并支持重试/人工补齐提交。
- 待入职对象沿用现有有界清理，创建与清理以现有上传管理员用户行锁互斥；未引用对象在宽限期后删除，已引用对象（含停用）保护，提交失败/未知结果不误删，清理先完成时创建原子拒绝且无悬空引用。
- 权限严格沿用管理员人员新增与 `mng:view/edit:ectr`；只约束管理员新增人员路径 `POST /api/users` 及对应表单，明确注册初始化/编辑/复职/离职/密码重置不受影响。
- 复用基础变更最小 OCR 端口/识别契约与统一截止时间；不新增 OCR 配置/页数上限/截断/额外接口或通用框架；全部通过既有测试文件扩展覆盖，不新增测试类/SPEC 检查器。

**Non-Goals:**

- 不引入长期草稿表、待入职用户表、临时用户 ID、OSS 对象移动/复制、第二套 OSS 存储、草稿平台。
- 不实现已有员工合同识别预填/差异警告 UI（`prefill-existing-employee-contracts` 独立变更）。
- 不实现或复制附件 PDF 预览实现；不修改 `preview-employee-contract-inline` 文件；不新增 PDF 渲染依赖、预览弹窗、下载按钮或下载行为（既有合同窗格独立下载与预览由该共享入口/对应变更保持）。
- 不允许先建无合同员工再补合同；编辑既有人员资料/复职/首次管理员初始化不要求合同。
- 不改变一次性初始密码交付、继续分配归属、复职入口或既有管理员/权限矩阵；不改变已有员工 v1 上传凭据合同与清理路径；不做旧库兼容、回退或备份。
- 不新增测试类/SPEC 检查器/CI 门禁；OCR 业务故障/字段/预算测试使用 fake `ContractOcrClient` 与模型替身，真实 native/runtime 中文 PDF 由基础变更既有测试类扩展覆盖，不调用外部模型 API。

## Decisions

### D1 待入职上传凭据与对象 Key（复用 v1 生命周期）

在 `services/EmployeeContractModule/EmployeeContractAttachments.java` 内扩展，不新建草稿持久化或存储适配器：

- 保留现有 v1 载荷、`upload(actorId, userId, file)`、`verify(token, actorId, userId)` 与对象 Key `prefix + "/employee-contracts/" + userId + "/" + uuid + ".pdf"` 不变，已有员工流程零变化。
- 新增 v2 待入职凭据：`RECEIPT_VERSION_PENDING = "v2"`，签名载荷 8 段：`v2|actorId|NEW_EMPLOYEE|objectKey|size|sha256|issuedAtEpoch|expiresAtEpoch`，沿用同一 `pandora.employee-contract.upload-signing-key`、同一 `upload-receipt-ttl`（默认 1h）、同一 HMAC-SHA256 签名/解码/时效校验；对象 Key 固定为 `prefix + "/employee-contracts/pending/" + actorId + "/" + uuid + ".pdf"`，其中 `actorId` 表示上传管理员，用于创建与清理在同一上传管理员用户行锁上互斥；新员工 `userId` 仍在提交事务建立新行时生成。
- 抽取共用私有 `byte[] requirePdf(MultipartFile file)`（空/20 MiB/真实 PDF 解析，沿用现有文案与边界）与 `Uploaded signAndUpload(actorId, objectKey, bytes)`；新增：
  - `Receipt uploadPending(long actorId, MultipartFile file)`：校验 PDF，写入待入职 Key（`pending/{actorId}/{uuid}.pdf`，`OssStorage.put` 沿用 forbid-overwrite），返回 `Receipt(token, objectKey, size, sha256, expiresAt)`。
  - `Uploaded verifyPending(String token, long actorId)`：校验版本 `v2`、字段数量、作用域 `NEW_EMPLOYEE`、`objectKey` 必须是待入职 Key 形态、签名、actor 绑定与到期时刻（过期/篡改/跨操作者沿用错误字段 `uploadReceipt` 语义）；返回 `Uploaded`。
  - 现有 `verify` 只接受 v1；`verifyPending` 只接受 v2，两者互不通用。
  - `byte[] readVerified(Uploaded uploaded, Instant deadline)`：带服务入口传入的绝对 `deadline` 读取 OSS 对象并校验长度/SHA-256，返回字节；复用基础变更在 `OssStorage` 增加的最小 `byte[] read(String key, Instant deadline)`（不改原 `get` 惰性流语义；在既有 `execute` 有界任务内完整读取并关闭 body，预算取现有总超时与剩余 deadline 的较小值），剩余不足/读取超时返回 `AI_UPSTREAM_FAILED`；既有 `requireObjectMatches` 保持原调用/行为并补充对象缺失（`OssStorageException.Reason.NOT_FOUND`）映射为 `BusinessException.invalid("uploadReceipt", "上传对象不存在或已被清理")`（创建锁内复核复用，无识别 deadline），识别路径使用带 deadline 重载（`ApiErrors.upstreamFailed` 用于读取/IO，`BusinessException.invalid("uploadReceipt", ...)` 用于大小/摘要不符）。
- 不在 `employee_contract` 保存凭据或草稿状态；首份合同成功时直接保存待入职对象 Key 到 `attachment_object_key`。不新增表、不加迁移（除基础变更统一的新合同 `salary` 口径）。

### D2 待入职 API、识别复用与事务边界

- `EmployeeContractController` 新增两个管理员端点：
  - `POST /api/employee-contract-uploads`（`consumes = multipart/form-data`，`@RequestPart("file") MultipartFile file`，先 `MultipartFileParts.requireSingleFilePart(request)`），operationId `employeeContractOnboardingUpload`，返回既有 `EmployeeContractDtos.UploadReceipt`（`uploadReceipt`、`fileName`、`size`、`expiresAt`；不含对象 Key）。
  - `POST /api/employee-contract-recognitions`，operationId `employeeContractOnboardingRecognition`，`@RequestBody EmployeeContractDtos.RecognitionRequest`，返回 `ApiResponse<EmployeeContractDtos.Recognition>`。
- `EmployeeContractService` 新增无事务方法：
  - `uploadForNewEmployee(UserFact actor, MultipartFile file)`：先 `permissions.require(actor, edit, ectr, ownedBy(actor))`（仅管理员 `mng:edit:ectr`）；调用 `attachments.uploadPending(actor.id(), file)`；返回回执。不校验/不创建 `userId`、不写数据库/审计、不占用事务。
  - `recognizeForNewEmployee(UserFact actor, String uploadReceipt)`：权限同上；入口先创建绝对 `deadline = clock.instant().plusSeconds(Math.min(aiReadTimeoutSeconds, 180))`（复用现有配置）；`attachments.verifyPending(uploadReceipt, actor.id())`；`byte[] bytes = attachments.readVerified(uploaded, deadline)`（OSS 读取受剩余预算约束）；`recognition.recognize(bytes, deadline)`（同一 deadline 覆盖锁等待/逐页 OCR/模型）；无数据库事务/行锁/落库。直接复用基础变更的 `EmployeeContractRecognition`、`ContractOcrClient`/`WechatContractOcrClient` 本地 OCR 适配与共享模型层，SDK/runtime/权重由基础模块和镜像/CD 统一提供；PDF 单实例串行、`tryLock(remaining)` 等待耗尽即失败且不创建 engine/临时目录、空白页跳过、整次统一截止时间在 OSS 读取/锁等待/每页/模型前检查剩余预算、逐次 finally 销毁 result/整次销毁 engine 且空闲无子进程，整体可解析时单字段无效为 `null`，失败/超时返回后管理员可手填/重试。
  - 单文件部分与 PDF 校验复用现有 `MultipartFileParts.requireSingleFilePart` 与 `Attachments` 校验，缺失/错误字段名/重复文件部分保持 HTTP 400 `VALIDATION_FAILED` `error.fields.file` 且不写 OSS、不签发凭据、不记录成功审计。
- 已有端点 `POST /api/users/{userId}/employee-contract-recognitions` 继续只接受 v1；`POST /api/users/{userId}/employee-contracts` 的创建继续只接受 v1；跨作用域凭据均被拒绝且不访问 OCR/模型、不写数据。待入职上传成功不写 user-targeted 成功审计（没有用户目标）；原子创建成功时由既有 `USER_CREATE` 与 `EMPLOYEE_CONTRACT_CREATE` 审计记录事实，避免伪造用户/目标。

### D3 管理员新增人员路径、首份合同原子创建与缓存失效

**范围核查。** 仅 `POST /api/users`（管理员人员新增）增加必填 `contract`；`AdminSetupController`/`AdminSetupService` 的 `POST /api/admin/auth/setup`、`AuthController` 登录、`UserController.update` 的 `PUT /api/users/{userId}`、`OrganizationPersonnelController` 的 `POST /api/users/{userId}/restore`、`UserController.disable`/`resetPassword` 均不改签名、不要求合同、不创建合同。前端仅 `AdminPersonnelPage._openCreate`/新增人员表单变更，`PersonnelDetailPane._openEdit` 原位编辑不显示合同区段；`AdminSetup` 页面与初始化流程不受影响。

**请求 DTO 与校验。** `requests/UserDtos.java` 的 `CreateRequest` 增加必填分量 `EmployeeContractDtos.CreateRequest contract`（JSON 字段 `contract`，record 组件顺序追加在 `mbti` 后）；`UserRequestJsonStrictness` 继续对顶层 `CreateRequest` 严格拒绝未知字段，新增 `contract` 为合法字段。创建语义：
- `contract` 缺失/null 时抛 `BusinessException.invalid("contract", "首份劳动合同不能为空")`。
- `contract` 字段校验复用 `EmployeeContractOperations` 规则（编号非空≤64 码点、期限 FIXED/INDEFINITE、签订/开始必填、FIXED 结束必填且不早于开始、INDEFINITE 结束必须为空、`salary` 新合同正两位小数），校验失败字段统一加前缀 `contract.`（如 `contract.salary`、`contract.endsOn`、`contract.contractNo`）；在 `EmployeeContractOperations` 抽取 `validateCreateRequest(request, fieldPrefix)` 供现有 `create` 传 `""`、首份合同传 `"contract."`。
- `contract.uploadReceipt` 按待入职 v2 校验；`verifyPending`/对象校验捕获到的 `VALIDATION_FAILED` 字段映射为 `contract.uploadReceipt` 后抛出；`contract.uploadReceipt` 缺失/空白同样定位该字段。
- 人员字段校验保持在 `UserOperations.create` 中（`username`、`realName`、`idCard`、`email`、`phone`、`mbti` 字段名不变）；重复身份证冲突沿用 `STATE_CONFLICT` + `idCard`/`existingUserId` 与在岗/离职文案。

**编排与 `invalidateAuthorization()` 保留。** 新增最小跨模块端口 `services/UserModule/EmployeeOnboardingPort.java`（单方法，按确认后的原子创建契约实现；不是 OCR 泛化接口）：
```java
UserDtos.InitialPasswordDelivered createEmployeeWithFirstContract(
    UserFact actor, UserDtos.CreateRequest request, Runnable authorizationInvalidator);
```
`EmployeeContractService` 实现该端口并注入现有 `UserLifecycleLockPort`（生产为 `UserLifecycleLockAdapter`）与持有 `TransactionTemplate`；`UserService` 注入该端口，保留 `UserService.create(UserFact, UserDtos.CreateRequest)` 入口但不再持有 `@Transactional`，方法体保留调用 `invalidateAuthorization()` 的语义（以 `this::invalidateAuthorization` 传入，在 onboarding 的可写事务内、写入前执行，确保新人员提交时 authorization revision 正常递增，不在无事务预检阶段调用导致 `IllegalStateException`）。编排流程：
1. 权限：onboarding 内先 `permissions.require(actor, edit, ectr, ownedBy(actor))`（管理员 `mng:edit:ectr`；`UserOperations.create` 内 `requireAdministrator` 继续保证仅 ADMIN）。
2. 纯校验：校验 request/contract 非空与合同字段（不联网）；`attachments.verifyPending(contract.uploadReceipt(), actor.id())`（HMAC/时效，不联网）。
3. 事务（单一具体实现）：在 `EmployeeContractService` 持有的 `TransactionTemplate`（隔离 `READ_COMMITTED`、传播 `REQUIRED`）内按以下顺序执行，锁为现有 `UserLifecycleLockPort.lock(actor.id())` 对上传管理员既有 `app_user` 行取的数据库写锁，跨实例有效并持有到本事务提交或回滚：
   - 先 `userLocks.lock(actor.id())`：与 `EmployeeContractCleanupService` 待入职分支锁定同一上传管理员用户行，互斥创建与清理；本事务只锁定上传管理员已有用户行，目标新用户行在后续用户创建步骤建立。
   - `authorizationInvalidator.run()`（调用 `UserService.invalidateAuthorization()`/`ConditionalReadRevisions.mark(AUTHORIZATION)`，可写事务提交时递增 revision；失败回滚不递增）。
   - 锁内 `attachments.requireObjectMatches(uploaded)`：在持有上传管理员行锁的事务内复核对象仍存在且大小/摘要与凭据一致，弥补“事务外预检通过后清理先删除对象”的交错；对象缺失（NOT_FOUND）或摘要不符映射为 `contract.uploadReceipt` 的 `BusinessException.invalid`，此时尚未写入任何行并回滚释放锁。OSS 读取受既有有界超时约束，是本事务唯一外部网络操作，不引入识别 deadline；不再在事务外重复预检。
   - `UserDtos.InitialPasswordDelivered delivered = userOperations.create(actor, request);` 复用现有用户校验、`saveWithPassword`、`USER_CREATE` 审计；创建的是新行，不调用目标用户锁。
   - `operations.createForNewUser(actor, delivered.userId(), contract, uploaded)`：`EmployeeContractOperations` 新增方法，复用锁内已校验对象事实，不再读 OSS/不重复校验对象匹配；校验字段、确认该用户行已存在（同事务刚保存，无需 `userLocks.lock` 既有目标用户）、检查 `findByAttachmentObjectKey` 无引用（有则 `BusinessException.conflict()`）、检查合同区间无重叠、保存 `new EmployeeContract(userId, uploaded.objectKey(), contractNo.trim(), termType, signedOn, startsOn, endsOn, salaryBigDecimal)`，写 `EMPLOYEE_CONTRACT_CREATE` 审计，返回合同。合同直接引用待入职对象 Key。
   - 任一步抛异常（合同字段/凭据/对象缺失/冲突/唯一约束/审计/DB 失败），`TransactionTemplate` 回滚人员、合同、审计与 revision 递增并释放用户行锁；原始异常映射沿用 `BusinessException`/`GlobalExceptionHandler`。成功提交释放锁并返回 `delivered`（一次性初始密码、userId、username）。
4. 创建/清理交错：创建先持锁到提交时，清理等待同一锁，获得锁后在自身事务内查到已提交合同引用并跳过删除；清理先持锁并删除对象提交后，创建获得锁并在锁内 `requireObjectMatches` 读到对象不存在，整单以 `contract.uploadReceipt` 拒绝且不写用户/合同/审计，因此不存在“合同提交后引用已删对象”的悬空引用。锁是数据库行锁而非 JVM 互斥，也不以加大宽限期替代。
5. 并发与复用：`user_id_card` 唯一、`app_user.username` 唯一、`employee_contract.attachment_object_key` 唯一保证并发/先后复用同一凭据最多成功一次；失败方整单回滚，不留下无合同用户或第二份合同。未知提交结果按现有清理规则只由后续清理在锁内校验无引用后处理，不在响应路径删除对象。

### D4 待入职对象清理扩展

在 `services/EmployeeContractCleanupService.java` 保留现有用户对象清理分支，扩展待入职 Key：
- 识别前缀下 `pending/{actorId}/{uuid}.pdf`（`PENDING_OBJECT_NAME` 正则，解析出上传管理员 `actorId` 与对象名），与 `{userId}/{uuid}.pdf` 用户 Key 分支互斥；`userIdOf` 不把 `pending` 当用户 id。
- 每轮扫描仍按 `GRACE`（24h，严格大于凭据 TTL + OSS 预算）与既有清理扫描的 `batchSize`/`maxPages` 分页参数；越过宽限期的待入职 Key 用独立 `TransactionTemplate`（`REQUIRES_NEW`，`READ_COMMITTED` 确保锁后查询看到最新已提交引用）调用新增 `deletePendingIfUnreferenced(long actorId, String key)`：先调用现有 `userLocks.lock(actorId)` 取得与创建事务相同的上传管理员用户行数据库写锁；若 `users.findById(actorId).isEmpty()` 返回 false 保留对象（避免对不存在行无锁删除）；锁内二次查询 `contracts.existsByAttachmentObjectKey(key)`，为 true 返回 false 保留对象；为 false 才在仍持锁时调用 `attachments.delete(key)` 并返回 true，事务提交后释放锁。读库失败、锁失败或删除失败抛错/返回 false，由轮次吞掉记录日志并保留/待后续重试；对象缺失的幂等删除不造成引用丢失。
- 持锁范围覆盖引用复核与 OSS 删除直到事务提交/回滚，因此创建事务要么在清理删除前提交（清理锁内看到引用），要么在清理提交后才获得锁（创建锁内复核对象缺失并整单拒绝）；创建与清理跨实例互斥，不依赖 JVM 锁或宽限期。GRACE 仍是第二道保护，不是本次竞态的替代。
- 现有 `EmployeeContractCleanupTest` 的用户 Key 宽限/引用/失败/游标用例保持，通过扩展既有用例验证待入职 Key 的宽限内、宽限外未引用、已引用、停用引用、读库/删除失败、持上传管理员行锁复核与并发创建/清理交错保护。

### D5 前端新增人员表单、共享预览与适配器

**模型与端口。**
- `employee_contract_models.dart`：复用基础变更确认后的 `EmployeeContractRecognition`（六字段可空）、`salary` 草稿字段与 `EmployeeContractRules` 纯校验；`EmployeeContractRepository` 增加待入职方法：
  - `Future<EmployeeContractUploadReceipt> uploadOnboardingAttachment({required String fileName, required List<int> bytes})`
  - `Future<EmployeeContractRecognition> recognizeOnboardingContract({required String uploadReceipt})`
  - `BackendEmployeeContractRepository` 用刷新后的生成客户端（opId `employeeContractOnboardingUpload`/`employeeContractOnboardingRecognition`，multipart 单 `file`，不拼 OSS 地址）实现；`UnavailableEmployeeContractRepository` 抛显式 `backendUnavailable`；更新既有测试替身。
- `personnel_models.dart`：`PersonnelDraft` 增加 `EmployeeContractDraft? firstContract`（编辑为 null；新增必填）；`PersonnelFailure` 增加 `Map<EmployeeContractField, String> contractFieldErrors` 承载 `contract.*` 服务端字段错误，保留既有 `fieldErrors`/`existingPerson`；`PersonnelDraft` 等值/toString 纳入首份合同（toString 不输出识别敏感值，仅标记是否存在）。
- `api/backend_personnel_repository.dart`：`createPersonnel` 将 `draft.firstContract` 映射为生成 `CreateRequest.contract`（generated `EmployeeContractCreateRequest`：规范化 `salary`、`uploadReceipt`、无固定期限 `endsOn=null`）；`_mapFailure` 收集 `AppFailure.fields` 中 `contract.*` 到 `contractFieldErrors`，既有映射保持。

**控制器 `personnel_form_controller.dart`。**
- 构造增加 `EmployeeContractRepository contractRepository = const UnavailableEmployeeContractRepository()`；创建模式初始化 `_contractDraft`：`contractNo` 建议值 `HT-${stamp}`（当前时间戳 radix36 大写，不含员工编号，可修改），`termType = fixed`，`signedOn = 业务今天`，`startsOn/endsOn/salary` 为空（不伪造识别字段），上传/识别状态为空。编辑模式不创建合同草稿、不显示验证。
- 新增状态：`EmployeeContractDraft contractDraft`、`Map<EmployeeContractField,String> contractFieldErrors`、`EmployeeContractUploadReceipt? contractReceipt`、附件阶段（empty/selected/uploading/uploaded/failed）、识别阶段（idle/recognizing/succeeded/failed）、`EmployeeContractRecognition? recognition`、`String? recognitionError`、`EmployeeContractSelectedFile? selectedContractFile`、`Set<EmployeeContractField> manualContractEdits`、`Set<PersonnelField> manualPersonEdits`、`int _fileEpoch/_uploadEpoch/_recognitionEpoch/_userEpoch`。
- 方法：`updateContractNo/TermType/SignedOn/StartsOn/EndsOn/Salary`（写草稿并标记人工编辑，清除对应错误）；`selectContractFile({fileName, bytes})`（共享 `EmployeeContractRules.validateFile` 校验，非法置失败并保留错误、不自动上传；合法置 selected 并立即 `_uploadOnboardingAttachment`）；`retryUpload`；`retryRecognition`（仅当凭据存在且未过期/未识别中，用同一 receipt 调 `recognizeOnboardingContract`）；`clearContractFile`；公开 getter。
- `_uploadOnboardingAttachment`：调用 `contractRepository.uploadOnboardingAttachment`；成功保存 receipt、附件阶段 uploaded，并自动 `_recognizeOnboarding`；失败保留已选文件、设置附件错误，不调用创建。
- `_recognizeOnboarding`：设置 recognizing；调用 `recognizeOnboardingContract`；响应前校验 file/upload/recognition/user epoch，迟到/替换/释放丢弃；成功保存 `recognition`；若 `hasRecognizableFields` 为 false（六字段全 `null`）不应用任何字段，仅展示无可识别字段提示与重试/手填入口；若存在可识别字段（部分 `null` 属成功），仅将非空字段应用到未被人工编辑的对应字段（人员：`name`/`idCard`/`phone`；合同：`startsOn`、`endsOn`（仅 `termType == fixed`）、规范化 `salary`）；`null` 不覆盖现有值、其余缺失字段保持可手填且不显示失败提示；不改 `contractNo`/`signedOn`/`termType`；失败/超时保留 PDF、receipt 与当前输入，仅设 `recognitionPhase=failed` 与 `recognitionError = failure.userMessage`，不改变可人工提交性；权限撤销沿用表单权限失败处理。
- `validate()` 创建模式追加 `EmployeeContractRules.validateDraft(contractDraft)`；附件必须 uploaded 且 receipt 非空且未过期，否则 `EmployeeContractField.attachment` 错误；人员字段仍走 `PersonnelValidation.validateForm`/用户名校验。`submit()` 再次校验；构建 `PersonnelDraft(firstContract: contractDraft.copyWith(salary: normalizedSalary, uploadReceipt: contractReceipt!.receipt))`；成功返回既有 `PersonnelCreation`；失败映射 `PersonnelFailure.fieldErrors` 与 `contractFieldErrors`，保留全部输入、PDF 与有效凭据。

**共享预览集成（`preview-employee-contract-inline` 共享入口）。**
- 新增人员表单的“首份劳动合同”附件区在上传成功（`attachmentPhase == uploaded` 且本地文件/凭据存在）时，附件文件名作为可点击入口；点击时捕获 `final file = controller.selectedContractFile!`，调用 `showEmployeeContractAttachmentPreview(context, file.fileName, bytes: file.bytes, closeSignal: controller, isCurrent: () => mounted && controller.mode == PersonnelFormMode.create && identical(controller.selectedContractFile, file))`。表单销毁时关闭自身打开的预览路由；识别和普通字段通知保持同一附件的预览，只有目标失效才关闭。不要求 `userId`/`contractId`，不调用任何合同附件 OSS/后端接口，不另造 PDF 渲染器、弹窗或 Blob/iframe 管理。
- 识别中、识别失败或识别成功但尚未提交时均可预览本地 PDF；关闭预览不调用 `clearContractFile`/清空表单，不丢弃待提交文件与有效凭据。上传未成功、上传失败、替换文件（`selectContractFile`）、清除/放弃、切换/取消或提交成功时控制器状态变化按预览入口 `closeSignal` + `isCurrent` 契约关闭旧预览并丢弃迟到资源；提交成功后该附件按已保存合同的同一共享入口路径工作。
- 既有合同窗格已保存/草稿预览与独立下载接线、关闭契约及测试归 `preview-employee-contract-inline` 负责；本变更不重复实现、不改其渲染/弹窗/Blob 管理，也不映射/修改其既有窗格测试。

**对话框与页面。**
- `widgets/personnel_form_dialog.dart`：`showPersonnelFormDialog` 增加可选 `Future<EmployeeContractFilePick?> Function()? onPickPdf`（默认 `pickPdfFile`）；仅 `controller.mode == create` 渲染“首份劳动合同”区段（PDF 附件区含选择/上传状态/重试上传/重试识别/识别状态/可点击文件名预览；合同编号、期限类型、签订日期、开始日期、固定期限结束日期、月薪输入，键 `personnel-form-contract-no`、`personnel-form-contract-term-type`、`personnel-form-contract-signed-on`、`personnel-form-contract-starts-on`、`personnel-form-contract-ends-on`、`personnel-form-contract-salary`、`personnel-form-contract-select-file`、`personnel-form-contract-attachment-state`、`personnel-form-contract-retry-upload`、`personnel-form-contract-retry-recognition`，附件可点击文件名 key `personnel-form-contract-preview`）。对话框状态监听 controller 变化，在识别预填后把姓名/身份证号/电话及合同字段同步到 `TextEditingController`（与 controller 值不同时才赋值，不打断输入、不额外发请求）；创建按钮沿用“创建人员”，字段错误就近显示；编辑模式完全不含首份合同区段。
- `pandora_actions/lib/admin/pages/admin_personnel_page.dart._openCreate`：构造 `PersonnelFormController(repository: widget.repository, access: _access, contractRepository: widget.contractRepository)`；`showPersonnelFormDialog` 传入 `onPickPdf: widget.contractFilePicker`；成功后的初始密码交付、继续分配归属与列表/提醒刷新保持既有顺序；取消不影响已上传对象（由清理回收）。

### D6 权限、隐私与受影响测试/入口清单（仅既有测试文件扩展）

- 权限：`POST /api/users` 仍由 `UserOperations.requireAdministrator` 限管理员；待入职上传/识别要求 `mng:edit:ectr`（矩阵仅 ADMIN 为 mng）；不新增权限矩阵行，不向创始人/员工开放。
- 隐私：待入职上传/识别不记录识别字段、OCR 文本、薪资、身份证号或手机号到日志/审计快照；错误响应不回显对象 Key；共享预览只接收本地字节/受控加载函数，不暴露 OSS 地址。
- **受影响既有后端测试/入口（全部同批更新，不保留生产无合同旁路）**：
  - 生产入口：`UserDtos.CreateRequest`（record 组件加 `contract`，顺序 `username,realName,idCard,email,phone,mbti,contract`）；`UserService` 构造器/`create`（注入 `EmployeeOnboardingPort`，保留 `invalidateAuthorization()` 在写事务内执行；移除/更新直接构造无 onboarding 的旧构造器调用）；`UserController.create`；`EmployeeContractService` 实现端口并注入 `UserLifecycleLockPort`/`TransactionTemplate`，在事务内锁上传管理员行并复核对象；`EmployeeContractOperations`/`Attachments`（`requireObjectMatches` 补充 NOT_FOUND 映射）；`EmployeeContractCleanupService`（待入职分支锁同一管理员行后复核删除）；`AdminSetupController`/`AdminSetupService` 显式不改。
  - `pandora_server/src/com/pandora/server/tests/UserTest/UserServiceTest.java`：`setUp` 的 `new UserService(operations)`；`create(String)` helper；`createRequestCarriesNoPassword` 组件列表断言改为包含 `contract` 且无 password/birthday；全部 `new UserDtos.CreateRequest(...)` 创建/校验用例（`duplicateIdentityDistinguishesActiveAndDepartedWithoutCreatingUser`、`invalidMbtiNamesField`、`phoneIsTrimmedAndStoredAsText`、姓名长度/空白、`phoneBoundaryAtAllWriteEntries`、`identityAndEmailValidation`、`invalidMbti`、`blankMbtiOnCreateIsNull`、`createAndUpdateAcceptFiveRepresentativeNameLengths` 等）与直接 `new UserService(...)` 构造点（`listRequiresViewPermissionBeforeSearch`、`legacyListRequiresViewPermissionBeforeQuery`、`detailRequiresViewPermissionBeforeAffiliationRead`、`lifecycleWritesLockTargetUser`、`UserFactsAdapter` helper、`idCardBirthdayTodayUsesBusinessZone`、`profileUpdateDoesNotRepairDirtyAffiliation`、`resetPersistenceFailureDoesNotDeliverPassword`）注入测试 fake onboarding port，helper 构造合法 contract；不增加生产绕过。
  - 其它直接构造 `new UserService(...)` 的既有测试同批注入测试 fake onboarding port/更新 helper 并补合法合同与凭据 fixture（不恢复生产无合同旁路）：`UserTest/EmploymentDurationTest.java:60`、`UserTest/UserActiveCountTest.java:59`、`UserTest/UserActiveCountHttpTest.java:67`、`UserTest/UserSearchSqliteTest.java:132,179,244`。
  - `UserTest/UserControllerTest.java`：standalone 装配 `new UserService(...)` 注入 fake onboarding port；`userJson` helper 与 `duplicateIdentityReturnsOriginalUserIdWithoutCreatingAccount`、`invalidMbtiOnCreateIsRejectedOverHttp`、`unknownFieldsOnUserRequestsAreRejectedOverHttp` 的 `POST /api/users` 请求补合法 `contract`/凭据并保持原断言；补无合同/无效合同字段断言。
  - `UserTest/UserRequestJsonContractTest.java`：`CreateRequest` 形状/未知字段/生日拒绝断言覆盖新增 `contract`；`UserDepartmentTest/OrganizationPersonnelJsonTest.java`：禁用的组织/职位字段仍被拒绝、`contract` 合法。
  - `AdminAuditLogTest/AuditFailureMysqlTest.java`：`failedCreateUsesNullTargetIdWithoutFabrication` 的 3 处创建请求与失败夹具补合同；`AuditRedactionTest.java`：`rawRequestAndSensitiveFieldsAreAbsent`、`snapshotsOmitSecretsAndRawPayload` 创建 fixture 补合同并保持脱敏断言；`AuditTrailMysqlTest.java`：`mixedRolesAndChannelsAppendOneEach`、`profileOrganizationGoalActionsUseFixedCodes` 创建 fixture 补合同并按新增 `EMPLOYEE_CONTRACT_CREATE` 审计更新期望；`integration/TaskMergeCompositionMysqlTest.java`：`createUser` helper 补合同。
  - `UserTest/AdminSetupHttpMysqlTest.java`：扩展现有唯一 fresh isolated database 用例 `emptyApplicationRegistersWithFixedCode`，在既有成功注册后断言无需 `contract`、未创建合同/未走 `POST /api/users`；不新增并行注册成功测试方法，避免与初始空库断言冲突；`NotificationTest/ConditionalReadRevisionMysqlTest.java` 扩展 `userCreateAdvancesAuthorizationRevisionAtCommit` 覆盖创建成功后 authorization revision 递增。
  - 合同测试：`EmployeeContractHttpTest.java` 新增 `pendingUploadAndRecognitionWithoutUserId`、`pendingReceiptScopeAndRoleMatrix`、`pendingUploadSingleFileAndPdfLimits`、`createRejectsMissingOrInvalidContract`、`createSuccessLinksPendingObject`、`createConflictRollsBack`；其中真实提交/回滚/并发/识别非事务用例按方法级 `@Transactional(propagation = Propagation.NOT_SUPPORTED)` 执行（与既有 `EmployeeContractMysqlTest` 的 `auditFailureRollsBack`/`concurrentCreate`/`disableLocksBeforeCreate` 同法），并显式构造非事务夹具；`EmployeeContractMysqlTest.java` 新增 `createAtomicCommitsUserAndFirstContract`、`createAtomicRollbackLeavesNoUserOrContract`、`onboardingAuditFailureRollsBackBoth`、`sameReceiptConcurrentOnlyOneSucceeds`、`pendingCreateAndCleanupSerializeOnUploaderRowLock`（同样方法级 `NOT_SUPPORTED`，用可控同步点覆盖清理先删除后创建锁内拒绝与创建先提交后清理跳过删除两种顺序）；`EmployeeContractCleanupTest.java` 新增 `pendingGraceAndReferenceProtection`、`pendingDatabaseOrDeleteFailureKeepsObject`、`pendingDisabledContractReferenceProtectsObject`、`pendingCleanupLocksUploaderRowBeforeReferenceCheck`；`EmployeeContractOssTest.java` 新增 `pendingReceiptBindsActorScopeAndExpiry`、`pendingAndUserReceiptsAreNotInterchangeable`；`EmployeeContractBusinessDateTest.java`/`SecurityFileTest.java` 合同构造器补 `salary`。
  - 识别/模型替身注入：Spring 测试通过 `@TestConfiguration`/测试 bean 提供 fake `ContractOcrClient`，模型 HTTP 通过测试端点或替身注入，不调用外部模型 API；真实 native/runtime 中文 PDF 功能由基础变更在既有 `EmployeeContractHttpTest` 扩展并运行；`EmployeeContractHttpTest` 类级 `@Transactional` 下新增的非事务识别/提交用例显式 `@Transactional(propagation = Propagation.NOT_SUPPORTED)`。
- **受影响既有前端测试/入口**：`pandora_actions/test/admin/personnel/personnel_form_controller_test.dart`、`personnel_form_dialog_test.dart`、`personnel_models_test.dart`、`personnel_repository_default_test.dart`、`pandora_actions/test/api_admin/personnel/backend_personnel_repository_test.dart`、`admin_personnel_page_test.dart`、`backend_employee_contract_repository_test.dart`、`test/admin/personnel/support/fake_personnel_repository.dart`、`fake_employee_contract_repository.dart`；全部既有创建/表单/模型/适配器用例同步新 `PersonnelDraft.firstContract`、合同仓库 fake 与待入职上传/识别契约。
- 前端既有测试文件扩展方法：`personnel_form_controller_test.dart`：`新增人员必须上传合法 PDF 才可提交`、`上传识别后预填人员与首份合同且可修改`、`识别失败保留附件凭据与表单并可重试或手填提交`、`提交载荷包含首份合同字段规范化月薪与待入职凭据`、`合同字段与凭据错误回填并保留草稿`、`首份合同固定期限日期校验与无固定期限清空`、`重复身份证冲突保留表单与附件并展示复职入口`、`编辑资料不要求合同`、`首份合同本地预览不要求userId且关闭不丢草稿`、`替换或失败后关闭旧预览并清空入口`；`personnel_form_dialog_test.dart`：`新增表单显示首份合同区段并同步识别预填`、`选择/替换 PDF 上传失败与识别失败状态可见`、`编辑表单无首份合同区段`、`字段错误就近显示且保留输入`、`上传成功首份合同附件名可打开共享预览且不发附件请求`、`首份合同提交成功后附件预览切到已保存共享路径`；`backend_personnel_repository_test.dart`：`新增人员请求嵌套首份合同与待入职凭据`、`contract 字段错误映射到合同错误表`、`新增人员重复身份证映射在岗离职提示与复职入口`；`backend_employee_contract_repository_test.dart`：`待入职上传走 multipart 单 file`、`待入职识别发送凭据并解析六字段空值`；`admin_personnel_page_test.dart::新增成功后交付初始密码并保留继续分配`。不新增测试文件/测试类或 SPEC 检查器；已保存合同窗格预览/下载测试归 `preview-employee-contract-inline`，本变更不重复修改。

## Risks / Trade-offs

- **识别依赖**：复用基础变更已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime/`ocr_model`、glibc 业务镜像与 CD 运行包交付，以及现有原 `AI_MODEL` 模型通道。
- **预览接口衔接**：共享入口签名/关闭信号由 `preview-employee-contract-inline` 提供；本变更只在新员工表单以本地字节 + `closeSignal: controller` 调用同一入口，不复制渲染/弹窗/Blob 生命周期，不重复修改其既有窗格测试。
- **待入职 Key 清理竞态**：不依赖宽限期或 JVM 锁。待入职 Key 携带上传管理员 `actorId`，创建事务与清理事务复用现有 `UserLifecycleLockPort` 对同一 `app_user` 行取数据库写锁，锁覆盖到各自事务提交/回滚。创建事务在锁内复核 `requireObjectMatches` 后写用户/合同/审计；清理事务在 `REQUIRES_NEW`/`READ_COMMITTED` 事务内持同一锁二次查询 `existsByAttachmentObjectKey` 后删除对象。清理先完成时创建锁内复核对象不存在，以 `contract.uploadReceipt` 整单拒绝且不写任何行，因此无悬空引用；创建先提交时清理锁内看到引用并保留对象。`GRACE > TTL + OSS_BUDGET` 仍保留为第二道保护与既有启动校验，不再作为竞态唯一防线；若部署调大回执 TTL，仍须满足既有校验。
- **外部网络与事务**：识别端点独立无事务，沿用基础变更统一截止时间/逐字段容错/最小 OCR 契约。原事务外对象校验改为持上传管理员行锁事务内的一次 `requireObjectMatches`（受现有 OSS 有界超时约束），以换取对象删除与创建提交的原子互斥；事务内其余仅 DB/JPA/审计与 `invalidateAuthorization()` 的 revision 标记，锁按上传管理员已有用户行维度，目标新用户行由本事务建立。
- **缓存失效保留**：`UserService.create` 通过回调在可写事务内执行原私有 `invalidateAuthorization()`；若缺少事务会触发既有 `ConditionalReadRevisions` 保护异常，因此测试/实现需保持该调用在事务内，不因委托丢失。
- **凭据复用与重试**：同一 pending receipt 只能落一份合同；响应丢失后重试会因身份证/登录名或对象唯一失败，UI 保留输入并提示刷新/冲突；未引用对象由清理回收，不建草稿表。
- **测试事务边界**：既有测试类级 `@Transactional` 会掩盖真实提交/回滚/并发/无事务识别，新增对应用例按现有模式显式方法级 `@Transactional(propagation = NOT_SUPPORTED)` 并使用非事务夹具；受影响 User 请求构造器/夹具全面更新，避免编译失败或保留无合同旁路。
- **安全与隐私**：待入职上传/识别仅管理员；对象 Key/OCR 内容/识别字段不进入响应/日志；OCR 业务测试使用 fake/替身，真实 native/runtime 由基础变更既有测试扩展，不触达外部模型 API。
