# 后端安全测试问题清单

- 复测日期：2026-12-17
- 执行方式：隔离 MySQL 测试库 `pandora_test_security` + `PANDORA_MYSQL_TEST=true`，运行 `bash security/run-security.sh suite`、`static`、`sqlmap`、`report`
- 汇总：56 条用例中 **52 条通过、4 条失败、0 条阻塞**；详见 `security/security-report.md`。
- 说明：本清单记录当前仍存在的生产基线差异与已解决事项，不修改生产代码；完整逐项结果见 `security/security-report.md`。

## 一、仍存在的测试失败/基线差异

### 1. SQL-12 超大分页参数触发 500

- 用例：SQL-12（分页、数字与日期参数边界）
- 测试方法：`SecuritySqlInjectionTest#sql12PaginationNumberAndDate`
- 现象：`GET /api/tasks?page=2147483647` 返回 HTTP 500 `INTERNAL_ERROR`，日志中为 `InvalidDataAccessApiUsageException`（分页偏移/取值超限未被参数校验拦截）。
- 预期：按参数校验契约返回 4xx 或安全处理，不应出现 500、整数溢出或异常大查询。
- 影响：可被普通认证用户用于触发服务端 500 错误，属于输入边界健壮性问题。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecuritySqlInjectionTest#sql12PaginationNumberAndDate test`
- 复测结果：重跑仍失败；该用例已改为收集全部子断言后统一报告，其他分页/日期/路径子场景均已执行并符合预期。

### 2. SQL-13 错误 Content-Type 请求触发 500

- 用例：SQL-13（畸形 JSON、未知字段、错误 Content-Type、超长输入）
- 测试方法：`SecuritySqlInjectionTest#sql13MalformedRequests`
- 现象：向 `POST /api/comments` 发送 `Content-Type: text/plain` 请求时返回 HTTP 500 `INTERNAL_ERROR`，对应 `HttpMediaTypeNotSupportedException` 未被统一异常处理转换为 4xx。
- 预期：返回 4xx（如 400/415），无 500、堆栈或 SQL 信息泄露。
- 影响：普通客户端错误请求可触发服务端 500，错误边界不完整。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecuritySqlInjectionTest#sql13MalformedRequests test`
- 复测结果：重跑仍失败；该用例已改为收集全部子断言后统一报告，后续未知字段、重复键、超长任务名/评论子场景均已执行并符合预期。

### 3. FILE-11 文件下载响应缺少 `X-Content-Type-Options: nosniff`

- 用例：FILE-11（下载响应头与伪装主动内容拒绝）
- 测试方法：`SecurityFileTest#file11DownloadHeadersAndDisguisedContent`
- 现象：头像下载响应已返回 `image/png`，但 `X-Content-Type-Options` 响应头为空（`null`）；合同附件下载同样未设置该头。
- 预期：头像与合同下载响应均应设置 `X-Content-Type-Options: nosniff`，避免浏览器 MIME 嗅探主动内容。
- 影响：下载接口缺少防 MIME 嗅探保护（文件格式本身已做真实内容校验，但响应头基线缺失）。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file11DownloadHeadersAndDisguisedContent test`
- 复测结果：重跑仍失败于头像与合同附件的 nosniff 断言；该用例已改为收集全部子断言后统一报告，合同文件名安全规范化、Content-Disposition、响应体不泄露存储前缀、伪装 HTML/SVG/PDF 拒绝等其他子断言均已执行并通过。

### 4. FILE-09 重复/多文件 multipart 字段未被拒绝

- 用例：FILE-09（大小边界与 multipart 畸形/容器上限）
- 测试方法：`SecurityFileTest#file09SizeAndMultipartBoundaries`
- 现象：向头像上传入口提交两个同名 `file` multipart 部分时返回 HTTP 200（服务端只取其一并成功上传），未返回 4xx；合同入口同时提交 `file` 与其他文件字段也返回 200。
- 预期：重复文件字段、多文件字段等畸形 multipart 请求应明确返回 4xx，不产生存储/数据库残留。
- 影响：畸形 multipart 结构被接受，虽只使用单个文件，但不符合计划中的严格请求边界预期；属于已知的重复 multipart 基线差异。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file09SizeAndMultipartBoundaries test`
- 复测结果：重跑仍失败于重复头像字段与多文件合同字段的 200 响应及相应存储残留断言；该用例已改为收集全部子断言后统一报告，0/1 字节、上限边界、缺失文件字段与真实 HTTP 容器 21MB/22MB 上限子场景均已执行并通过。

## 二、已解决与已对齐事项

### SQL-09 只读扫描封装修复与重新取证

- 修复 `security/run_sqlmap_readonly.py`：任何 sqlmap 非零退出、连接/目标阻断输出、超时或封装异常均按 blocked（退出码 2）写入摘要；仅全部清单端点 sqlmap 返回 0 且无注入标记时返回 clean 0；证据目录在首次写日志前创建并保证异常时也输出 `summary.json`/`summary.md`。
- 在隔离 MySQL 测试库和本机 `127.0.0.1:18080` 测试服务上重新执行只读扫描：**clean，退出码 0**；8 个清单端点基线均返回 200，未发现可利用注入标记。
- 脱敏日志使用 `security/evidence/sqlmap/sqlmap-*.txt` 随仓库保留（不再被根 `.gitignore` 的 `*.log` 忽略），`summary.json`/`summary.md` 已更新。

### AUTH-10 刷新语义与正式规格对齐

- 按 `backend--user` 正式规格修正 `SecurityAuthTest#auth10TokenFormatAndRefresh`：刷新后 `refreshToken` 保持同值且可继续刷新，新访问凭据生效、过期旧访问凭据不被复活；两个并发刷新均成功并返回同值 `refreshToken` 与各自可用新访问令牌；退出后记录的全部访问令牌和刷新凭据均失效。已通过。

### ACL-14 删除幂等语义与覆盖补齐

- 按 `backend--notification` 正式规格修正 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied`：非收件人标未读被拒；非收件人删除返回 200 幂等无操作；对通知事件行与全部 `notification_user` 行前后快照完全不变、两个响应均不泄露正文、A 的详情/列表/未读数及审计计数不变。已通过。

### ACL-16 跨部门关联合同对齐

- 按 `backend--task-user` 正式规格修正 `SecurityAccessTest#acl16TaskFieldTampering`：跨部门关联人请求被接受且任务与 `task_user` 关系真实保留，不再手工删除掩盖；同时验证伪造 id/creatorId/responsibleUserId/status/reviewerUserId 不改变归属、负责人、状态或审核资格。已通过。

### 其他覆盖增强

- 补齐 ACL-03/11/12/13/15/17/19、FILE-06/08/10、SQL-04/10 的审计、通知/关系、列表/未读数、文件名规范化、不覆盖/无残留、伪造对象键隔离、日志/密码泄露及可检索字段回读等断言；AUTH-08 补充账号锁定不可通过换来源绕过。
- SQL-12/SQL-13/FILE-09/FILE-11 已改为子断言统一收集执行，单个失败不再阻止同用例其他子场景运行；重新执行套件后统计为 JUnit 55 条中 51 通过/4 失败/0 跳过，报告 56 条中 52 通过/4 失败/0 阻塞。
