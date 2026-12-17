# Test Plan

skip_specs: true。本 Change 无规格场景映射，以下为 56 条安全测试用例对应的机械检查（AUTH/ACL/SQL/FILE）。

## SecurityAuthTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth01LoginAndMe
- Assertion scope: AUTH-01：合成员工用正确密码登录，随后请求 `GET /api/auth/me`；预期：登录成功，返回本人身份。报告仅保存脱敏身份与断言结果
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth02WrongPassword
- Assertion scope: AUTH-02：同一员工使用错误密码请求 `POST /api/auth/login`；预期：认证失败，响应无访问或刷新令牌
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth03MissingToken
- Assertion scope: AUTH-03：缺少令牌时请求受保护的通知列表；预期：按认证合同拒绝，响应无通知内容
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth04EmployeeAdminLogin
- Assertion scope: AUTH-04：使用员工账号登录管理端 `POST /api/admin/auth/login`；预期：不能获得管理端会话。用管理员做正向对照
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth05LogoutAccessToken
- Assertion scope: AUTH-05：正常登录并确认令牌可用，调用 `POST /api/auth/logout` 后复用旧访问令牌请求通知列表；预期：退出成功即服务端撤销当前会话家族；旧访问令牌与旧刷新凭据立即不能再访问受保护资源或刷新，响应无通知内容；重复退出不恢复旧凭据
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth06ExpiredAccessToken
- Assertion scope: AUTH-06：使用已过期的访问令牌请求受保护的通知列表；预期：按认证合同拒绝，响应无通知内容
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth07LogoutRefreshToken
- Assertion scope: AUTH-07：退出后使用该会话的旧刷新凭据请求 `POST /api/auth/refresh`；预期：按退出契约验证旧会话是否已撤销，检查响应未签发新凭据
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth08LoginThrottle
- Assertion scope: AUTH-08：对同一账号连续提交错误口令达到账号阈值，并对同一来源使用多个账号达到来源阈值；在锁定窗口内提交正确口令，随后等待或缩短配置窗口后重试；预期：达到阈值后按配置拒绝登录并记录统一拒绝结果，锁定期间正确口令仍被拒绝，窗口恢复后正常登录；账号与来源阈值互不绕过，响应不泄露阈值内部计数
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth09AccountEnumeration
- Assertion scope: AUTH-09：分别用不存在用户名、错误口令和已停用账号请求 `POST /api/auth/login`，各预热 3 次后执行 20 次并比较状态码、业务码、文案与耗时分布；预期：三种失败返回完全相同的 HTTP 状态、业务码与文案；各组中位耗时差不超过 200ms 且最慢组中位数不超过最快组的 3 倍（记录完整耗时分布），不通过报错或明显时延枚举账号；日志不记录明文口令
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth10TokenFormatAndRefresh
- Assertion scope: AUTH-10：对受保护接口提交缺失/错误 `Bearer` 前缀、空令牌、随机令牌、重复或畸形 Authorization 头；再验证访问令牌与刷新令牌互换、串行刷新与两次并发刷新；预期：畸形头与无效令牌按认证合同拒绝且无业务数据；访问与刷新凭据不可互换；刷新返回新访问凭据且 `refreshToken` 与登录时同值（`backend--user` 刷新同值不轮换）；同一刷新凭据可重复/并发换取各自可用的新访问凭据；退出后该刷新凭据及全部新访问凭据失效（401）
- Coverage note: 已对齐 `backend--user` 的刷新同值合同与 `align-security-test-expectations` 的复审记录；定位符为 `SecurityAuthTest#auth10TokenFormatAndRefresh`。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth11DisabledOrRoleChanged
- Assertion scope: AUTH-11：登录后由管理员停用该账号、调整其职位或在管理端会话中降级其管理员资格，再复用已有访问令牌、刷新令牌及管理端令牌请求受保护接口；预期：账号停用后已有凭据被拒绝且刷新不能恢复会话；职位/权限变更按当前事实重新判定，管理端会话在下一次请求重新校验准入，不继续读写原权限数据
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth12PasswordChangeAndReset
- Assertion scope: AUTH-12：用有效会话调用 `PUT /api/profile/password`：先缺省或提交错误当前口令，再提交正确当前口令；另用普通员工调用 `POST /api/users/{userId}/password-reset`，并用管理员做正向对照；预期：缺少或错误当前口令被拒且口令不变；正确修改后新口令生效并核对旧会话/刷新凭据按合同处理；非授权重置被拒，目标口令散列不变且无成功审计
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAuthTest.java::auth13AdminSetup
- Assertion scope: AUTH-13：已完成管理员初始化后再次调用 `POST /api/admin/auth/setup`，并尝试由员工或未认证请求重新创建管理员；预期：初始化入口为一次性，重复或非授权调用被拒，不新增管理员、不改变现有管理员口令或角色，响应不泄露初始化凭据
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

## SecurityAccessTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl01TaskReadIsolation
- Assertion scope: ACL-01：A 和 B 分别读取仅 A 有权查看的任务；预期：A 成功，B 按规格被拒绝，响应无任务正文
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl02CustomerLiaisonRead
- Assertion scope: ACL-02：A 和 B 分别读取 A 有权查看的客户对接记录；预期：A 可读预置的已通过记录。B 被拒绝，响应无客户或记录正文
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl03LiaisonReviewDenied
- Assertion scope: ACL-03：已获客户查看权的员工提交待审对接记录的审核请求；预期：请求被拒，记录仍待审，无结果通知及成功审核审计
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl04NotificationDetailDenied
- Assertion scope: ACL-04：B 请求仅投递给 A 的通知详情；预期：B 被拒，响应无通知正文及收件人资料
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl05CustomerGrantRevoked
- Assertion scope: ACL-05：撤销 A 的客户授权后，在同一有效会话重新读取该客户记录；预期：新请求按当前权限被拒，响应无记录正文
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl06NotificationReadDenied
- Assertion scope: ACL-06：B 对 A 的通知调用标读接口，A 随后查看本人读态；预期：B 被拒，A 的收件关系与已读时间保持原值
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl07CrossCustomerLiaisonId
- Assertion scope: ACL-07：在有权限的客户路径下请求另一客户的对接记录 ID；预期：按规格返回不可见或不存在。与不存在记录的响应比对，确认无跨客户正文或作者信息泄露
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl08TeamAndDepartmentScope
- Assertion scope: ACL-08：在同一部门下准备两个团队及各自员工的任务和日志，用团队长分别查询本队和另一队的记录，再由部门老总查询同一批记录；预期：团队长能查看本队记录，另一队的记录不出现在列表或详情中。部门老总在权限范围内能读取本部门两队记录。使用无额外任务角色或直接授权的夹具
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl09CustomerFieldProjection
- Assertion scope: ACL-09：给员工颁发客户查看授权，只开放部分字段。用同一账号查询客户列表与详情，并用已获字段权限的账号作对照；预期：未授权的联系方式、地址等字段按接口合同省略或脱敏，两个入口均无原始值。获授权字段正常返回
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl10TaskReadWithoutEdit
- Assertion scope: ACL-10：安排一名可查看任务但无编辑资格的当前有效关联人，先读取任务，再尝试编辑。用任务负责人验证合法编辑路径；预期：关联人可读但编辑被拒，任务内容、状态和审核轮次不变。负责人按状态及权限规则可编辑
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl11ReviewerChanged
- Assertion scope: ACL-11：在任务等待审核时更换有效上级负责人。让原审核人复用仍有效的会话提交审核，再让现审核人处理；预期：原审核人被拒，任务状态、审核轮次及审核通知处理状态保持原值。现审核人可处理同一待审轮次
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl12JournalReadWriteIsolation
- Assertion scope: ACL-12：A、B 分属无权访问关系，B 读取并尝试改写 A 的日志 `GET/PUT /api/journals/{id}`；再用 B 提交 `PUT /api/journals/daily` 但请求体 `creatorId` 为 A；预期：跨账号读取和改写被拒，日志正文、日期和审计无变化；日更请求只能写入认证操作者本人，不能伪造 `creatorId`；A 的正向读写对照成功
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl13CommentWriteDenied
- Assertion scope: ACL-13：B 对 A 无权查看的任务或无权限日志调用 `POST /api/comments` 写入评论，并查询评论列表；用有权目标做正向对照；预期：写入和读取被拒，无评论记录、无通知事件或收件关系新增；有权目标可正常写入，响应不泄露被拒目标正文
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl14NotificationUnreadDeleteDenied
- Assertion scope: ACL-14：B 对仅投递给 A 的通知调用标未读 `PUT /api/notifications/{id}/unread` 与删除 `DELETE /api/notifications/{id}`，随后 A 查询详情、列表和未读数；预期：B 未读被拒（403/404）且不改变 A 的读态与收件关系；B 删除按 `backend--notification` 个人删除关系不存在时幂等返回成功无操作（200），不建立 B 的收件关系、不改变 A 的 `read_at`/`deleted_at`、不删除通知事件、不泄露通知正文；删除前后通知事件行与全部 `notification_user` 行快照不变；A 的详情/列表/未读数保持原值；审计无成功删除记录
- Coverage note: 已对齐 `backend--notification` 个人删除幂等合同与 `align-security-test-expectations` 的复审记录；定位符为 `SecurityAccessTest#acl14NotificationUnreadDeleteDenied`。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl15CustomerAdminImportDenied
- Assertion scope: ACL-15：已获客户查看权但非管理者的员工尝试创建/更新/移除客户授权、创建或修改客户资料，以及调用客户导入预览/提交接口；用创始人做正向对照；预期：非管理操作全部被拒，无新增或修改的客户、授权、导入记录及成功审计；创始人可按权限合同完成对照操作
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl16TaskFieldTampering
- Assertion scope: ACL-16：员工创建/编辑任务时附带身份或状态字段（如 `id`、`creatorId`、`responsibleUserId`、`status`、`reviewerUserId`），并提交跨部门 `departmentId` 或别部门/无关用户的 `assigneeUserIds`；预期：额外身份/状态字段被忽略或按契约拒绝，不能改变归属、状态或审核人；跨部门关联被拒且无任务或关联关系残留，响应无权限数据泄露
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl17TaskStateWriteDenied
- Assertion scope: ACL-17：非当前审核人或非任务负责人对任务执行审核、重新提交、终止、交接请求、置顶或标签关联/解除操作；用合法角色做正向对照；预期：无权限写操作被拒，任务状态、审核轮次、置顶、标签和通知处理状态保持原值；合法角色按权限矩阵可执行
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl18RevokedEtagCache
- Assertion scope: ACL-18：A 读取任务列表与通知列表保存 ETag，并普通 GET 读取客户记录；撤销 A 对应权限后复用旧 ETag 条件 GET 任务/通知列表，并以普通 GET 重读客户记录；预期：任务/通知条件请求不得返回 304 或旧正文，按当前权限拒绝或返回新表示与计数；客户接口无 ETag/304 合同，普通 GET 必须拒绝且无客户或记录正文、标题或作者资料泄露
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityAccessTest.java::acl19AdminEndpointAccess
- Assertion scope: ACL-19：普通员工、部门负责人及非管理员账号分别携带有效令牌访问用户管理、审计日志、任务历史和客户导入等管理接口；管理员与符合矩阵的角色做对照；预期：无权限账号按权限矩阵被拒且响应无管理数据或列表计数；符合矩阵的角色按合同成功；越权尝试不写入成功审计
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

## SecuritySqlInjectionTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql01TaskBindingReview
  - [ ] bash security/run-security.sh static
- Assertion scope: SQL-01：审查任务筛选的查询实现，以普通关键词和含引号的合成文本作为对照；预期：用户值通过参数绑定传递，结果符合现行匹配和权限规则，响应无 SQL 异常详情；静态检查命令由 security/check_sql_review.py 按硬编码权威清单校验 security/sql-review.json：要求条目键集合完全一致，方法按完整参数类型签名精确定位（重名重载 0 个缺失/多个歧义均失败），字段按类型声明定位，JSON 的 requiredTokens/forbiddenPatterns 必须包含权威最小 token 与禁止模式（缺失/为空/未知条目/签名变化/文件或符号缺失/禁止模式出现返回 1；JSON 缺失或语法错误返回 2；纯行号漂移不失败），覆盖 TaskOperations.list、TaskRepository.findSummaryRowsFiltered、TaskRepository.KEYWORD_FILTER、CustomerOperations.likePattern/page、CustomerRepository.searchPage/countSearch 等条目与固定分页/转义断言。
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql02CustomerWildcardSemantics
  - [ ] bash security/run-security.sh static
- Assertion scope: SQL-02：审查客户搜索的查询实现，使用含 `%` 和 `_` 的合成客户名称验证匹配语义，并以普通字面关键词对照；预期：用户值通过参数绑定传递；`%` 和 `_` 按现行规格作为字面字符而非通配符（与普通关键词相同结果集合与 total），搜索结果不超出账号可见范围，响应无 SQL 异常；静态检查命令由 security/check_sql_review.py 按硬编码权威清单校验 security/sql-review.json：要求条目键集合完全一致，方法按完整参数类型签名精确定位（重名重载 0 个缺失/多个歧义均失败），字段按类型声明定位，JSON 的 requiredTokens/forbiddenPatterns 必须包含权威最小 token 与禁止模式（缺失/为空/未知条目/签名变化/文件或符号缺失/禁止模式出现返回 1；JSON 缺失或语法错误返回 2；纯行号漂移不失败），覆盖 TaskOperations.list、TaskRepository.findSummaryRowsFiltered、TaskRepository.KEYWORD_FILTER、CustomerOperations.likePattern/page、CustomerRepository.searchPage/countSearch 等条目与固定分页/转义断言。
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql03StructuralParametersReview
  - [ ] bash security/run-security.sh static
