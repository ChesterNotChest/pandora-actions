# Spec Delta

## ADDED Requirements

### Requirement: 不支持的请求媒体类型返回统一失败

当请求的 `Content-Type` 与服务端处理器可消费的媒体类型不匹配时，服务端 SHALL 返回 HTTP 400 的统一失败响应体：`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，并在 `error.fields.contentType` 中给出可读字段错误。响应 MUST NOT 包含异常类名、堆栈、SQL 信息或内部类路径；该请求 MUST NOT 执行业务写入或返回 500。

#### Scenario: 非 JSON 请求体在评论接口被拒绝

- **WHEN** 已认证用户向要求 JSON 请求体的 `POST /api/comments` 发送 `Content-Type: text/plain` 的正文
- **THEN** 返回 HTTP 400 统一响应体，`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，不含异常类名、堆栈或 SQL 细节，评论记录数不变

#### Scenario: 全局媒体类型异常处理器返回统一结构

- **WHEN** Web 切片中的 JSON 探针端点 `POST /test/body` 收到 `Content-Type: text/plain` 请求
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`、`error.fields.contentType` 存在，响应不包含异常类名、堆栈、SQL 信息或探针敏感常量
