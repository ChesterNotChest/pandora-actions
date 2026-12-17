# Spec Delta

## ADDED Requirements

### Requirement: 合同上传只接受单个文件部分

劳动合同上传入口 SHALL 只接受恰好一个 multipart 文件部分，且字段名 MUST 为 `file`。缺失 `file` 或字段名不是 `file` 时，沿用参数绑定失败返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.file`）；已认证请求通过绑定后若存在重复同名 `file`、其他或额外文件部分，服务端 SHALL 在认证通过后、业务服务前返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.file`），无效令牌沿用 401 认证失败。上述拒绝 SHALL NOT 写入 OSS、签发上传凭据、记录成功审计或新增合同。合法单文件上传合同不变。

#### Scenario: 缺失或错误字段名沿用绑定失败

- **WHEN** 管理员向 `POST /api/users/{userId}/employee-contract-uploads` 提交缺少 `file` 部分或仅有其他字段名文件部分的 multipart 请求
- **THEN** 返回 HTTP 400、`error.code=VALIDATION_FAILED` 且 `error.fields.file` 存在，不新增 OSS 对象、上传凭据、成功审计或合同记录

#### Scenario: 重复或多余文件部分在认证后被拒绝

- **WHEN** 管理员向 `POST /api/users/{userId}/employee-contract-uploads` 提交两个同名 `file` 文件部分，或同时提交 `file` 与其他文件字段
- **THEN** 返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.file` 存在，不新增 OSS 对象、合同记录或成功上传审计，响应不含 `uploadReceipt` 或对象 Key；无效令牌的同一请求返回 401 且不写入

#### Scenario: 合法单文件上传保持成功

- **WHEN** 管理员提交恰好一个名为 `file` 的合法 PDF 文件部分
- **THEN** 返回 HTTP 200 与既有大小/文件名受控上传凭据，后续创建合同成功，权限与大小上限不变

### Requirement: 合同附件下载响应禁止 MIME 嗅探

劳动合同附件流式下载成功响应 SHALL 设置 `X-Content-Type-Options: nosniff`，并保持 `Content-Type: application/pdf`、安全规范化的 `Content-Disposition: attachment`、无存储 Key 与对象内容一致；访问控制仍要求当前授权管理员。

#### Scenario: 合同附件下载带 nosniff 与受控响应头

- **WHEN** 有权限管理员请求 `GET /api/users/{userId}/employee-contracts/{contractId}/attachment`
- **THEN** 返回 HTTP 200、Content-Type 为 application/pdf、Content-Disposition 为 attachment 且文件名安全规范化、`X-Content-Type-Options: nosniff` 存在，正文为所选合同附件字节且响应不含对象 Key 或存储路径
