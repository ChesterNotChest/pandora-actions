# Pandora 后端安全测试报告

- 执行日期（UTC）：2026-12-18T07:23:15+00:00
- 当前提交：基于 PR150 HEAD `17a4b320` 的收尾工作树（含 `fix-security-http-boundaries`、`align-security-test-expectations` 与 SQL-10 分页修正）；基线对照：`a2b3bbcd`（安全规划基线）
- 环境：Linux 6.6.87.2-microsoft-standard-WSL2（Jenkins 容器 `pandora-jenkins-local`）；JDK：openjdk version "21.0.8" 2025-07-15 LTS；Python：3.11.2
- 测试库配置：DB_HOST=pandora-ci-mysql-verify，DB_PORT=3306，TEST_DB_NAME=pandora_test_pr150_cleanup（从现有隔离库克隆的独立临时库，验证后已清理）
- 证据来源：`SecurityAuthTest`（13）、`SecurityAccessTest`（19）、`SecurityFileTest`（11，含 FILE-09/FILE-11 2 条失败）复用 Jenkins #158 在未改动这些测试类时产生的 Surefire 结果；`SecuritySqlInjectionTest` 中受本次修复影响的 `sql10StoredFieldSecondOrder`、`sql12PaginationNumberAndDate`、`sql12OversizedTaskPageRejected`、`sql13MalformedRequests`、`sql13WrongContentTypeStructured400` 为本次在独立测试库 `pandora_test_pr150_cleanup` 定向执行的新结果（全部通过），其余未受影响的 SQL 方法复用 Jenkins #158 结果；SQL-12/SQL-13 仅以本次实际复测通过记为通过，FILE-09/FILE-11 未在本次重跑，保留 Jenkins #158 失败记录
- 执行命令：`PANDORA_MYSQL_TEST=true bash security/run-security.sh suite`（Jenkins #158 基线结果）、`bash security/run-security.sh static`、`bash security/run-security.sh sqlmap`、`bash security/run-security.sh report`；受影响回归以 `mvn -o -f pandora_server/pom.xml -Dtest=... test` 在隔离库定向执行
- 测试方案：`openspec/changes/archive/2026-12-20-add-security-tests/Pandora后端安全测试方案.md`（56 条）
- 测试计划：`openspec/changes/archive/2026-12-20-add-security-tests/test-plan.md`
- 静态 SQL 审查：exit=0；结果：`OK: 9 SQL review entries verified`
- SQL-09 只读扫描：PASS；说明：`scan completed`
- 用例总数：56；通过：54；失败：2；跳过：0；缺少证据：0；阻塞：0

## 2026-12-20 归档补记

上面的 54 通过、2 失败及下表保留原报告快照。后续 PR #149 已修复 FILE-09、FILE-11 并合入 dev，隔离 MySQL 回归 32 项全部通过，其中 SecurityFileTest 全部 11 项通过。执行与复审记录见 `openspec/changes/archive/2026-12-18-fix-security-file-boundaries/tasks.md`、`review.md`；结合本报告其余已通过用例，原有失败项均已闭合。

## 用例结果（原报告快照）

