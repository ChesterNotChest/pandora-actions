# 实施验证记录

此文件记录三个模块的实现、逐条审计和本地验证证据；外部服务验证范围另行注明。

## 2026-10-16 权限持久化与公共异常

- `mvn.cmd -B -o -f pandora_server/pom.xml test`：17 项通过，0 失败、0 错误；包含权限纯判定及 HTTP 错误映射。
- 使用本机 MySQL 9.3.0，在工作区 outputs 下创建独立数据目录，仅监听 127.0.0.1:13316；不使用已有 MySQL 服务或业务数据库。
- 隔离库 `pandora_goal_journal_test` 首次启动：Flyway V1、V2 成功，Hibernate `ddl-auto=validate` 成功。
- 设置 `PANDORA_MYSQL_TEST=true` 及隔离库连接环境后运行同一 Maven 命令：20 项通过，0 失败、0 错误、0 跳过。执行日志为本地产物 `outputs/goal-journal-mysql/maven-test.log`，不纳入提交。
- `RolePermissionMysqlTest` 在真实库逐格比较全部 70 项权威配置；同键重复配置保留 id；不同准则返回 409，原配置不变；停用 jrpc 可保留存储，但枚举及配置入口拒绝此资源。测试事务回滚测试数据。
- HTTP 测试证明错误请求体、缺失及错误类型的查询参数返回 400 和字段错误；乐观锁失败返回 409；权限拒绝返回 403；响应不含解析器输入及内部异常详情。原有 500、中文及响应结构测试保持通过。

## 2026-10-16 可信认证与会话

- 真实 MySQL + MockMvc 测试两次通过：25 项，0 失败、0 错误、0 跳过；日志为 `outputs/goal-journal-mysql/maven-auth.log` 与 `maven-auth-regression.log`。
- 四种管理职位可登录管理端，员工管理端登录返回 403，但可使用员工端；管理会话的下一次请求读取当前职位，降级后立即拒绝管理请求，员工端会话继续有效。
- 伪造身份头、伪造令牌、过期、已撤销和停用用户会话均被拒绝；重复退出不恢复会话。相同密码随机盐不同，数据库仅存会话令牌摘要。
- 不存在账号、密码错误与停用账号响应一致；失败计数跨请求提交，达到阈值后暂时拒绝登录并记录保护事件。回归修正覆盖认证数据库失败前也清空密码字符数组、工作因子上下界一致。
- 登录测试为每个用例使用独立来源标识和不存在账号，避免重复运行累积限流造成互相污染。
- 加入目标实体及 V4 迁移后再次执行完整测试：25 项通过，0 失败、0 错误、0 跳过；Hibernate 结构校验通过。日志为 `outputs/goal-journal-mysql/maven-goal-schema.log`。此结果仅证明迁移/映射与既有回归，不证明尚未实现的目标业务。

## 2026-10-16 目标业务与主页配置

- V5 独立配置根和十个可清空复用的槽位已在隔离 MySQL 应用；配置选择及顺序不写入目标实体，仓储无物理删除方法。
- 完整回归 31 项通过，0 失败、0 错误、0 跳过；新增 `GoalMysqlTest` 六项真实数据库及 HTTP 测试。日志 `outputs/goal-journal-mysql/maven-goal-business.log`。
- 五职位均可读取，只有管理员与创始人可写；创建者和 id 不随编辑改变。无权、空原文和过期版本不改写既有数据；HTTP 验证错误状态字段、未认证及职位降级后伪造头不能提权。
- 归档仍计数、逻辑删除不计且记录保留；数据库投影按 id 稳定分页，明确 total/last，超末页成功为空。
- 有序配置重复、超十条、不存在引用及已归档引用拒绝；归档/删除与配置移除同事务、压紧顺序、不自动补位。外层事务失败验证内容、时间、状态和配置整体回滚。
- 两线程以同一配置版本竞争归档与配置，结果恰为一个成功、一个 409；最终配置不含已归档目标。服务端时间统一微秒，避免首次响应和 MySQL 再读精度差异。

## 2026-10-16 日志与报告事务