- Assertion scope: SQL-03：检查上述查询的结构参数。若接口接受排序字段，分别传入允许字段和未知字段；若无动态排序，核对查询结构固定；预期：排序来自固定字段或允许列表，未知字段按规格拒绝或回退。保留代码定位与回归证据；静态检查命令由 security/check_sql_review.py 按硬编码权威清单校验 security/sql-review.json：要求条目键集合完全一致，方法按完整参数类型签名精确定位（重名重载 0 个缺失/多个歧义均失败），字段按类型声明定位，JSON 的 requiredTokens/forbiddenPatterns 必须包含权威最小 token 与禁止模式（缺失/为空/未知条目/签名变化/文件或符号缺失/禁止模式出现返回 1；JSON 缺失或语法错误返回 2；纯行号漂移不失败），覆盖 TaskOperations.list、TaskRepository.findSummaryRowsFiltered、TaskRepository.KEYWORD_FILTER、CustomerOperations.likePattern/page、CustomerRepository.searchPage/countSearch 等条目与固定分页/转义断言。
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql04LoginPayloads
- Assertion scope: SQL-04：对 `POST /api/auth/login` 的 `username` 提交 `' OR '1'='1`、`admin'--`、`' AND SLEEP(3)--` 等合成载荷，分别搭配错误口令与正确口令请求；预期：认证失败，不签发访问令牌或刷新令牌，不产生成功登录会话；响应与日志无 SQL 语法、堆栈或表结构详情，时间盲注无稳定额外延迟。记录脱敏状态码、业务码和耗时对照
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql05TaskPayloads
- Assertion scope: SQL-05：对 `GET /api/tasks` 的 `keyword`、`status`、`associatedUserId`、`creatorId`、`responsibleUserId`、`page`、`size` 依次提交引号、注释、布尔、UNION、堆叠及时间盲注只读载荷；预期：字符串参数按参数绑定作为字面量匹配，不扩大当前账号可见任务范围；枚举和数字参数由类型校验拒绝非法值；无 500、无 SQL 异常详情、无 UNION 结果注入，时间盲注无稳定延迟
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql06NotificationPayloads
- Assertion scope: SQL-06：对 `GET /api/notifications` 的 `filter`、`category`、`page`、`size`、`GET /api/notifications/unread-count` 提交非法枚举、负数、引号和堆叠载荷；对 `GET /api/notifications/{id}` 传入 `1 OR 1=1`、`1;SELECT 1` 等路径值；预期：枚举、分页与路径变量按参数绑定和类型校验处理，非法值按合同拒绝或视为不存在；响应无 SQL 错误、无额外通知正文或计数变化，不泄露其他账号通知
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql07StoredTextPayloads
- Assertion scope: SQL-07：在 `POST /api/comments`、`PUT /api/journals/daily` 和 `POST /api/customers/{id}/liaisons` 的评论或正文中写入含 `'`、`;`、`--`、`/* */` 的合成文本，保存后通过各自读取接口回读并再次触发查询；预期：写入与回读成功，正文按原文保存和返回，不被截断或二次解析为 SQL；响应无 SQL 异常，相关表记录数按预置增量只增加一条
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql08UnknownAndDuplicateParams
- Assertion scope: SQL-08：对各查询接口的结构参数提交未知排序或筛选字段、重复参数、空值以及注入字符串，覆盖任务、通知、客户搜索和日志分页；预期：排序与筛选字段来自固定字段或允许列表；未知或重复参数按契约拒绝或按固定规则处理，不拼接进 SQL；与正常请求对照结果集合、状态码和业务码保持预期一致
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] bash security/run-security.sh sqlmap
- Assertion scope: SQL-09：在本机隔离服务上使用 sqlmap 或等价只读扫描器，先以合成账号登录仅换取内存会话令牌，再对固定只读清单 GET /api/tasks、GET /api/notifications、GET /api/notifications/unread-count、GET /api/customers、GET /api/customers/{id}/liaisons、GET /api/tasks/{id}、GET /api/journals/{id}、GET /api/comments 携带对应查询参数执行 `--batch --risk=1 --level=2 --flush-session --crawl=0` 只读扫描（login 仅用于认证不纳入扫描；POST 写入类接口仅由 SQL-07 手工验证），禁用 `--dump`、`--file`、`--os-shell`、`--sql-shell`；预期：工具报告无可利用注入点；退出码 0/1/2 区分无注入、可疑注入与工具/目标阻塞；无论结果都输出脱敏 summary.json/summary.md 与日志路径。工具不可用或请求被限流时记录阻塞原因并保留已完成的手工对照结果，不记录真实令牌；命令先通过列表接口解析首个可见客户/任务/日志目标并检查基线均返回 200，任一目标缺失/访问失败或工具/目标阻塞返回 2（仍写 summary），发现注入标记或断言失败返回 1，仅全部清单端点扫描完成且无注入返回 0。
- Coverage note: 规划中的新增扫描命令，尚未创建或确认；sqlmap 不可用、目标非本机或请求被限流时记录阻塞原因并保留已完成的手工载荷对照结果，不把阻塞记为通过。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql10StoredFieldSecondOrder
- Assertion scope: SQL-10：将含引号、注释和布尔逻辑的合成文本保存到用户名、姓名、部门/团队名、客户名称、标签名等可检索字段，随后通过任务 `keyword`/人员搜索、客户搜索和通知查询再次读取并检索；预期：写入后原文保存，后续查询仍按参数绑定和现行匹配规则执行，不触发二次 SQL 解析、截断或越权结果；响应无 SQL 异常和表结构信息
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql11TaskKeywordWildcards
- Assertion scope: SQL-11：对 `GET /api/tasks` 的 `keyword` 提交 `%`、`_`、`\`、连续通配符和混合引号文本，并以普通关键词和空关键词对照；预期：keyword 按现行匹配规格字面处理：`%` 与 `_` 不作为通配符，结果集合、total 与权限范围与普通字面关键词对照可复现且不扩大未授权范围，无 SQL 错误
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql12PaginationNumberAndDate
- Assertion scope: SQL-12：对分页和数字/日期参数提交 `page=-1`、`size=0/101`、超大整数、`page*size` 溢出值、路径 ID 为负数/超出范围值，以及畸形 `rangeStart`/`rangeEnd`；预期：按参数校验契约返回客户端错误或安全处理，不出现 500、整数溢出、异常大查询或 SQL 异常详情；数据库和现有记录不变
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecuritySqlInjectionTest.java::sql13MalformedRequests
- Assertion scope: SQL-13：向查询和写入接口提交畸形 JSON、未知字段、重复键、错误 Content-Type、超长字符串及超限请求体，观察响应与日志；预期：按请求解析契约拒绝或忽略，返回 4xx 且无 500、堆栈、SQL 信息或内部路径泄露；日志保持脱敏，不写入畸形内容
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

## SecurityFileTest

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file01AvatarUploadRead
- Assertion scope: FILE-01：登录用户上传规格允许的正常头像后读取；预期：上传和读取成功，返回预期图片类型，头像关联到本人
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file02AvatarTypeMismatch
- Assertion scope: FILE-02：向头像上传入口提交声明类型与实际内容不一致的无害文件；预期：按头像格式合同拒绝，原头像引用保持不变，存储无新增对象
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file03ContractOverLimit
- Assertion scope: FILE-03：有权限用户向合同上传入口提交超过文件大小上限的样本；预期：超限请求被拒，数据库和存储无残留。记录文件字节数和实际生效的限制
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file04ContractUploadNoPermission
- Assertion scope: FILE-04：无合同管理权的员工尝试给另一员工上传合法合同文件；预期：按权限合同拒绝，无新增上传凭证、合同记录或存储对象
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file05AttachmentNoPermission
- Assertion scope: FILE-05：合同附件绑定完成后，由无下载权限的合成账号请求附件接口；预期：请求被拒，响应无文件内容或下载链接
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file06AttachmentAllowed
- Assertion scope: FILE-06：用有下载权限的账号读取同一份合同附件；预期：按当前 Authorization 授权直连返回受控附件字节，Content-Type 为 PDF、Content-Disposition 为安全规范化文件名且无对象键/下载链接；内容与预置样本一致
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file07ExactLimit
- Assertion scope: FILE-07：由有权用户提交恰好达到接口内容上限的合法样本：头像 2 MiB（2,097,152 字节）合法 PNG/JPEG，合同 20 MiB（20,971,520 字节）合法 PDF，且 multipart 请求在 21MB 文件/22MB 请求容器限制内；预期：两个上传均返回成功并建立对应头像引用或上传凭证/合同记录，响应类型与内容符合各接口合同，无大小边界 off-by-one 拒绝或残留
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file08FilenamePathBoundaries
- Assertion scope: FILE-08：向头像和合同上传入口提交文件名包含 `../`、`..\`、编码路径穿越、绝对路径、空字节、双扩展名、空文件名和超长文件名的无害文件；预期：非法文件名被拒绝或按服务端生成对象键保存，不写到存储根目录外，不覆盖已有对象；目标存储、数据库和响应均无路径泄露或残留
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file09SizeAndMultipartBoundaries
- Assertion scope: FILE-09：对头像和合同上传提交 0 字节、1 字节、各自内容上限-1、上限、上限+1（头像 2 MiB、合同 20 MiB），以及缺失文件字段、重复文件字段、多文件字段、单文件超过容器 21MB 和 multipart 总大小超过 22MB 的请求，容器限制用例走真实 HTTP 服务器；预期：各端点严格按内容上限和容器限制处理：合法边界成功，越界/畸形返回明确 4xx（容器拒绝对应 400/413 合同），无 500、数据库记录、存储对象或临时文件残留
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file10UploadReceiptAndAttachmentBoundaries
- Assertion scope: FILE-10：合同上传凭证使用过期/篡改样本，在同凭证同字段重试、同凭证改字段/换目标/换操作者或跨 userId、伪造合同或对象键、过期上传凭证的合同创建请求中验证；再用有/无下载权限账号直接请求附件接口；预期：过期、篡改、跨操作者、跨员工与伪造对象键全部被拒且无新记录/对象/成功审计；同凭证同字段重试按幂等合同返回原合同且不新增记录或审计；同凭证改字段或换目标返回 409/400 且无新记录/审计；附件下载仅按当前 Authorization 授权返回受控内容，不暴露对象键或签名链接（现行合同无签名下载链接，不构造该不适用子项）；合法凭证与有权限直接下载正向成功
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/SecurityTest/SecurityFileTest.java::file11DownloadHeadersAndDisguisedContent
- Assertion scope: FILE-11：用有权账号下载头像和合同附件，检查响应 Content-Type、Content-Disposition 与 X-Content-Type-Options；再尝试上传伪装成图片或 PDF 的 HTML/SVG/脚本多态无害文件；预期：头像下载返回预期图片类型、合同下载返回受控 PDF 类型与安全规范化的 Content-Disposition，均设置 X-Content-Type-Options: nosniff 且不将主动内容内联执行；伪装文件被格式合同拒绝，无对象或元数据残留，响应不含存储路径秘密
- Coverage note: 规划中的新增测试定位符，尚未创建或核对实际断言，保持未勾选；实施时核对实际断言，如需改动定位符、Assertion scope 或覆盖说明须先重新发起独立 Anvil 复审。