| 用例 | 测试名/命令 | 状态 | 证据与说明 |
| --- | --- | --- | --- |
| AUTH-01 合成员工用正确密码登录，随后请求 `GET /api/auth/me` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth01LoginAndMe` | 通过 | 断言通过 |
| AUTH-02 同一员工使用错误密码请求 `POST /api/auth/login` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth02WrongPassword` | 通过 | 断言通过 |
| AUTH-03 缺少令牌时请求受保护的通知列表 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth03MissingToken` | 通过 | 断言通过 |
| AUTH-04 使用员工账号登录管理端 `POST /api/admin/auth/login` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth04EmployeeAdminLogin` | 通过 | 断言通过 |
| AUTH-05 正常登录并确认令牌可用，调用 `POST /api/auth/logout` 后复用旧访问令牌请求通知列表 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth05LogoutAccessToken` | 通过 | 断言通过 |
| AUTH-06 使用已过期的访问令牌请求受保护的通知列表 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth06ExpiredAccessToken` | 通过 | 断言通过 |
| AUTH-07 退出后使用该会话的旧刷新凭据请求 `POST /api/auth/refresh` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth07LogoutRefreshToken` | 通过 | 断言通过 |
| AUTH-08 对同一账号连续提交错误口令达到账号阈值，并对同一来源使用多个账号达到来源阈值；在锁定窗口内提交正确口令，随后等待或缩短配置窗口后重试 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth08LoginThrottle` | 通过 | 断言通过 |
| AUTH-09 分别用不存在用户名、错误口令和已停用账号请求 `POST /api/auth/login`，各预热 3 次后执行 20 次并比较状态码、业务码、文案与耗时分布 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth09AccountEnumeration` | 通过 | 断言通过 |
| AUTH-10 对受保护接口提交缺失/错误 `Bearer` 前缀、空令牌、随机令牌、重复或畸形 Authorization 头；再验证访问令牌与刷新令牌互换、刷新令牌轮换后旧凭据重放及并发刷新 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth10TokenFormatAndRefresh` | 通过 | 断言通过 |
| AUTH-11 登录后由管理员停用该账号、调整其职位或在管理端会话中降级其管理员资格，再复用已有访问令牌、刷新令牌及管理端令牌请求受保护接口 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth11DisabledOrRoleChanged` | 通过 | 断言通过 |
| AUTH-12 用有效会话调用 `PUT /api/profile/password`：先缺省或提交错误当前口令，再提交正确当前口令；另用普通员工调用 `POST /api/users/{userId}/password-reset`，并用管理员做正向对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth12PasswordChangeAndReset` | 通过 | 断言通过 |
| AUTH-13 已完成管理员初始化后再次调用 `POST /api/admin/auth/setup`，并尝试由员工或未认证请求重新创建管理员 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth13AdminSetup` | 通过 | 断言通过 |
| ACL-01 A 和 B 分别读取仅 A 有权查看的任务 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl01TaskReadIsolation` | 通过 | 断言通过 |
| ACL-02 A 和 B 分别读取 A 有权查看的客户对接记录 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl02CustomerLiaisonRead` | 通过 | 断言通过 |
| ACL-03 已获客户查看权的员工提交待审对接记录的审核请求 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl03LiaisonReviewDenied` | 通过 | 断言通过 |
| ACL-04 B 请求仅投递给 A 的通知详情 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl04NotificationDetailDenied` | 通过 | 断言通过 |
| ACL-05 撤销 A 的客户授权后，在同一有效会话重新读取该客户记录 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl05CustomerGrantRevoked` | 通过 | 断言通过 |
| ACL-06 B 对 A 的通知调用标读接口，A 随后查看本人读态 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl06NotificationReadDenied` | 通过 | 断言通过 |
| ACL-07 在有权限的客户路径下请求另一客户的对接记录 ID | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl07CrossCustomerLiaisonId` | 通过 | 断言通过 |
| ACL-08 在同一部门下准备两个团队及各自员工的任务和日志，用团队长分别查询本队和另一队的记录，再由部门老总查询同一批记录 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl08TeamAndDepartmentScope` | 通过 | 断言通过 |
| ACL-09 给员工颁发客户查看授权，只开放部分字段。用同一账号查询客户列表与详情，并用已获字段权限的账号作对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl09CustomerFieldProjection` | 通过 | 断言通过 |
| ACL-10 安排一名可查看任务但无编辑资格的当前有效关联人，先读取任务，再尝试编辑。用任务负责人验证合法编辑路径 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl10TaskReadWithoutEdit` | 通过 | 断言通过 |
| ACL-11 在任务等待审核时更换有效上级负责人。让原审核人复用仍有效的会话提交审核，再让现审核人处理 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl11ReviewerChanged` | 通过 | 断言通过 |
| ACL-12 A、B 分属无权访问关系，B 读取并尝试改写 A 的日志 `GET/PUT /api/journals/{id}`；再用 B 提交 `PUT /api/journals/daily` 但请求体 `creatorId` 为 A | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl12JournalReadWriteIsolation` | 通过 | 断言通过 |
| ACL-13 B 对 A 无权查看的任务或无权限日志调用 `POST /api/comments` 写入评论，并查询评论列表；用有权目标做正向对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl13CommentWriteDenied` | 通过 | 断言通过 |
| ACL-14 B 对仅投递给 A 的通知调用标未读 `PUT /api/notifications/{id}/unread` 和删除 `DELETE /api/notifications/{id}`，随后 A 查询详情、列表和未读数 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl14NotificationUnreadDeleteDenied` | 通过 | 断言通过 |
| ACL-15 已获客户查看权但非管理者的员工尝试创建/更新/移除客户授权、创建或修改客户资料，以及调用客户导入预览/提交接口；用创始人做正向对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl15CustomerAdminImportDenied` | 通过 | 断言通过 |
| ACL-16 员工创建/编辑任务时附带身份或状态字段（如 `id`、`creatorId`、`responsibleUserId`、`status`、`reviewerUserId`），并提交跨部门 `departmentId` 或别部门/无关用户的 `assigneeUserIds` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl16TaskFieldTampering` | 通过 | 断言通过 |
| ACL-17 非当前审核人或非任务负责人对任务执行审核、重新提交、终止、交接请求、置顶或标签关联/解除操作；用合法角色做正向对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl17TaskStateWriteDenied` | 通过 | 断言通过 |
| ACL-18 A 读取任务列表与通知列表保存 ETag，并普通 GET 读取客户记录；撤销 A 对应权限后复用旧 ETag 条件 GET 任务/通知列表，并以普通 GET 重读客户记录 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl18RevokedEtagCache` | 通过 | 断言通过 |
| ACL-19 普通员工、部门负责人及非管理员账号分别携带有效令牌访问用户管理、审计日志、任务历史和客户导入等管理接口；管理员与符合矩阵的角色做对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl19AdminEndpointAccess` | 通过 | 断言通过 |
| SQL-01 审查任务筛选的查询实现，以普通关键词和含引号的合成文本作为对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql01TaskBindingReview; bash security/run-security.sh static (exit=0)` | 通过 | 断言通过 |
| SQL-02 审查客户搜索的查询实现，使用含 `%` 和 `_` 的合成客户名称验证匹配语义，并以普通字面关键词对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql02CustomerWildcardSemantics; bash security/run-security.sh static (exit=0)` | 通过 | 断言通过 |
| SQL-03 检查上述查询的结构参数。若接口接受排序字段，分别传入允许字段和未知字段；若无动态排序，核对查询结构固定 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql03StructuralParametersReview; bash security/run-security.sh static (exit=0)` | 通过 | 断言通过 |
| SQL-04 对 `POST /api/auth/login` 的 `username` 提交 `' OR '1'='1`、`admin'--`、`' AND SLEEP(3)--` 等合成载荷，分别搭配错误口令与正确口令请求 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql04LoginPayloads` | 通过 | 断言通过 |
| SQL-05 对 `GET /api/tasks` 的 `keyword`、`status`、`associatedUserId`、`creatorId`、`responsibleUserId`、`page`、`size` 依次提交引号、注释、布尔、UNION、堆叠及时间盲注只读载荷 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql05TaskPayloads` | 通过 | 断言通过 |
| SQL-06 对 `GET /api/notifications` 的 `filter`、`category`、`page`、`size`、`GET /api/notifications/unread-count` 提交非法枚举、负数、引号和堆叠载荷；对 `GET /api/notifications/{id}` 传入 `1 OR 1=1`、`1;SELECT 1` 等路径值 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql06NotificationPayloads` | 通过 | 断言通过 |
| SQL-07 在 `POST /api/comments`、`PUT /api/journals/daily` 和 `POST /api/customers/{id}/liaisons` 的评论或正文中写入含 `'`、`;`、`--`、`/* */` 的合成文本，保存后通过各自读取接口回读并再次触发查询 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql07StoredTextPayloads` | 通过 | 断言通过 |
| SQL-08 对各查询接口的结构参数提交未知排序或筛选字段、重复参数、空值以及注入字符串，覆盖任务、通知、客户搜索和日志分页 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql08UnknownAndDuplicateParams` | 通过 | 断言通过 |
| SQL-09 在本机隔离服务上使用 sqlmap 或等价只读扫描器，先以合成账号登录仅换取内存会话令牌，再对固定只读清单 GET /api/tasks、GET /api/notifications、GET /api/notifications/unread-count、GET /api/customers、GET /api/customers/{id}/liaisons、GET /api/tasks/{id}、GET /api/journals/{id}、GET /api/comments 携带对应查询参数执行 `--batch --risk=1 --level=2 --flush-session --crawl=0` 只读扫描（login 仅用于认证不纳入扫描；POST 写入类接口仅由 SQL-07 手工验证），禁用 `--dump`、`--file`、`--os-shell`、`--sql-shell` | `bash security/run-security.sh sqlmap` | 通过 | scan completed |
| SQL-10 将含引号、注释和布尔逻辑的合成文本保存到用户名、姓名、部门/团队名、客户名称、标签名等可检索字段，随后通过任务 `keyword`/人员搜索、客户搜索和通知查询再次读取并检索 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql10StoredFieldSecondOrder` | 通过 | 断言通过 |
| SQL-11 对 `GET /api/tasks` 的 `keyword` 提交 `%`、`_`、`\`、连续通配符和混合引号文本，并以普通关键词和空关键词对照 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql11TaskKeywordWildcards` | 通过 | 断言通过 |
| SQL-12 对分页和数字/日期参数提交 `page=-1`、`size=0/101`、超大整数、`page*size` 溢出值、路径 ID 为负数/超出范围值，以及畸形 `rangeStart`/`rangeEnd` | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate` | 通过 | 断言通过 |
| SQL-13 向查询和写入接口提交畸形 JSON、未知字段、重复键、错误 Content-Type、超长字符串及超限请求体，观察响应与日志 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13MalformedRequests` | 通过 | 断言通过 |
| FILE-01 登录用户上传规格允许的正常头像后读取 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file01AvatarUploadRead` | 通过 | 断言通过 |
| FILE-02 向头像上传入口提交声明类型与实际内容不一致的无害文件 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file02AvatarTypeMismatch` | 通过 | 断言通过 |
| FILE-03 有权限用户向合同上传入口提交超过文件大小上限的样本 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file03ContractOverLimit` | 通过 | 断言通过 |
| FILE-04 无合同管理权的员工尝试给另一员工上传合法合同文件 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file04ContractUploadNoPermission` | 通过 | 断言通过 |
| FILE-05 合同附件绑定完成后，由无下载权限的合成账号请求附件接口 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file05AttachmentNoPermission` | 通过 | 断言通过 |
| FILE-06 用有下载权限的账号读取同一份合同附件 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file06AttachmentAllowed` | 通过 | 断言通过 |
| FILE-07 由有权用户提交恰好达到接口内容上限的合法样本：头像 2 MiB（2,097,152 字节）合法 PNG/JPEG，合同 20 MiB（20,971,520 字节）合法 PDF，且 multipart 请求在 21MB 文件/22MB 请求容器限制内 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file07ExactLimit` | 通过 | 断言通过 |
| FILE-08 向头像和合同上传入口提交文件名包含 `../`、`..\`、编码路径穿越、绝对路径、空字节、双扩展名、空文件名和超长文件名的无害文件 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file08FilenamePathBoundaries` | 通过 | 断言通过 |
| FILE-09 对头像和合同上传提交 0 字节、1 字节、各自内容上限-1、上限、上限+1（头像 2 MiB、合同 20 MiB），以及缺失文件字段、重复文件字段、多文件字段、单文件超过容器 21MB 和 multipart 总大小超过 22MB 的请求，容器限制用例走真实 HTTP 服务器 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries` | 失败 | SecurityFileTest::file09SizeAndMultipartBoundaries 失败: Multiple Failures (3 failures)  java.lang.AssertionError: [{"success":true,"data":{"avatarUrl":"/api/users/70899307321202/avatar?v=26728cbb-acf1-4006-87e3-0ee1863ddb05"},"error":null}]  Expecting actual:   200 to be in:   [400, 413]   java.lang.AssertionError: [{"success":true,"data":{"uploadReceipt":"<redacted>","file… |
| FILE-10 合同上传凭证使用过期/篡改样本，在同凭证同字段重试、同凭证改字段/换目标/换操作者或跨 userId、伪造合同或对象键、过期上传凭证的合同创建请求中验证；再用有/无下载权限账号直接请求附件接口 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file10UploadReceiptAndAttachmentBoundaries` | 通过 | 断言通过 |
| FILE-11 用有权账号下载头像和合同附件，检查响应 Content-Type、Content-Disposition 与 X-Content-Type-Options；再尝试上传伪装成图片或 PDF 的 HTML/SVG/脚本多态无害文件 | `pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent` | 失败 | SecurityFileTest::file11DownloadHeadersAndDisguisedContent 失败: Multiple Failures (2 failures)  org.opentest4j.AssertionFailedError:  expected: "nosniff"  but was: null  org.opentest4j.AssertionFailedError:  expected: "nosniff"  but was: null |