- `maven-report-fixed.log`：完整 Maven 回归 44 项通过，0 失败、0 错误、0 跳过，真实 MySQL 应用 V1–V7，Hibernate 结构校验通过。
- 日志同人同日重复及两个并发首次保存保留同一 id；历史和未来日期拒绝，模拟东八区午夜跨日后再次校验失败并回滚原文。区间、最近十天实际记录分页、权限及绿墙删除排除通过。
- 报告测试使用模型替身；独立 JDBC 读取证明调用模型之前原文已提交，模型接收原文及年龄、职位、MBTI。原文失败不调用模型；模型或报告落库失败均保留原文；已有报告失败不被替代为伪成功；旧分析晚到不能覆盖新结果。
- 模型输出校验覆盖固定键、重复键、类型、尾随数据、条目数量及 Unicode 码点限制。尚未使用外部真实模型服务验证，不将模型替身结果当作供应商连通性证据。
- `maven-http-contract.log`：新增测试后完整回归 46 项通过，0 失败、0 错误、0 跳过。本机 HTTP 服务检查兼容端点路径、Bearer 认证、配置模型、JSON Object 模式和原文上下文；截断、503 和缺失配置均明确失败且无额外重试。MockMvc 证明报告失败时 HTTP 502 仍含 `data.saved=true` 和可读取原文；直接 PUT 报告返回 405 且不写入报告。

## 2026-10-16 最终回归与管理端准入

- `scripts/ci/run_checks.py backend` 通过：Maven verify 在隔离真实 MySQL 上运行 46 项测试，0 失败、0 错误、0 跳过；JaCoCo 行覆盖 567/610（92.95%，较既有基线 +51.92 个百分点），分支 237/303（78.22%，+78.22 个百分点）。日志 `outputs/goal-journal-mysql/backend-verify-final.log`，机器报告 `.ci-artifacts/backend-coverage.json`。
- `flutter test --no-pub --coverage`：8 项通过，覆盖未登录阻止访问、登录后路由、降级下一次跳转清除管理会话并返回登录页及两端根类型隔离。行覆盖 148/187（79.14%，较既有基线 +0.09 个百分点），分支未采集。机器报告 `.ci-artifacts/frontend-coverage.json`；统计沿用仓库报告脚本，排除生成代码，不排除普通业务代码。
- `flutter analyze --no-pub` 无问题；`flutter build web -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn --no-pub` 成功。Wasm dry-run 警告不影响本次 JavaScript Web 构建；日志 `outputs/goal-journal-mysql/flutter-admin-final-build.log`。
- `openspec validate --all --strict`：49 项通过、0 失败（48 份主规格与本变更）。
- 逐条审计见下表。Q-80、Q-81 保留待答复，当前处理已在唯一台账说明；不将其写成已确认主规格。

## 2026-10-16 派生契约与客户端

- `scripts/ci/check_contract.py --refresh` 使用独立 `pandora_ci_goal_journal` 数据库和脚本自行启动/关闭的临时服务，从 `/v3/api-docs` 导出，刷新服务端与客户端两份一致的契约快照。
- Maven package 成功；既有 `scripts/generate-clients.sh` 成功生成全部 Dart 文件，未手工编辑生成物；随后 `flutter analyze --no-pub` 无问题。完整日志为 `outputs/goal-journal-mysql/contract-refresh.log`。
- 刷新并暂存完整生成物后，非 refresh 的 `scripts/ci/check_contract.py` 再次启动隔离服务导出，实际 OpenAPI 与两份快照一致；重新生成后无 Git 差异，无未跟踪生成文件，分析通过。日志 `outputs/goal-journal-mysql/contract-final-drift.log`；该检查验证候选提交内容，不代表远程 CI 已执行。
- `git diff --check` 通过；仅有工作副本换行转换提示，无空白错误。

## 逐条规格审计（交付前复核）

下表以主规格 Requirement 为单位定位实现和证据；只有已验证的行才计入完成。依赖中的组织、任务页面与业务写入没有在本变更中实现，也不以通用权限判定测试冒充这些模块的端到端验证。

