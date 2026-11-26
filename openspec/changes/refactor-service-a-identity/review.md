# Review

## Review Record

- Change: refactor-service-a-identity
- Reviewer: Codex 主审；本轮直接核对实现，覆盖原实施自审记录。
- 审查分支及提交：`origin/feat-refactor-service-a-identity`，`fbd978ada5d4d26c761d994066f640fd356982c6`。
- 对比基线：`b25a49dae683074f52f7bffa2a97204329cf214c`；这是本分支与 dev 的共同基线。dev 后续 CI 修复单独保留，不算作 A 新增行为。
- Reviewed plan: 本目录 proposal.md、design.md、test-plan.md、tasks.md、.openspec.yaml；主规格 standard--code-style、standard--backend-server-foundation，以及原用户/认证/头像相关业务合同。
- 规格来源：沿用已分配的 A change；`schema: anvil`、`skip_specs: true`，未另建业务 SPEC。审查使用原 test-plan 的业务回归与 Agent 完成检查。
- Access: 只修改本 review.md；未修改生产代码、测试、SPEC、QUESTIONS 或其他分工；审查及清理结果随本分支提交并同步 PR #100 的正式 Request changes review。
- Invalidation scope: 实现、依赖接线、事务属性、文件去向、原测试输入/断言、设计或映射有语义变化时重新审查。

## Findings

### 1. [P2] UserNamesAdapter 仍自行开启只读事务

- 定位：`pandora_server/src/com/pandora/server/repositories/UserRepository/UserNamesAdapter.java:26`。
- 依据：design.md 第3节明确要求“UserNamesAdapter 删除原类级自动只读事务，由既有 Service 读取入口覆盖”；事务入口与实现层的边界同时引用 standard--backend-server-foundation。
- 实际实现：搬入仓储后仍保留类级 `@Transactional(readOnly = true)`，所以直接调用姓名事实适配器仍会自行创建事务，未按既定设计将该边界交回 Service。
- 修正：删除该类级自动事务，沿现有 Service 读取入口核对调用；用户锁适配器的 `MANDATORY` 必须保留，不能一起删除。复跑实际涉及姓名读取的部门、团队及用户回归。

### 2. [P2] 标量投影额外拆成了计划未允许的 DTO 文件

- 定位：`pandora_server/src/com/pandora/server/repositories/UserRepository/ScalarRecord.java:14`、同目录 `UserRepository.java:291`。
- 依据：design.md 第3节要求在既有 UserRepository 中扩展 `findFreshIdentity`，返回 id/position 的“内嵌投影”；固定执行方式要求避免额外拆 DTO 文件。
- 实际实现：新增独立的公共 `ScalarRecord.java`，JPQL 构造表达式及内存仓储共同依赖它。查询字段与 ENABLED 过滤保持正确，但投影的最终落点偏离了已给定设计，增加了一个额外文件。
- 修正：把投影收回既有 UserRepository 文件中的内嵌类型，同步查询和内存仓储接线；继续使用绕过一级实体缓存的标量读取，保留原状态过滤，不能退回重复 findById。

### 3. [已直接清理] 收尾提交混入无关成果及明确禁止的 SPEC 检查脚本

- 定位：`fbd978ad` 新增的 `outputs/` 下 293 个文件，另有 `openspec/changes/add-user-avatars/evidence/profile-avatar.png`；其中 `outputs/tools/check_parity.py:1`、`outputs/tools/verify_testplan.py:1` 是 SPEC/test-plan 检查脚本。
- 依据：proposal.md 的 Impact 与 design.md 的逐文件表限定了本轮交付；design.md 固定执行方式明确“不增加 SPEC 校验器、架构扫描器、新 CI 或仅断言命名/文档的测试”。
- 实际实现：上述文件均在最后的 A 收尾提交新增，包括其他 PR 的正文、头像备份、界面截图、临时工具。两个检查脚本虽然自称“不纳入版本库”，实际已经被提交。
- 修正：从本 PR 差异中剥离这些无关文件和检查脚本，只保留分工表规定的生产/测试迁移、机械引用调整、A 工件与该分支 Q。不要删除其他工作在本地保留的原始成果，也不要替换成另一套检查器。

### 4. [已恢复待办] 人事依赖接线仍待 B，却被计入全部完成

