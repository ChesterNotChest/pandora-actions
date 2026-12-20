# Design

## Context

- 基线提交为当前核对的 `origin/dev` `a2b3bbcd`；用例定义以变更目录内的 `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 为准，共 56 条：AUTH-01～13、ACL-01～19、SQL-01～13、FILE-01～11。
- 应用使用 Spring Boot、JPA/MySQL、MockMvc 测试体系；测试源码位于 `pandora_server/src/com/pandora/server/tests/`，测试 profile 使用独立 MySQL 测试库与 Flyway 迁移，现有 HTTP/MySQL 测试通过 `@SpringBootTest`、`@ActiveProfiles("test")`、`@AutoConfigureMockMvc`、`@EnabledIfEnvironmentVariable(PANDORA_MYSQL_TEST=true)` 和 `ModuleTestConfiguration` 运行。
- 文件测试已有 `AvatarHttpTest`、`EmployeeContractHttpTest`/`EmployeeContractHttpUploadTest`、`TestOssStorage` 等夹具模式；认证、任务、通知、客户对接、日志、评论、用户管理已有可复用服务或 HTTP 测试夹具。
- 本 Change 只增加测试资产和证据，不产生业务规格变更，因此 `.openspec.yaml` 设置 `skip_specs: true`；单个 Change 承载四类安全用例，不再拆成四个 Change 或四份 delta spec。
- 已核对现行契约的边界：条件读取 ETag/304 仅覆盖 `GET /api/tasks` 与 `GET /api/notifications`，客户接口没有 ETag/304；合同附件下载是 Authorization 鉴权的流式直连接口，不存在签名下载链接（仅上传 receipt 为 HMAC 签名且有时效）；退出成功后当前会话家族立即撤销；头像内容上限为 2 MiB、合同 PDF 内容上限为 20 MiB，Servlet multipart 上限为 `max-file-size=21MB`、`max-request-size=22MB`；任务与客户搜索的 `%`/`_` 均按字面字符匹配而非通配符。

## Goals / Non-Goals

**Goals:**

- 为 56 条用例建立可重复运行、可按用例编号定位的自动化测试/检查，覆盖正常对照与拒绝场景。
- 在隔离 MySQL 测试库、真实 Spring 控制器和测试文件存储替身上验证当前权限矩阵、会话状态、SQL 参数绑定与文件边界；必要时使用随机端口嵌入式 Tomcat 验证容器层 multipart 大小限制。
- 提供统一的运行入口和脱敏报告，记录提交版本、环境配置、执行日期、用例结果、阻塞原因和失败复测记录。

**Non-Goals:**

- 不修复生产代码中的安全问题，不修改权限矩阵、接口契约、数据库迁移、部署配置或主 OpenSpec 规格；如执行中发现缺陷，记录失败与复现证据，交后续变更处理。
- 不覆盖真实生产数据、真实 OSS 对象或真实 EMAS/云端推送；SQL 自动化扫描仅针对本机隔离测试服务且禁用破坏性操作。
- 不把安全测试扩展为完整渗透测试平台、Web UI 扫描或第三方依赖漏洞扫描（除非方案中已有对应用例明确要求）。

## Decisions

1. **测试组织与命名**
   - 在 `pandora_server/src/com/pandora/server/tests/SecurityTest/` 下按类别建立四个测试类：`SecurityAuthTest.java`（AUTH-01～13）、`SecurityAccessTest.java`（ACL-01～19）、`SecuritySqlInjectionTest.java`（SQL-01～08、SQL-10～13）、`SecurityFileTest.java`（FILE-01～11）。
   - 每个用例对应一个清晰的测试方法，方法名包含小写类别和用例编号（如 `auth01LoginAndMe`、`acl18RevokedEtagCache`、`sql04LoginPayloads`、`file08FilenamePathBoundaries`），并使用 `@DisplayName` 写明编号与实际断言；测试计划中的定位符直接指向这些方法与断言范围。
   - SQL-09 是外部只读扫描入口，不伪装为普通 JUnit 单元测试；由 `security/run-security.sh sqlmap` 调用规划中的只读扫描脚本，工具不可用时记录阻塞和手工对照证据。

2. **测试运行层级与隔离数据**
   - `SecurityAuthTest` 必须走真实认证与真实 `app_user`/`auth_session` 数据库记录（参照 `FrontendCredentialFlowMysqlTest` 的 `@DynamicPropertySource` 测试库连接方式），不使用会替换 `CurrentActorPort` 的 `ModuleTestConfiguration.TestUsers` 合成令牌。`SecurityAccessTest`、`SecuritySqlInjectionTest`、`SecurityFileTest` 使用 `ModuleTestConfiguration` 的合成身份及其对应令牌，同一测试类内不得混用真实登录令牌与合成令牌；需要真实登录/刷新/改密的用例集中在 `SecurityAuthTest`。
   - 通用 HTTP 用例采用 `@SpringBootTest` + `@ActiveProfiles("test")` + MockMvc + 真实 MySQL/Flyway 测试库；数据库相关类按现行方式受 `PANDORA_MYSQL_TEST=true` 约束，且每个夹具使用独立测试库或每测试清理自身拥有的合成记录。
   - 需要独立数据库快照、失权、过期、锁定或并发的用例使用独立测试账号与 `@BeforeEach`/测试内清理或在独立测试类配置中重置相关关系，避免共享状态影响其他用例；不依赖长时间 `Thread.sleep`，通过现有测试时钟/会话夹具或受限配置验证时间边界。
   - 文件上传与下载复用既有测试 OSS 存储替身和最小合法 PNG/PDF 样本；需要验证容器层 `max-file-size=21MB`、`max-request-size=22MB` 或 multipart 结构边界的用例使用随机端口嵌入式服务器和真实 HTTP multipart 请求，其他上传/格式/权限用例使用 MockMvc multipart。
   - 测试只使用合成用户、客户、任务、通知、文件与临时目录；每个测试结束清理临时对象或在事务回滚范围内执行。

3. **权限、会话与 SQL 断言策略**
   - 每个拒绝类用例同时执行对应正向对照（如 A 可读、B 被拒；管理员可处理、普通用户被拒），断言 HTTP 状态、业务错误码、响应正文不包含受保护内容，以及数据库关键表行数/字段在拒绝请求前后不变或按预期仅增加一条。
   - 认证/权限断言依据当前 OpenAPI 与 OpenSpec/控制器合同核对状态码和错误码，不硬编码与实际合同不一致的猜测；会话过期、停用、角色变更、刷新凭据同值复用、锁定等按当前 `AuthService`/权限合同验证。
   - SQL 注入用例固定一组只读合成载荷（引号、注释、布尔、UNION、堆叠、时间盲注、通配符），对登录、任务、通知、客户和日志等查询接口验证参数绑定、类型拒绝、无 500/SQL 异常泄露、不扩大可见范围；二次注入用例先经业务写入再检索。
   - SQL-01～03 的静态核对通过 `bash security/run-security.sh static` 执行 `python security/check_sql_review.py`：`security/sql-review.json` schema 为 `{version: 1, entries: [{id, endpoint, file, symbolKind, symbol, signature, queryKind, bindingForm, requiredTokens: [string], forbiddenPatterns: [string]}]}`；`id` 为 SQL-01/02/03，`symbolKind` 为 method/field，方法 `signature` 为参数类型紧缩逗号序列（忽略参数名/空白/注解，字段固定为 `"(field)"`），`queryKind` 为 JPQL/nativeSQL/service-fragment，`bindingForm` 为 named-parameters/positional-parameters/fixed-query，`requiredTokens`/`forbiddenPatterns` 为源码片段字面文本（不得为空数组）；不设 `line` 字段。脚本内硬编码权威清单（键为 id、file、symbolKind、symbol、signature，JSON 条目集合必须与之完全一致，且每条 JSON 的 requiredTokens/forbiddenPatterns 必须分别包含该键的权威 token/模式，不能靠空声明绕过）：SQL-01 为 `TaskOperations.java::list(long,Collection,String,Instant,Instant,boolean,Long,boolean,boolean,Long,Long,int,int)`（必需 token：`normalizeKeyword(keyword)`、`repository.findSummaryRowsFiltered(`），`TaskRepository.java::findSummaryRowsFiltered(Collection,TaskStatus,String,boolean,Collection,Instant,Instant,Instant,Instant,boolean,boolean,boolean,boolean,boolean,Integer,Collection,Long,boolean,boolean,Long,boolean,boolean,Integer,Long,Long,boolean,Long,Pageable)`（必需 token：`@Query(value = LIST_SELECT + FILTER + FILTERED`、`@Param("keyword") String keyword`、`@Param("associatedOnly") boolean associatedOnly`），以及 `TaskRepository.java::KEYWORD_FILTER` 字段（必需 token：`LOCATE(LOWER(:keyword)`、`:searchPeople = true AND u.id IN :searchUserIds`）；SQL-02 为 `CustomerOperations.java::likePattern(String)`（必需 token：`.replace("!", "!!")`、`.replace("%", "!%")`、`.replace("_", "!_")`）、`CustomerOperations.java::page(PermissionEvaluator.UserFact,String,int,int)`（必需 token：`likePattern(keyword)`、`PageRequest.of(page, size)`、`countSearch(pattern, visibleUser, now)`、`searchPage(pattern, visibleUser, now,`）、`CustomerRepository.java::searchPage(String,Long,Instant,Pageable)` 与 `countSearch(String,Long,Instant)`（必需 token：`c.name like :pattern escape '!'`、`:pattern is null`、`:visibleUserId is null`、`cu.revokeAt is null or :now < cu.revokeAt`）；SQL-03 为 `TaskOperations.java::list(...)` 与 `CustomerOperations.java::page(...)`（必需 token 均含 `PageRequest.of(page, size)`，禁止 token 为 `PageRequest.of(page, size,`）。所有条目禁止 `"${"`，`TaskOperations.list` 与 `CustomerOperations.page` 另按上述禁止动态排序 token。校验算法：符号按文件内同名声明精确解析，方法须唯一匹配参数类型签名（0 个为缺失、多个为歧义均失败），字段须匹配类型声明；仅行号漂移不影响定位，方法改名/签名变化/字段改名或类型变化失败；文件必须位于仓库内且清单键集合与权威清单完全一致。退出码固定：JSON 缺失、不可读或 JSON 语法解析失败为 2；schema 字段缺失/类型错误/枚举非法、条目键集合与权威清单不一致、文件缺失、符号缺失或歧义、签名不匹配、任一必需 token 缺失或禁止 token 出现为 1；全部通过为 0。该命令与 SQL-01/02/03 的 JUnit 行为测试共同构成机械检查。
   - 文件用例校验数据库记录、对象键/存储对象和审计变化，不使用真实敏感文件；路径穿越样本确保不会写到测试存储根目录之外。

4. **运行入口、报告与脱敏**
   - 新增 `security/run-security.sh`，至少提供：
     - `suite`：在配置好的隔离 MySQL 测试库上运行四个 Security 测试类（Maven `-Dtest=...` + 测试环境变量）；退出码 0 表示全部所选测试通过，1 表示测试失败，2 表示环境/前置失败。
     - `static`：执行 `python security/check_sql_review.py`，校验 `security/sql-review.json` 列出的相关查询实现定位与参数绑定结论仍存在于源码；退出码 0 表示清单完整，1 表示缺项或源码漂移，2 表示清单不可读。
     - `sqlmap`：对本机隔离服务执行规划中的只读 sqlmap/等价扫描并输出脱敏摘要；参数可使用 `--base-url`（默认 `http://127.0.0.1:18080`）、`--evidence-dir`（默认 `security/evidence/sqlmap`），凭据只从运行环境变量 `SECURITY_SQLMAP_USER`/`SECURITY_SQLMAP_PASSWORD` 读取，先 `POST /api/auth/login` 仅换取内存会话令牌（login 本身不纳入扫描，SQL-04 覆盖），后续请求通过 `Authorization: Bearer <token>` 头认证。脚本先以同一合成会话从列表接口确定真实可见目标：`GET /api/customers?page=0&size=20` 取首个客户 id、`GET /api/tasks?page=0&size=20` 取首个任务 id、`GET /api/journals/recent?creatorId=<uid>&page=0&size=20` 取首个日志 id；任一目标不存在/不可见或列表返回非 200，或目标 id 未能解析，脚本不得对占位/空目标扫描，写入 blocked 摘要并以退出码 2 结束。随后固定只读清单为 `GET /api/tasks`（keyword/status/associatedUserId/creatorId/responsibleUserId/page/size）、`GET /api/notifications`（page/size/filter/category）、`GET /api/notifications/unread-count`、`GET /api/customers`（keyword/page/size）、`GET /api/customers/{首个可见客户 id}/liaisons`（page/size）、`GET /api/tasks/{首个可见任务 id}`、`GET /api/journals/{首个可见日志 id}`、`GET /api/comments`（targetType=TASK、targetId=首个可见任务 id、page/size）。调用 sqlmap 使用有效参数 `--batch --risk=1 --level=2 --flush-session --crawl=0`，并拒绝 `--dump`、`--file`、`--os-shell`、`--sql-shell`、POST/Burp 等写入或破坏性参数；无论退出码为何都写入 `summary.json`/`summary.md` 和脱敏日志。退出码分类：任一清单请求基线返回非预期 2xx/空目标、工具不可用/限流/目标非本机/连通失败或 sqlmap 因环境非零退出为 2（blocked，原因写入 summary）；sqlmap 输出识别到 injectable/vulnerable 标记或断言失败为 1；所有清单端点均成功完成且未发现注入为 0。
     - `report`：调用 `python security/report.py` 汇总 Surefire/JUnit 结果、静态核对与扫描证据，生成 `security/security-report.md`；退出码 0 表示报告生成成功，1 表示缺少必要证据或结果解析失败。
   - `security/security-report.md` 按 `openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 的用例编号逐项记录状态（通过/失败/跳过/阻塞）、实际响应摘要、数据变化、测试名/证据位置；阻塞与失败项记录原因、复现步骤与复测结果。`openspec/changes/add-security-tests/Pandora后端安全测试方案.md` 的用例定义和预期不因实现结果被改写。
   - 原始日志、命令输出与测试证据放入 `security/evidence/` 或临时报告目录，提交/发布的报告中不保存明文口令、访问/刷新令牌、真实客户正文、完整请求头或敏感文件内容；只保留合成标识与断言统计。

5. **运行环境与前置流程**
   - 复用仓库现有 MySQL 测试准备流程与 Flyway 迁移；不绕过测试 profile、鉴权或数据库约束，不用生产数据库、真实账号或真实 OSS。
   - 报告记录实际执行提交、`a2b3bbcd` 基线对照、测试库配置、JDK/操作系统版本、执行命令和日期，便于复现。
   - 现有测试若已精确覆盖某条用例，可在实现阶段复用；若断言弱于用例预期，则补充新测试或增强夹具，不能仅以“已有测试”替代。任何对 test-plan 中 test/check locator、Assertion scope 或 Coverage note 的新增或修改都先更新计划并发起新的独立 Anvil 复审，通过后才继续 apply；不得在实现中静默替换 locator。

## Risks / Trade-offs

- 56 条用例数量较多，完整实现和执行耗时较长；按类别分组运行并保留逐用例方法，允许对需要外部工具（SQL-09）或容器层 multipart（FILE 边界）的项单独标记阻塞。
- 部分认证/权限边界依赖时间、锁定阈值、刷新同值复用和角色变更；使用真实 MySQL 测试夹具时需避免测试之间状态串扰，新增夹具应保持可控时钟/短配置或独立测试库快照。
- 文件测试同时涉及服务层格式/权限和容器层上传限制，MockMvc 可能绕过容器限制；对 FILE-03/07/09 的容器限制用例必须走真实 HTTP 服务器，否则报告不能宣称通过。
- SQL 注入工具在 Windows/无网络环境可能不可用或依赖外部安装；工具不可用时只能记录已完成的手工载荷对照，不能把 SQL-09 伪装为通过。
- 发现生产安全问题时不直接修复本 Change 的生产行为，避免把安全测试变更与业务修复混在同一变更中；失败与复测证据按方案记录。
