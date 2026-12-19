# 后端安全测试问题清单

- 复测日期：2026-12-18
- 执行方式：隔离 MySQL 测试库 `pandora_test_pr150_cleanup` + `PANDORA_MYSQL_TEST=true`；`SecurityAuthTest`、`SecurityAccessTest`、`SecurityFileTest` 复用 Jenkins #158 未受本次修改影响的 Surefire 结果，`SecuritySqlInjectionTest` 受影响方法在独立隔离库定向复测；运行 `static`、`sqlmap` 既有证据保留并执行 `report`
- 汇总：56 条用例中 **54 条通过、2 条失败、0 条阻塞**；详见 `security/security-report.md`。
- 说明：本清单记录当前仍存在的生产基线差异与已解决事项，不修改生产代码；完整逐项结果与证据来源见 `security/security-report.md`。

## 2026-12-20 归档补记

FILE-09、FILE-11 已由 PR #149 修复并合入 dev，后续隔离 MySQL 回归 32 项全部通过，包含 SecurityFileTest 11 项。记录见 `openspec/changes/archive/2026-12-18-fix-security-file-boundaries/tasks.md` 和 `review.md`。以下保留原报告的问题与修复前证据。

## 一、原报告发现的测试失败/基线差异（已闭合）

### 1. FILE-11 文件下载响应缺少 `X-Content-Type-Options: nosniff`

- 用例：FILE-11（下载响应头与伪装主动内容拒绝）
- 测试方法：`SecurityFileTest#file11DownloadHeadersAndDisguisedContent`
- 现象：头像下载响应已返回 `image/png`，但 `X-Content-Type-Options` 响应头为空（`null`）；合同附件下载同样未设置该头。
- 预期：头像与合同下载响应均应设置 `X-Content-Type-Options: nosniff`，避免浏览器 MIME 嗅探主动内容。
- 影响：下载接口缺少防 MIME 嗅探保护（文件格式本身已做真实内容校验，但响应头基线缺失）。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file11DownloadHeadersAndDisguisedContent test`
- 复测结果：Jenkins #158 仍失败于头像与合同附件的 nosniff 断言；该用例已收集全部子断言统一报告，合同文件名安全规范化、Content-Disposition、响应体不泄露存储前缀、伪装 HTML/SVG/PDF 拒绝等其他子断言均已执行并通过。该项由文件边界修复 Change/PR149 承接，本次未改测试后未重跑。

### 2. FILE-09 重复/多文件 multipart 字段未被拒绝

- 用例：FILE-09（大小边界与 multipart 畸形/容器上限）
- 测试方法：`SecurityFileTest#file09SizeAndMultipartBoundaries`
- 现象：向头像上传入口提交两个同名 `file` multipart 部分时返回 HTTP 200（服务端只取其一并成功上传），未返回 4xx；合同入口同时提交 `file` 与其他文件字段也返回 200。
- 预期：重复文件字段、多文件字段等畸形 multipart 请求应明确返回 4xx，不产生存储/数据库残留。
- 影响：畸形 multipart 结构被接受，虽只使用单个文件，但不符合计划中的严格请求边界预期；属于已知的重复 multipart 基线差异。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file09SizeAndMultipartBoundaries test`
- 复测结果：Jenkins #158 仍失败于重复头像字段与多文件合同字段的 200 响应及相应存储残留断言；该用例已收集全部子断言统一报告，0/1 字节、上限边界、缺失文件字段与真实 HTTP 容器 21MB/22MB 上限子场景均已执行并通过。该项由文件边界修复 Change/PR149 承接，本次未改测试后未重跑。

## 二、已解决与已对齐事项

### SQL-12 超大分页参数触发 500

- 按 `fix-security-http-boundaries` 接入共享 `Paging.requireSafeOffset`/`beyondIntOffset`：所有整型分页入口（含任务归档 `TaskOperations.archived`）在发起分页查询前拒绝溢出偏移并返回 HTTP 400 `VALIDATION_FAILED`/`fields.page`；既有长整型短路端点显式返回空页 `last=true`。
- 本次在隔离测试库定向复测 `SecuritySqlInjectionTest#sql12PaginationNumberAndDate` 与 `#sql12OversizedTaskPageRejected`，均通过；不再返回 500 或泄露 SQL/堆栈。