| 主规格条款 | 实现及当前证据 |
|---|---|
| goal：原文、创建者、时间、两态 | Goal、V4；GoalMysqlTest 验证字段、两态和外键，HTTP 不接受伪造创建者 |
| goal：编辑保留身份并记录时间 | GoalService；真实 MySQL 编辑与拒绝写入测试 |
| goal：归档与展示配置同事务 | GoalService、GoalHome、V5；回滚与双线程竞争测试 |
| goal：目标资源权限 | PermissionService；五职位读取及管理员/创始人写入测试 |
| goal：十大动向独立有序配置 | GoalHomeSlot；重复、超量、无效引用、顺序及移除不补位测试 |
| goal：集合与计数 | GoalRepository 数据库投影；归档计数、删除排除、稳定分页与超末页测试 |
| goal：统一错误族 | GlobalExceptionHandler、GoalMysqlTest、GlobalExceptionHandlerTest |
| journal：身份、原文、日期与创建人 | Journal、V6；原文保真、外键及不可变身份测试 |
| journal：人日唯一 | 唯一约束、创建人行锁；同日改写及并发首次保存测试 |
| journal：当天可改、历史只读 | BusinessDate、JournalWriter；历史、未来及东八区午夜跨日回滚测试 |
| journal：日志资源权限 | JournalAccess；本人、严格下级、同级和管理员测试 |
| journal：保存独立于报告 | REQUIRES_NEW 原文事务；模型调用前独立 JDBC 读取及模型/报告落库失败测试 |
| journal：不产生 AI 拆解记录 | 输入为 JournalView 原文列表；模型请求与迁移审查，无拆解表或任务写入口 |
| journal：区间与最近十天 | JournalReader、JournalRepository；四个实际日期、倒序分页、非法区间及用户不存在测试 |
| journal：绿墙 | 数据库按日聚合；改写单计、删除排除、权限范围及无个人明细测试 |
| journal：统一错误族 | MockMvc 验证 400/401/403/404/409 及保存后独立 502；落库失败测试 |
| role-permission：职位与权限关系、三段、五准则、两操作、七资源 | RolePermission、PermissionRule、枚举；解析与逐准则单元测试 |
| role-permission：无下级退化、严格层级 | PermissionEvaluatorTest；员工仅自己、管理员与创始人同级 |
| role-permission：持久配置、权威矩阵、唯一准则 | V2、RolePermissionRepository；真实 MySQL 逐格比较 70 项及同键幂等/冲突 |
| role-permission：资源事实与业务前提 | ResourceFacts、JournalWriter、GoalService；关联人与创建者分离、日期及目标写入约束测试 |
| role-permission：拒绝不枚举对象 | 统一 FORBIDDEN；认证/授权 HTTP 区分，集合在数据库过滤后分页与聚合 |
| role-permission：系统报告独立 | JournalService、ReportStore；用户无报告写入口，保存后系统生成成功测试 |
| role-permission：独立审核资格 | canAudit 单元测试严格比较创建者职位，不授予一般编辑；任务业务接口属于后续模块 |
| role-permission：管理端当前职位准入 | AuthMysqlTest 验证四职位、员工拒绝及降级后的下一请求；AdminSession、AdminApp 与 Flutter 路由测试验证前端清除管理会话并返回登录页，员工端状态独立 |
| role-permission：jrpc 停用保留 | 无活动枚举；真实 MySQL 历史配置保留与拒绝重新配置测试 |

报告依赖另外验证了固定三键、重复键拒绝、条目和 Unicode 长度、原文与个人上下文、报告身份保留、旧分析晚到拒绝、缺席与最近失败可区分。外部真实供应商尚未调用，不据本机 HTTP 替身声称实际模型内容质量或连通性已验证。

## 重跑隔离 MySQL 测试

启动专用 MySQL 并准备空测试库后，设置 `PANDORA_MYSQL_TEST=true`、`DB_HOST`、`DB_PORT`、`DB_NAME`、`DB_USER`、`DB_PASSWORD`，再运行上述 Maven 命令。未启用开关时真实 MySQL 测试明确跳过，不以普通单元测试替代数据库验证。
