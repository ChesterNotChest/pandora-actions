# Spec Delta

## ADDED Requirements

### Requirement: 分页偏移溢出不得导致服务端错误

服务端 SHALL 用长整型计算分页偏移 `(long) page * size`。对使用 JPA `PageRequest` 或等价整型偏移接口且 `offset > Integer.MAX_VALUE` 的请求，服务端 SHALL 在发起分页查询前返回 HTTP 400 `VALIDATION_FAILED`，由 `error.fields.page` 指明页码无效。已使用长整型短路的既有端点 SHALL 在 `offset >= total` 或 `offset > Integer.MAX_VALUE` 时返回既有 HTTP 200 空分页响应（`items` 为空、`last=true`），不得改为 400 或调用整型偏移分页查询。任何端点 MUST NOT 因偏移溢出返回 500；合法范围内的分页结果、`total` 与 `last` 保持不变。

#### Scenario: 任务列表超大页码被拒绝

- **WHEN** 已认证用户请求 `GET /api/tasks?page=2147483647&size=20`
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，`error.fields.page` 非空；不返回 500、堆栈或 SQL 细节，任务数据不变

#### Scenario: 页码与页大小乘积溢出被拒绝

- **WHEN** 已认证用户请求 `GET /api/tasks?page=2147483647&size=2147483647`
- **THEN** 返回 HTTP 400、`success=false`、`data=null`、`error.code=VALIDATION_FAILED`，`error.fields.page` 非空；不返回 500、堆栈或 SQL 细节，任务数据不变

#### Scenario: 其余整型分页入口拒绝溢出偏移

- **WHEN** 已认证用户请求部门列表、团队列表、人员表格列表、劳动合同列表、组织归档列表、任务归档列表、任务历史列表或候选任务列表，并提交使 `(long) page * size > Integer.MAX_VALUE` 的 `page`/`size`
- **THEN** 各入口在发起分页查询前返回 HTTP 400（服务层调用为 `VALIDATION_FAILED`）且 `error.fields.page` 指明页码无效，不返回 500、堆栈或 SQL 细节，数据不变

#### Scenario: 既有越界空分页端点保持成功响应

- **WHEN** 在已按长整型判断越界并返回空分页的客户对接列表请求 `page=2147483647&size=20`（总数小于偏移）
- **THEN** 仍返回 HTTP 200、原 `total`、空 `items`、回显 `page`/`size` 且 `last=true`，不改为 500 或 400

#### Scenario: 短路分页端点在超大总数下仍安全空分页

- **WHEN** 评论、日志、标签、审计日志、客户、客户任务、客户用户、目标、通知或客户对接等已使用长整型短路的端点，其过滤后总数大于 `offset > Integer.MAX_VALUE`
- **THEN** 返回成功空分页（`items` 为空且 `last=true`），保持既有 HTTP 200/成功结果，不调用整型偏移分页查询、不抛出 `ArithmeticException` 或返回 500
