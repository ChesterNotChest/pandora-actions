# Proposal

## Why

安全测试 FILE-09、FILE-11 暴露了文件接口的两类边界缺口：头像与合同上传入口会接受重复同名文件部分或额外文件部分并返回 200，下载响应缺少 `X-Content-Type-Options: nosniff`。需要在保持既有文件权限、格式与大小校验不变的前提下，收紧 multipart 结构与补充下载安全响应头。

## What Changes

- 头像与劳动合同上传入口只接受恰好一个名为 `file` 的 multipart 文件部分；缺失 `file` 或字段名错误在参数绑定阶段返回 400 `VALIDATION_FAILED`（`error.fields.file`）；已通过认证与参数绑定的请求若存在同名重复、多文件部分或附带其他文件部分，由入口校验返回 400 `VALIDATION_FAILED`（`error.fields.file`），无效令牌沿用 401；上述拒绝不写入 OSS、不新增或修改数据库与审计记录。
- 头像读取（200 与 304）和劳动合同附件流式下载响应设置 `X-Content-Type-Options: nosniff`，保留既有 `Content-Type`、`Content-Disposition`、缓存与访问控制，不暴露对象 Key。
- 增加/调整对应回归测试与安全测试，使 FILE-09、FILE-11 通过。

## Capabilities

### New Capabilities

- 无

### Modified Capabilities

- `backend--user`: 新增头像上传单文件部分约束与头像读取禁止 MIME 嗅探响应头要求。
- `backend--employee-contract`: 新增合同上传单文件部分约束与合同附件下载禁止 MIME 嗅探响应头要求。

## Impact

- 控制器与服务入口：`AvatarController`、`EmployeeContractController` 及共享 multipart 请求结构校验辅助。
- 文件下载响应头：头像读取与合同附件响应。
- 测试：`SecurityFileTest`、`AvatarHttpTest`、`EmployeeContractHttpTest`。
- 不修改 OSS 访问权限、文件存储 Key 生成规则、上传凭据、大小/格式校验、数据库迁移或外部依赖。
