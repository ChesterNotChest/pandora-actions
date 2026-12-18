# Design

## Context

当前 `AvatarController#uploadOwn` 与 `EmployeeContractController#upload` 使用 `@RequestPart("file") MultipartFile file` 接收单个文件，Spring 在存在多个同名或额外文件部分时仍会选出第一个并调用业务服务，导致 FILE-09 的重复/多文件 multipart 请求返回 200。`AvatarController#read` 与 `EmployeeContractController#attachment` 构造响应时设置了 Content-Type/Cache-Control/Content-Disposition/ETag，但没有设置 `X-Content-Type-Options: nosniff`，FILE-11 由此失败。

服务层 `AvatarService` 与 `EmployeeContractService`/`EmployeeContractAttachments` 分别负责真实图片/PDF 校验、大小限制、权限、OSS 写入与审计；它们不应感知 HTTP multipart 请求结构。修改不能改变这些既有业务合同，也不能绕过权限校验。

## Goals / Non-Goals

**Goals:**

- 两个上传入口只处理结构正确的单文件 multipart 请求；缺失/错误字段名沿用参数绑定失败返回 400，已认证请求的重复/额外文件部分在认证后、进入业务服务前以 400 拒绝，无效令牌仍返回 401。
- 两个下载入口的成功响应设置 `X-Content-Type-Options: nosniff`，并保留既有响应头、内容与权限语义。

**Non-Goals:**

- 不改变头像与合同的上传格式校验、尺寸/大小上限、对象 Key 命名、上传凭据、权限矩阵与审计语义。
- 不改变普通表单字段的兼容策略（仅约束文件部分的名称与数量）。
- 不修改头像/合同的主业务规格既有要求，也不引入全局响应头过滤器影响其他接口。

## Decisions

1. **新增控制器层共享的 multipart 文件部分形状校验。**
   - 新增一个 controller 包内的共享校验辅助（例如 `MultipartFileParts`），从当前 `HttpServletRequest` 的 `MultipartHttpServletRequest#getMultiFileMap()` 读取实际解析出的文件部分列表；要求文件部分总数恰好为 1，且唯一字段名为 `file`、文件对象非空。
   - 控制器保留 `@RequestPart("file") MultipartFile file` 必填绑定并新增 `HttpServletRequest request` 参数。缺失 `file` 或字段名不是 `file` 时，Spring 参数绑定阶段抛出 `MissingServletRequestPartException`，由现有 `GlobalExceptionHandler.handleMissingPart` 返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.file="请选择图片文件"`（合同入口沿用该既有文案，本变更不新增第二条缺失/错名分支）；此路径发生在控制器调用前。
   - 绑定成功后，控制器固定按以下顺序执行：① `UserFact actor = permissions.currentActor(token)` 认证解析；若令牌无效，按既有认证合同返回 401 `UNAUTHENTICATED`；② 调用共享 helper 校验 multipart 文件部分结构；③ 通过后才调用既有 Service。
   - helper 只检查 `MultipartHttpServletRequest#getMultiFileMap()`：要求文件部分总数恰好为 1 且唯一字段名为 `file`；出现重复同名 `file`、额外文件部分或多个文件部分时抛出 `ApiException.validation("file", "仅支持上传单个 file 文件部分")`，由现有 `ApiException`/`GlobalExceptionHandler` 映射为 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.file="仅支持上传单个 file 文件部分"`。helper 不处理缺失/错名情形（绑定阶段已失败）。
   - 优先级固定为：绑定失败（缺失/错名）→ 400；绑定成功但令牌无效 → 401；令牌有效但重复/额外文件部分 → 400（即使账号无业务权限，形状校验先于 Service，且不写 OSS/数据库/审计）；合法形状 + 无权限 → 由 Service 既有权限矩阵返回 403。合同入口既有权限矩阵下非管理员均为 403，可测试该优先级；头像入口现有 `MatrixRolePermissions` 对所有职位授予 `edit:user=slf`（本人可编辑），不存在天然无权限头像账号，因此头像只测试无效令牌 401 与正常账号重复/额外 400，不构造自定义权限仓储。
   - 选择控制器层 helper 而不是 Service 参数扩展：multipart 字段名与重复字段属于 HTTP 传输形状，Service 的既有签名与单文件业务校验保持稳定；选择按请求级校验而不是修改 Spring multipart 配置：需保留不同上传入口现有错误文案和权限行为，仅这两个入口需要收紧。

2. **在既有响应构造处显式设置 `X-Content-Type-Options: nosniff`。**
   - `AvatarController#read` 在 304 与 200 两个 `ResponseEntity` 分支都设置该头；`EmployeeContractController#attachment` 在成功 `ResponseEntity` 上设置该头。
   - 不新增全局 Filter：避免影响管理端静态页面、JSON API 与既有测试响应头契约；这两个是唯一的二进制文件下载响应，作用范围明确。
   - 保持现有 `Content-Type`、`Content-Disposition`、`Cache-Control`、`ETag` 和 StreamingResponseBody 行为，不缓存附件到内存。

3. **测试采用既有专用 HTTP 测试 + 安全测试端到端回归。**
   - 为两个上传入口分别增加 MockMvc 用例，覆盖缺失/错名字段（400 `VALIDATION_FAILED`/`fields.file`、无 OSS/数据库/审计写入及旧引用不变）与重复同名 `file`/`file`+其他文件字段（已认证 400/`fields.file`、无效令牌 401、无 OSS/数据库/审计写入、既有头像引用不变）；合同入口额外覆盖已认证无权限账号畸形请求返回 400 且不写入；合法形状由既有合法单文件上传用例对照（头像 `uploadSucceedsWithoutReviewState`/`clientLocationNeverSelectsObject`，合同 `uploadAndCreate`/`roleMatrix`/`realMultipartLimits`）。
   - 为头像 200/304 响应增加 nosniff 与 `Cache-Control`（private/no-cache）断言；合同附件的 nosniff 由 `SecurityFileTest#file11DownloadHeadersAndDisguisedContent` 验证，Content-Disposition 安全规范化由 `EmployeeContractHttpTest#historicalDownloadNameAndBytes` 验证，内容字节一致性由 `SecurityFileTest#file06AttachmentAllowed` 验证（`EmployeeContractHttpTest#historicalDownloadNameAndBytes` 同时断言 nosniff）。
   - 保持 `SecurityFileTest#file09SizeAndMultipartBoundaries`、`#file11DownloadHeadersAndDisguisedContent` 原断言不变，作为端到端证据；规划新增的专用测试同时覆盖缺失 `file`、错误字段名、重复同名与额外文件部分的结构化字段断言。

## Risks / Trade-offs

- 控制器层检查 `MultipartHttpServletRequest` 依赖容器/multipart 解析结果；规划新增的 MockMvc 用例覆盖重复同名/额外文件部分与缺失/错名字段，现有真实端口 `EmployeeContractHttpUploadTest#realMultipartLimits` 只验证大小上限与文件名回显，不单独验证真实容器下的重复 multipart；两入口与 Spring 标准 multipart 解析共用同一 helper，实现阶段仍需运行既有真实端口大小边界测试确认不回归。
- 多文件字段的错误文案复用现有 `fields.file` 键，客户端已有错误处理兼容；不新增错误码。
- 只在两个文件下载接口加 `nosniff`，若未来新增二进制下载入口需继续显式设置；本变更不扩大为全局安全头策略，避免静态资源 MIME 行为回归。
