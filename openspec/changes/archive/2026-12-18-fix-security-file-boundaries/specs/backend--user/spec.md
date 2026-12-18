# Spec Delta

## ADDED Requirements

### Requirement: 头像上传只接受单个文件部分

本人头像上传入口 SHALL 只接受恰好一个 multipart 文件部分，且字段名 MUST 为 `file`。缺失 `file` 或字段名不是 `file` 时，沿用参数绑定失败返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.file`）；已认证请求通过绑定后若存在重复同名 `file`、其他或额外文件部分，服务端 SHALL 在认证通过后、业务服务前返回 HTTP 400 `VALIDATION_FAILED`（`error.fields.file`），无效令牌沿用 401 认证失败。上述拒绝 SHALL NOT 写入 OSS、改变原头像引用/用户记录或返回存储 Key。合法单文件上传不变。

#### Scenario: 缺失或错误字段名沿用绑定失败

- **WHEN** 已认证用户向 `POST /api/profile/avatar` 提交缺少 `file` 部分或仅有其他字段名文件部分的 multipart 请求
- **THEN** 返回 HTTP 400、`error.code=VALIDATION_FAILED` 且 `error.fields.file` 存在，不写入 OSS、原头像引用与用户记录不变

#### Scenario: 重复或多余文件部分在认证后被拒绝

- **WHEN** 已认证用户向 `POST /api/profile/avatar` 提交两个同名 `file` 文件部分，或同时提交 `file` 与其他文件字段
- **THEN** 返回 HTTP 400 `VALIDATION_FAILED` 且 `error.fields.file` 存在，不新增 OSS 对象、原头像引用与用户记录不变，响应不含对象 Key 或存储路径；无效令牌的同一请求返回 401 且不写入

#### Scenario: 合法单文件上传保持成功

- **WHEN** 已认证用户提交恰好一个名为 `file` 的合法 PNG 文件部分
- **THEN** 返回 HTTP 200 与既有受控 `avatarUrl`，按既有校验/归一化更新本人头像，保持无审核态合同

### Requirement: 头像响应禁止 MIME 嗅探

头像读取入口的成功响应（含条件读取 200 与 304）SHALL 设置响应头 `X-Content-Type-Options: nosniff`。200 响应 SHALL 保持 `Content-Type: image/png`、私有无缓存与版本 ETag，且响应体不包含对象 Key 或存储路径；认证、权限与不存在语义保持不变。

#### Scenario: 头像 200 与 304 响应带 nosniff

- **WHEN** 有查看权限的已认证用户读取头像得到 200，并携带返回的 ETag 再次读取得到 304
- **THEN** 两次响应均含 `X-Content-Type-Options: nosniff`；200 的 Content-Type 为 image/png 且不泄露对象 Key/存储路径，304 无正文且保持版本 ETag
