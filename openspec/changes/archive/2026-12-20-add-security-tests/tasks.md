# Tasks

## 1. 安全测试基础设施与运行入口

- [X] 1.1 建立 `pandora_server/src/com/pandora/server/tests/SecurityTest/` 四类测试的公共夹具：独立 MySQL 测试库连接、合成账号/客户/任务/通知/文件清理、真实登录会话与合成令牌的隔离约定（SecurityAuthTest 不导入令牌替身，其余类只用合成令牌），用 `mvn -f pandora_server/pom.xml -DskipTests test-compile` 验证测试源码可编译。
- [X] 1.2 实现 `security/run-security.sh` 的 `suite`、`static`、`sqlmap`、`report` 子命令骨架、固定参数/退出码 0/1/2、证据与日志目录隔离；用 `bash security/run-security.sh --help` 及无参数调用核对用法和退出码，不执行真实测试。
- [X] 1.3 编写 `security/README.md` 运行前置条件、隔离测试库/环境变量、命令、证据位置与脱敏约束，核对文档中包含 `Pandora后端安全测试方案.md` 的 56 条用例运行入口说明。

## 2. AUTH 认证与会话测试

- [X] 2.1 实现 `SecurityAuthTest` 的 AUTH-01～07 方法（真实登录、`/api/auth/me`、错误口令、缺令牌、员工管理端登录、退出撤销访问/刷新、过期访问令牌），执行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAuthTest test` 并记录结果。
- [X] 2.2 实现 `SecurityAuthTest` 的 AUTH-08～13 方法（账号/来源锁定与恢复、账号枚举耗时对照、畸形头与令牌通道/刷新轮换并发、停用/角色变更会话失效、改密重认证与重置权限、管理员初始化一次性），执行同一命令验证 AUTH 全类。

## 3. ACL 资源权限测试

- [X] 3.1 实现 `SecurityAccessTest` 的 ACL-01～07 方法（任务/客户对接/通知读取隔离、无权审核、授权撤销、通知标读、跨客户记录 ID），执行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityAccessTest test` 记录结果。
- [X] 3.2 实现 `SecurityAccessTest` 的 ACL-08～11 方法（团队与部门范围、客户字段投影、可读不可编辑关联人、更换审核人后原审核人被拒），执行同一命令验证。
- [X] 3.3 实现 `SecurityAccessTest` 的 ACL-12～19 方法（日志读写与 creatorId 伪造、评论写入、通知删除/标未读、客户管理/导入越权、任务字段篡改、任务状态写操作、权限撤销后旧 ETag 条件读取、管理端接口访问），执行同一命令验证 ACL 全类。

## 4. SQL 注入与请求边界测试

- [X] 4.1 实现 `SecuritySqlInjectionTest` 的 SQL-01～13 方法（任务/客户查询参数绑定与通配符字面语义、登录/任务/通知/客户/日志载荷、存储二次注入、未知/重复参数、分页数字日期边界、畸形请求），执行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecuritySqlInjectionTest test` 记录结果。
- [X] 4.2 实现 `security/sql-review.json`、`security/check_sql_review.py` 与 `security/run-security.sh static`，按设计权威清单校验条目键集合、完整参数签名、字段类型、必需/禁止 token（含缺失/歧义/漂移退出码 0/1/2）；用 `bash security/run-security.sh static` 验证当前源码返回 0，并用临时副本验证缺项/漂移返回 1、JSON 损坏返回 2。
- [X] 4.3 实现 `security/run-security.sh sqlmap` 与只读扫描脚本：登录换取内存令牌、列表发现可见目标、固定只读端点清单、合法 sqlmap 参数、退出码 0/1/2 与 `summary.json`/`summary.md` 输出（含阻塞时输出）；在本机隔离服务执行并记录工具可用性、脱敏结果或阻塞原因。

## 5. FILE 文件上传下载测试

- [X] 5.1 实现 `SecurityFileTest` 的 FILE-01～07 方法（合法头像上传读取、类型不符、合同超限、无权限上传、无权限/有权附件下载、恰好上限），容器限制边界使用随机端口真实 HTTP 服务器；执行 `PANDORA_MYSQL_TEST=true mvn -f pandora_server/pom.xml -Dtest=SecurityFileTest test` 记录结果。
- [X] 5.2 实现 `SecurityFileTest` 的 FILE-08～11 方法（头像与合同两入口文件名路径穿越、0/1/上限±1 与 multipart 结构边界、上传凭证过期/篡改/重放/跨用户/往返对象键、下载响应头与伪装内容），执行同一命令验证 FILE 全类。

## 6. 执行、报告与收尾

- [X] 6.1 实现 `security/report.py` 与 `report` 子命令，汇总 Surefire/JUnit、静态检查与 sqlmap 证据，生成 `security/security-report.md`（逐项用例状态、实际响应摘要、数据变化、脱敏证据、失败复测与阻塞原因）；执行 `bash security/run-security.sh report` 并核对报告包含 56 条用例和真实结果，不伪造通过。
- [X] 6.2 在本机隔离环境运行 `bash security/run-security.sh suite`、`bash security/run-security.sh static` 与 `bash security/run-security.sh sqlmap`（如工具不可用按阻塞记录），复测失败项并保存脱敏日志/证据到 `security/evidence/`；核对报告及文件变更后执行 `openspec validate add-security-tests --strict`。

## Workflow follow-up

- 按官方 `openspec-verify-change` 流程核对实现完成度、正确性与计划一致性。
- 在安全测试报告与证据经确认后，按仓库流程同步/归档 `add-security-tests`，并保留 `Pandora后端安全测试方案.md` 与 `review.md` 的规划记录。
- 发现生产安全缺陷时不直接修改生产行为，按失败/复测记录交给后续修复 Change。