### SQL-13 错误 Content-Type 请求触发 500

- 按 `fix-security-http-boundaries` 在 `GlobalExceptionHandler` 映射 `HttpMediaTypeNotSupportedException` 为 HTTP 400 `VALIDATION_FAILED`/`fields.contentType`，仅记录媒体类型摘要。
- 本次在隔离测试库定向复测 `SecuritySqlInjectionTest#sql13MalformedRequests` 与 `#sql13WrongContentTypeStructured400`，均通过；畸形 JSON、未知字段、重复键、超长输入等子场景保持通过。

### SQL-10 全量测试库分页定位修正

- `SecuritySqlInjectionTest#sql10StoredFieldSecondOrder` 不再假设新创建标签、被更新部门及新建团队位于全局列表第一页；改为按既有正常分页逐页查找并保留 SQL 注入文本完整回读、`assertNoSqlDetails` 与业务排序断言，不清理共享测试库、不减少原断言。
- Jenkins #158 失败记录为修复前证据；本次在独立隔离库定向复测 `sql10StoredFieldSecondOrder` 通过。

### SQL-09 只读扫描封装修复与重新取证

- 修复 `security/run_sqlmap_readonly.py`：任何 sqlmap 非零退出、连接/目标阻断输出、超时或封装异常均按 blocked（退出码 2）写入摘要；仅全部清单端点 sqlmap 返回 0 且无注入标记时返回 clean 0；证据目录在首次写日志前创建并保证异常时也输出 `summary.json`/`summary.md`。
- 在隔离 MySQL 测试库和本机 `127.0.0.1:18080` 测试服务上重新执行只读扫描：**clean，退出码 0**；8 个清单端点基线均返回 200，未发现可利用注入标记。
- 脱敏日志使用 `security/evidence/sqlmap/sqlmap-*.txt` 随仓库保留（不再被根 `.gitignore` 的 `*.log` 忽略），`summary.json`/`summary.md` 已更新。

### AUTH-10 刷新语义与正式规格对齐

- 按 `backend--user` 正式规格修正 `SecurityAuthTest#auth10TokenFormatAndRefresh`：刷新后 `refreshToken` 保持同值且可继续刷新，新访问凭据生效、过期旧访问凭据不被复活；两个并发刷新均成功并返回同值 `refreshToken` 与各自可用新访问令牌；退出后记录的全部访问令牌和刷新凭据均失效。Jenkins #158 复用结果通过。

### ACL-14 删除幂等语义与覆盖补齐

- 按 `backend--notification` 正式规格修正 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied`：非收件人标未读被拒；非收件人删除返回 200 幂等无操作；对通知事件行与全部 `notification_user` 行前后快照完全不变、两个响应均不泄露正文、A 的详情/列表/未读数及审计计数不变。Jenkins #158 复用结果通过。

### ACL-16 跨部门关联合同对齐

- 按 `backend--task-user` 正式规格修正 `SecurityAccessTest#acl16TaskFieldTampering`：跨部门关联人请求被接受且任务与 `task_user` 关系真实保留，不再手工删除掩盖；同时验证伪造 id/creatorId/responsibleUserId/status/reviewerUserId 不改变归属、负责人、状态或审核资格。Jenkins #158 复用结果通过。

### 其他覆盖增强

- 补齐 ACL-03/11/12/13/15/17/19、FILE-06/08/10、SQL-04/10 的审计、通知/关系、列表/未读数、文件名规范化、不覆盖/无残留、伪造对象键隔离、日志/密码泄露及可检索字段回读等断言；AUTH-08 补充账号锁定不可通过换来源绕过。
- SQL-12/SQL-13/FILE-09/FILE-11 已改为子断言统一收集执行，单个失败不再阻止同用例其他子场景运行；本次基于 Jenkins #158 与受影响用例新结果生成报告，56 条用例中 54 通过/2 失败/0 阻塞（FILE-09、FILE-11 仍失败）。