- 定位：`tasks.md:14` 的 2.3、`tasks.md:16` 的 2.4；`pandora_server/src/com/pandora/server/services/UserModule/UserOperations.java:131`；根 QUESTIONS 的 `feat-refactor-service-a-identity-1`。
- 依据：design.md 第3节规定 UserOperations 最终调用 B 的 `UserDepartmentModule.OrganizationPersonnelOperations`；test-plan 的 Agent 完成检查要求未完成接线保持未勾选。
- 实际实现：UserOperations 仍依赖原 OrganizationPersonnelService。QUESTIONS 已明确记录 B 尚未提供目标实现，但 2.3/2.4 仍全勾选并以已完成状态归档，完成标记与实际交接状态矛盾。
- 修正：保持 Q 原有格式和内容，保留 B 依赖待办；撤销尚未完成接线及包含该检查的总完成勾选。B 交付后再完成机械接线与相应回归，然后删除该 Q。A 不应提前实现 B 的算法或另造替代端口。本轮补跑的 MySQL 回归已经完成，不能再把缺少本地数据库作为这些测试的未执行理由。

### 5. [已直接修正] 实施提交的信息未遵守现行条目格式

- 定位：`c779c1c3`、`1b2c62c8`、`ad126f31`、`4c42f91a`、`1d958342`。
- 依据：standard--code-style 的“提交信息采用条目式格式”，关键词仅允许 NEW / AMEND / FIX。
- 实际实现：前五个提交采用 `refactor(user):` 或 `chore(refactor):` 前缀。
- 修正：整理提交信息时改为既定中文条目格式，保留原作者、贡献归属及有意义的批次边界；不得添加主审或用户的共同署名。
  - 本轮已将六条提交统一为中文 `- AMEND …` 条目格式，逐条保留原文件树、作者、提交者及时间；新增独立提交恢复未完成项的勾选状态。

## 已核对的实现与设计

| 原检查项 | 当前核实结果 |
| --- | --- |
| 第1表 26 个源文件去向 | 已逐文件核对；原 helper、窄接口与适配器按表归位，旧路径未留副本；ClientAddress 进入 controller。 |
| User / Auth / AuthSession 门面与实现 | 三个原大类各自对应一个 Operations，原业务实现整块搬入；门面保留业务公开方法、重载及原事务属性；未增加逐动作处理器。 |
| 头像实现 | AvatarService 保持简单 Service，原图像处理、路径、存储 helper 直接迁入 UserModule。 |
| 刷新事务与安全撤销 | AuthService.refresh 经 AuthSessionService.executeRefresh 的 REQUIRED / READ_COMMITTED TransactionTemplate 阶段调用真实实现；拒绝在事务提交后抛出；真实 MySQL 提交、家族撤销与并发刷新回归通过。 |
| Bean 与跨域调用 | AuthOperations 直接调用 AuthSessionOperations；SessionRevocation 只有后者一个生产实现；Spring 装配实际启动通过。B 接线待办见问题4。 |
| 引导管理员 | Runner 仅保留配置标准化与启动编排；原空库判定、配置/口令校验及写入整体进入 UserOperations，经 UserService.bootstrapAdmin 公共事务执行。 |
| 当前身份与锁 | findFresh 的 id/position、ENABLED 过滤保持；数据库原语进入仓储；UserLifecycleLockAdapter 保留 MANDATORY、no-op UPDATE、find、refresh 顺序。投影文件问题见问题2。 |
| 仓储及测试 | 两个既有仓储与 38 个测试/辅助文件按表搬移；38 份文件的原测试方法保留；跨包消费者仅做引用、构造器及必要可见性调整。 |
| 构建和断言 | Maven 主/测试源码根与排除规则保持；清理后重新编译及测试发现通过；原 SQL、参数化输入和断言保持。既有路径断言随目标包调整，未新增架构测试。 |
| 业务合同 | HTTP 路由与载荷、权限矩阵、任务状态、密码入口、锁序与失败效果保持；生产行为改动集中在设计规定的职责与事务落位。 |

## 实际验证