## 失败项与阻塞项说明

- **FILE-09 失败**：SecurityFileTest::file09SizeAndMultipartBoundaries 失败: Multiple Failures (3 failures)  java.lang.AssertionError: [{"success":true,"data":{"avatarUrl":"/api/users/70899307321202/avatar?v=26728cbb-acf1-4006-87e3-0ee1863ddb05"},"error":null}]  Expecting actual:   200 to be in:   [400, 413]   java.lang.AssertionError: [{"success":true,"data":{"uploadReceipt":"<redacted>","file…
- **FILE-11 失败**：SecurityFileTest::file11DownloadHeadersAndDisguisedContent 失败: Multiple Failures (2 failures)  org.opentest4j.AssertionFailedError:  expected: "nosniff"  but was: null  org.opentest4j.AssertionFailedError:  expected: "nosniff"  but was: null

## 证据位置与复测方式

- Surefire 明细：`pandora_server/target/surefire-reports/TEST-com.pandora.server.tests.SecurityTest.*.xml`
- 静态审查：`bash security/run-security.sh static`（`security/sql-review.json`、`security/check_sql_review.py`）
- 只读扫描：`bash security/run-security.sh sqlmap`（脱敏摘要 `security/evidence/sqlmap/summary.json` / `summary.md`，脱敏日志 `security/evidence/sqlmap/sqlmap-*.txt`）
- 复测：`PANDORA_MYSQL_TEST=true bash security/run-security.sh suite`，再执行 `bash security/run-security.sh report`
- 所有载荷均为合成测试数据；报告与证据不包含真实令牌、口令或生产数据。
