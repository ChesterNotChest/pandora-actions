# 后端安全测试问题清单

- 测试日期：2026-12-16
- 执行方式：隔离 MySQL 测试库 `pandora_test_security` + `PANDORA_MYSQL_TEST=true`，运行 `bash security/run-security.sh suite`、`static`、`sqlmap`
- 汇总：56 条用例中 **50 条通过、6 条失败、0 条阻塞**；详见 `security/security-report.md`。
- 说明：本清单记录测试中发现的失败项、契约差异与已解决事项，不修改生产代码；完整逐项结果见 `security/security-report.md`。

## 一、测试失败/基线差异

### 1. SQL-12 超大分页参数触发 500

- 用例：SQL-12（分页、数字与日期参数边界）
- 测试方法：`SecuritySqlInjectionTest#sql12PaginationNumberAndDate`
- 现象：`GET /api/tasks?page=2147483647` 返回 HTTP 500 `INTERNAL_ERROR`，日志中为 `InvalidDataAccessApiUsageException`（分页偏移/取值超限未被参数校验拦截）。
- 预期：按参数校验契约返回 4xx 或安全处理，不应出现 500、整数溢出或异常大查询。
- 影响：可被普通认证用户用于触发服务端 500 错误，属于输入边界健壮性问题。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecuritySqlInjectionTest#sql12PaginationNumberAndDate test`
- 复测结果：重跑仍失败。

### 2. SQL-13 错误 Content-Type 请求触发 500

- 用例：SQL-13（畸形 JSON、未知字段、错误 Content-Type、超长输入）
- 测试方法：`SecuritySqlInjectionTest#sql13MalformedRequests`
- 现象：向 `POST /api/comments` 发送 `Content-Type: text/plain` 请求时返回 HTTP 500 `INTERNAL_ERROR`，对应 `HttpMediaTypeNotSupportedException` 未被统一异常处理转换为 4xx。
- 预期：返回 4xx（如 415/400），无 500、堆栈或 SQL 信息泄露。
- 影响：普通客户端错误请求可触发服务端 500，错误边界不完整。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecuritySqlInjectionTest#sql13MalformedRequests test`
- 复测结果：重跑仍失败。

### 3. FILE-11 文件下载响应缺少 `X-Content-Type-Options: nosniff`

- 用例：FILE-11（下载响应头与伪装主动内容拒绝）
- 测试方法：`SecurityFileTest#file11DownloadHeadersAndDisguisedContent`
- 现象：头像下载响应已返回 `image/png`，但 `X-Content-Type-Options` 响应头为空（`null`）；合同附件下载同样未设置该头。
- 预期：头像与合同下载响应均应设置 `X-Content-Type-Options: nosniff`，避免浏览器 MIME 嗅探主动内容。
- 影响：下载接口缺少防 MIME 嗅探保护（文件格式本身已做真实内容校验，但响应头基线缺失）。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file11DownloadHeadersAndDisguisedContent test`
- 复测结果：重跑仍失败（断言位于头像下载响应头检查）。

### 4. FILE-09 重复/多文件 multipart 字段未被拒绝

- 用例：FILE-09（大小边界与 multipart 畸形/容器上限）
- 测试方法：`SecurityFileTest#file09SizeAndMultipartBoundaries`
- 现象：向头像上传入口提交两个同名 `file` multipart 部分时返回 HTTP 200（服务端只取其一并成功上传），未返回 4xx。
- 预期：重复文件字段、多文件字段等畸形 multipart 请求应明确返回 4xx，不产生存储/数据库残留。
- 影响：畸形 multipart 结构被接受，虽只使用单个文件，但不符合计划中的严格请求边界预期；属于已知的重复 multipart 基线差异。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest#file09SizeAndMultipartBoundaries test`
- 复测结果：重跑仍失败（失败于重复 `file` 字段请求的 200 响应）。

### 5. ACL-14 非收件人删除通知返回 200（幂等无操作）

- 用例：ACL-14（B 不能标未读或删除 A 的通知）
- 测试方法：`SecurityAccessTest#acl14NotificationUnreadDeleteDenied`
- 现象：B 调用 `PUT /api/notifications/{id}/unread` 被正确拒绝，但 B 调用 `DELETE /api/notifications/{id}` 返回 HTTP 200；实现按“个人删除幂等”语义对无收件关系请求成功无操作，A 的收件关系、`read_at`、`deleted_at` 均保持不变，响应未泄露通知正文。
- 预期：按已批准测试计划，非收件人调用标未读/删除均应被拒（403/404）。
- 影响：无数据泄露或越权修改，但与测试计划的拒绝断言不一致，属于接口合同与安全测试预期差异，需要确认是否调整计划断言或接口合同。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAccessTest#acl14NotificationUnreadDeleteDenied test`
- 复测结果：重跑仍失败（删除请求返回 200；数据未被修改）。

### 6. AUTH-10 刷新凭据不轮换，与测试计划“刷新轮换后旧凭据被拒”断言不一致

- 用例：AUTH-10（令牌格式、通道隔离、刷新轮换与并发刷新）
- 测试方法：`SecurityAuthTest#auth10TokenFormatAndRefresh`
- 现象：刷新接口返回的 `refreshToken` 与登录时相同；既有规格 `openspec/specs/backend--user/test-plan.md` 明确“刷新凭据本身保持同值，新访问记录写入摘要”，因此“刷新轮换后旧刷新凭据重放被拒”的前提在当前实现中不存在。
- 预期（计划断言）：刷新令牌轮换后旧刷新凭据重放被拒并撤销会话族。
- 影响：当前实现符合既有 `backend--user` 规格，但与本次测试计划 AUTH-10 的断言冲突；需要评审确认侧重点并决定是否修订 AUTH-10 断言（按 Anvil 规则需重新独立复审 test-plan），不能直接静默弱化。
- 复现：`PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAuthTest#auth10TokenFormatAndRefresh test`
- 复测结果：重跑仍失败于“`newRefresh` 应与 `refresh` 不同”的轮换断言。

## 二、已解决事项：SQL-09 只读扫描（原阻塞项已解除）

- 安装工具：官方 `sqlmap` 1.10.12（通过 `pip install --user` 安装，可执行文件位于 `C:\Users\28637\AppData\Roaming\Python\Python312\Scripts\sqlmap.exe`）。
- 执行方式：在隔离 MySQL 测试库 `pandora_test_security` 上启动本机 `127.0.0.1:18080` 测试服务，注册合成管理员并准备可见的合成客户、任务、日志和通知；使用 `SECURITY_SQLMAP_USER=... SECURITY_SQLMAP_PASSWORD=... bash security/run-security.sh sqlmap` 执行固定只读清单扫描。
- 结果：**clean，退出码 0**；8 个清单端点基线均返回 200，sqlmap 日志未见可利用注入标记。
- 说明：SQL-09 原阻塞原因（本机无 sqlmap）已解除，不再计入阻塞项；完整报告当前为 **50 通过、6 失败、0 阻塞**。
- 证据：`security/evidence/sqlmap/summary.json`、`security/evidence/sqlmap/summary.md` 与 `security/evidence/sqlmap/sqlmap-*.log`。