- 审查源快照：本次审查提交的 git archive，包含 pandora_server 与既有 scripts/ci；在本机 Jenkins 容器临时目录运行，未触碰 dev 服务或部署库。
- 实际构建：Maven `clean test`，选择 UserTest 中全部 32 个现有测试类，以及 AuthenticationPermissionAuditBoundaryTest、GoalFirstLoginAuthorizationTest、OrganizationPersonnelContractTest、OrganizationTaskNotificationSqliteTest、TaskPersonnelBusinessPathsMysqlTest、TaskMutationAtomicityMysqlTest、TaskArchiveWriteSerializationMysqlTest、JournalUserDisableConcurrencyMysqlTest、TaskSchemaContractTest。
- 环境：Jenkins 已有隔离 MySQL；`PANDORA_MYSQL_TEST=true`，后端库 `pandora_test_verify`，迁移测试使用既有独立迁移库。
- 结果：**397 个现有用例通过，0 失败、0 错误、0 跳过，BUILD SUCCESS**。其中 UserTest 264 个，其他边界与跨域回归 133 个；本轮新增用例 0。
- test-plan 原本未执行的本领域回归与四个跨域套件均已实跑；RefreshTransactionMysqlTest 3 个、AuthSessionRefreshMysqlTest 3 个、TaskPersonnelBusinessPathsMysqlTest 25 个、TaskMutationAtomicityMysqlTest 8 个、TaskArchiveWriteSerializationMysqlTest 3 个全部通过。
- 日志：本机 Jenkins 容器 `/root/jenkins_home/.config/pandora-network/review-a-fbd978ad-tests.log`；逐类 Surefire XML 位于 `/tmp/pandora-review-a-fbd978ad/pandora_server/target/surefire-reports/`。

## Verdict

VERDICT: REQUEST_CHANGES

核心搬迁及现有业务回归通过；修正上述设计落点、超范围文件和交付状态后复核。B 的待交接内容保留为明确依赖，不越界补写 B 实现。

## 本轮直接清理

- 替换原收尾提交 fbd978ad：清除其混入的 outputs/ 全部 293 个文件和另一 change 的头像证据图，共 294 个无关文件，其中 PNG 282 个。前五个实现提交保留。
- 原归档目录恢复为活动目录 openspec/changes/refactor-service-a-identity，六份工件及有效 QUESTIONS 记录保留；任务2.3、2.4恢复未完成，B 依赖仍按原 Q 跟踪。
- 禁止再次把其他任务的截图、备份、临时文档与脚本混入本分工提交；尤其不得提交新 SPEC 检查器。
- 问题1、2仍由实现方修正；六条提交信息格式已修正，未完成的仓储落点与全量回归检查已通过新提交取消勾选；本轮清理不改生产代码或测试。

## 主审 REQUEST_CHANGES 响应（2026-11-26）

- **[P2] 问题1 UserNamesAdapter 只读事务**：已删除类级 `@Transactional(readOnly = true)` 与对应 import；javadoc 明确读取事务交回既有 Service 入口，用户锁适配器的 `MANDATORY` 未动。涉及姓名读取的部门/团队/用户回归随本地 116 项复验全绿。
- **[P2] 问题2 标量投影额外 DTO**：已删除独立 `ScalarRecord.java`；内嵌记录 `UserRepository.ScalarRecord` 放回既有仓储接口，JPQL 改为 `select u.id, u.position ...` 标量行，接口默认方法 `findFreshIdentity` 装配为内嵌投影；`InMemoryUserRepository` 同步实现 `findFreshScalar` 并使用内嵌类型。`enabled` 过滤与绕过一级缓存的当前读保持，未退回 `findById`；Spring 上下文测试（SQLite 套件）与 116 项复验全绿。
- **[已直接清理] 问题3 无关文件/检查脚本**：本轮仅在恢复后的主审快照上修改生产/测试/工件文件；不提交 `outputs/`、头像证据、截图、临时脚本或任何新增 SPEC 检查器。提交仅暂存明确路径。
- **[已恢复待办] 问题4 B 依赖状态**：`tasks.md` 2.3/2.4 保持未勾选，`QUESTIONS feat-refactor-service-a-identity-1` 原样保留；3.1 在两项落点修正后勾选，3.3 待有库环境整套复跑后再勾选。test-plan 去除“本地缺 MySQL”的未执行理由，改为主审 Jenkins 397 项实跑通过的证据，并新增本轮 116 项复验记录。
- **[已直接修正] 问题5 提交格式**：后续提交采用 `- AMEND …` 中文条目格式，不添加共同署名。

复验：test-compile 通过；`UserLifecycleLockSqliteTest,OrganizationTaskNotificationSqliteTest,UserServiceTest,BootstrapAdminRunnerTest,AuthServiceTest,AuthSessionServiceTest,UserSearchSqliteTest` 共 116 项 0 Failures、0 Errors、BUILD SUCCESS。
