# Plan Review

## Review Record

- Change: single-admin-web-and-task-creation
- Reviewer: independent fresh-context Anvil reviewer
- Access: read-only, with review.md as the only write
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None.

### Non-blocking

- design.md:15 specifies status-query retry, a status response limited to pending or ready, and login-attempt protection for registration. Add concrete check locators for these design behaviors or record the remaining coverage gaps.
- test-plan.md:235 and test-plan.md:245 should specify a valid customer payload so POST /api/customers reaches the intended authorization check.
- specs/backend--user/spec.md:47 and specs/backend--user/spec.md:51 retain scenario titles from the old deployment workflow. The current scenario bodies express the new behavior. Align the titles and mappings when updating the plan again.

## Verdict

VERDICT: APPROVE

## 实现走审（2026-12-05）

- 审查提交：`df3d8eb8467d32d1f8de6d38095fcb8b16932e7b`，PR #120。
- 依据：本 change 的五份规格、design.md、tasks.md、test-plan.md，以及主规格既有资源权限边界。
- 实现结论：**LGTM，允许合入 dev。**

逐项核对了 Web 登录、会话恢复和受保护请求的管理员准入；账号口令与在职状态校验先于准入判断，既有资源权限继续生效。管理员创建任务沿用部门、关联人和客户绑定校验，仅创建动作即时通过，后续编辑、重提、验收仍采用当前审核规则；创建结果沿用现有通知事务。

核对了首次注册状态查询、固定配置码校验、事务内锁定、旧管理员会话撤销和降为员工、唯一新管理员约束，以及失败回滚和并发注册处理。Web 已接入注册表单、失败保留输入、成功返回登录；本人改密成功后清除原会话并重新登录。没有发现需要阻止合入的规格偏差。

验证结果：

- 后端 `AuthServiceTest`、`AuthControllerTest`、`AdminSetupFixedCodeTest`、`PermissionEvaluatorTest`、`TaskServiceTest`、`TaskCloseReviewTest`：94 项通过。
- 真实 MySQL `SingleAdminMigrationMysqlTest`：5 项通过，覆盖旧管理员替换、注册失败保留原状态、并发注册、第二管理员约束和空库注册；测试数据库已由用例清除。
- Web 管理员准入、认证适配、会话保护和登出测试：45 项通过；`single_admin_web_test.dart` 的注册入口、失败重试与改密交互：3 项通过。

本轮仅向本文件追加实现审查记录，保留上方计划审查的范围与结论。

## PR #120 归档收尾复核（2026-12-09）

- 复核身份：独立复核，非作者；仅向本文件追加，其它路径只读。
- 复核范围：只核归档收尾 delta，不重审已 LGTM 合入 dev 的 PR #120 原实现。读取五份 delta 规格、design.md、test-plan.md、tasks.md，以及工作树中相关源/测试 diff；未切分支、未提交、未归档、未启动测试或 SQL。
- 原实现 LGTM 记录保持上方不变。

### 核对结果

1. **RENAMED 规格**：`specs/backend--role-permission/spec.md` 与 `specs/frontend--admin-shell/spec.md` 均以 `RENAMED Requirements` 正式登记 `管理端登录不按职位拦截` 改名为 `管理端仅允许当前在职管理员准入`，`MODIFIED Requirements` 同步使用新标题。旧标题只出现在 `FROM` 行，没有残留旧需求头。两份规格的既有场景名均保持不变；backend 场景明确只有管理员获得 Web 会话，frontend 场景明确非管理员凭据正确仍停留登录页。`test-plan.md` 对应需求头与 `tasks.md` 2.2 的引用已同步。
2. **53 场景映射**：五份规格与 test-plan 的场景名逐项一致，共 53 个；test-plan 共 110 条 `[X]` 定位、覆盖 31 个测试文件，文件、Java 方法名和 Dart 测试名均可解析。旧计划中的 `AdminTaskCreationMysqlTest`、`AdminTaskNotificationMysqlTest`、虚假 `single_admin_web_test.dart` 场景名及 `businessDenialKeepsAdminAdmission` 已不再被引用。31 条 Coverage note 未见“待补/TODO/待确认”占位；旧场景锚点（如“职位变化不使管理端会话失效”“职位变更不触发登录资格拒绝”）带保留说明，实际断言按当前规格的失权即拒绝/清理行为，不构成映射错误。
3. **新增后端三测**：
   - `TaskNotificationServiceTest::historicalCreatorWithoutCurrentRelationIsNotResultRecipient`：构造创建人 5、负责人 9、有效关联人 6，断言结果收件仅为 9、6，不含 5；单测报告 10/10。
   - `AdminSetupFixedCodeTest::repeatedWrongSetupCodesAreRateLimitedBeforeDatabaseReads`：使用真实 `LoginAttemptGuard`，连续三次错误设置码均 403，第四次 429，且 `jdbc`/`users` 无交互；单测报告 3/3。
   - `FrontendCredentialFlowMysqlTest::adminBusinessDenialKeepsWebAdmission`：真实 Web 会话以合法客户字段请求 `POST /api/customers` 得到 403 `FORBIDDEN`，错误字段无 `adminAdmission`，随后 `/api/admin/auth/me` 仍成功。该用例目前只有编译产物，没有 surefire 执行报告；本轮不将其记作 MySQL 已执行通过。
4. **前端重试修复**：`admin_setup_gate.dart` 只把重试按钮的 `setState` 回调从返回 `Future` 的表达式改为同步 block，消除了 Flutter 对 `setState` 回调返回 Future 的报错；`single_admin_web_test.dart` 新增注册/登录两个重试 case，验证实际再次查询、无异常、按新状态进入对应页面。`retry-widget.log` 5/5 通过，修改后的 5 个用例全部覆盖。
5. **既有结构失败边界**：`TaskSchemaContractTest` 的 `reviewPolicyTypeIsRetired` 通过；整类 13 项中 `activeTablesHaveEntityAndRepository` 因既有 `CustomerLiaisonRepository` 不在预期清单而失败，与本 delta 的审核策略退役断言无关，未扩 scope 修理。归档记录不得把该整类写成全绿。
6. **任务与主规格**：tasks 2.2/3.2 等仍未勾选，属于父端真实执行后的收尾动作，不按未实现判失败；主规格尚未同步，留给父端官方 archive 流程。用户 `pubspec.lock` 改动未纳入审查、未触碰。

### 非阻塞观察

- 历史创建人聚焦用例没有把创建人 5 标成在职且可查看。当前断言仍证明 5 不在收件集合，但如果未来回归把创建人重新加入候选、同时又保留在职/查看过滤，这个用例会继续通过，无法单独证明“无当前关系”是排除原因。若要在归档前收紧，最小改动是补 `active(5)` 与 `canView(5)=true`；否则在 Coverage note 记明该残余分支即可，不构成产品实现缺陷。
- 新增 MySQL 用例的 `[X]` 只代表源断言核实；test-plan 的 Coverage note 可补一句“已编译未执行”，避免后续把该行读成运行通过。
- `frontend-direct.log` 的 97/97 是本次 widget 修复前的基线；修复后只有 `retry-widget.log` 的 5/5 定向证据，没有重跑完整前端套件。鉴于改动只在 setup gate 及其测试文件，且 5/5 已覆盖该文件全部用例，不构成阻塞，但归档证据应如实区分。

### 验证边界

- `backend.log` 94/94 的时间早于新增后端三测；新增单测的 3/3、10/10 来自独立报告。
- `frontend-direct.log` 97/97 早于本次 widget 修复与新增重试 case；`retry-widget.log` 5/5 在修复后。
- 未启动 MySQL，未执行 SQL；`adminBusinessDenialKeepsWebAdmission` 的结论仅为源码断言核实。

### Verdict

VERDICT: APPROVE

收尾 delta 可接受，允许父端继续官方 archive 处理；不代替父端勾选 tasks、同步主规格或执行归档。

## 归档执行补记（2026-12-09）

- 已补强历史创建人用例：创建人 5 在职且有任务查看权限，仍因没有当前负责人或有效关联人身份而不接收结果通知。最终定向单测 `TaskNotificationServiceTest` 10/10、`AdminSetupFixedCodeTest` 3/3 通过。
- 本机未启动数据库的首次执行连接失败；启动独立临时 MySQL 并按仓库既有离线顺序初始化后，`FrontendCredentialFlowMysqlTest` 2/2、`SingleAdminMigrationMysqlTest` 5/5 全部通过，无跳过。前者已实际验证业务 403 不撤销管理员 Web 准入，以及改密、登出撤销真实会话。
- 前端认证基线 97/97 通过；本次重试修复后的 `single_admin_web_test.dart` 5/5 通过。注册状态查询失败后可正常重试进入注册或登录页。
- 五份正式规格及其测试映射按本 change 同步，保留未涉及的条款与映射；两处需求改名采用正式 RENAMED 记录，既有场景标识不变。主规格严格校验 77/77 通过，change 严格校验通过，7 项任务均已完成。
- 既有 `TaskSchemaContractTest.activeTablesHaveEntityAndRepository` 的仓储清单失败仍保留原记录，本次未修改该检查或仓储实现。

VERDICT: APPROVE

## 测试对接修复补记（2026-12-09，PR #120 收尾）

- 复核范围：本轮只改测试夹具与测试断言，未改产品约束、业务代码、主规格、CI 或 Jenkins 配置；未切分支、未提交/推送，未启动 SQL 或全量 CI。用户既有 `pubspec.lock` 改动未触碰。
- 失败分类：Jenkins 日志中大量 `Tests run` 失败的共同根因是 `app_user.uq_app_user_single_admin`。`ModuleTestConfiguration.TestUsers.persist` 按每次 `create(Role.ADMIN)` 插入一名新管理员，与单管理员唯一列冲突；另一类是同类的硬编码/原始 SQL 夹具（`TaskMergeCompositionMysqlTest`、`TaskArchiveWriteSerializationMysqlTest`、`OrganizationReadOnlyNoRepairMysqlTest`、`JournalUserDisableConcurrencyMysqlTest`、`TaskPersonnelBusinessPathsMysqlTest`、`UsernameCaseSensitivityMysqlTest`）在库中已有管理员时仍插入或改名第二行。还有少量用例仍按“管理员创建后待审核”断言，以及 `TaskSchemaContractTest.activeTablesHaveEntityAndRepository` 未纳入 V63 `liaison` 表。
- 夹具修正：
  - `TestUsers.create(Role.ADMIN)` 在真实 MySQL 夹具中优先复用当前夹具仍有效的管理员，其次接管库中已有当前管理员，无法复用时才插入唯一新行；复用/接管时只归一测试身份字段，不清除测试显式设置的组织字段。
  - 原始 SQL/JPA 夹具改为接管既有管理员；非自有行不删除，仍由原夹具/事务回滚负责。
  - `UsernameCaseSensitivityMysqlTest` 采用“先降级既有管理员、创建本用例管理员、清理时删除并恢复原管理员”的顺序，任何时刻最多一名管理员。
  - 需要两名管理员的旧用例按单管理员语义拆分：`EmployeeContractHttpTest` 用同一管理员携带为另一操作者签发的有效凭据验证操作者绑定；`NotificationJournalMaskingMysqlTest`、`NotificationMysqlTest`、`CustomerLiaisonMysqlTest` 的第二参与者改用与本用例断言无关的既有角色。
  - 管理员创建即时通过的断言已对齐 PR #120 设计；`TaskSchemaContractTest` 清单补入 `liaison`，数量保持 32 并继续执行一表一实体/一仓储检查。
- 验证：
  - `pandora_server/mvnw.cmd -B -ntp -DskipTests test-compile`：COMPILE SUCCESS。
  - 非 MySQL 定向测试：`TaskSchemaContractTest`、`TaskApiTest`、`TaskWriteValidationHttpTest`、`TaskDepartmentEligibilitySqliteTest`、`TaskPermissionPersonScopeTest`，合计 78 项，0 failures/0 errors/0 skipped。
  - 真实 MySQL 用例本轮未执行：`pandora-ci-mysql-verify` 由 Jenkins #140 独占，父端未宣布结束前不写入该库、不启动 SQL。因此 `AnnotationMysqlTest`、`OrganizationAccessEndToEndMysqlTest`、`TaskMergeCompositionMysqlTest`、`TaskPersonnelBusinessPathsMysqlTest`、`TaskHandoverPersonnelMysqlTest`、`TaskHandoverHistoryMysqlTest`、`LiteralKeywordMysqlTest`、`OrganizationReadOnlyNoRepairMysqlTest`、`TaskRelationConcurrencyMysqlTest`、`TaskTargetPersonMysqlTest`、`EmployeeContract*MysqlTest`/`EmployeeContractHttp*Test`、`UsernameCaseSensitivityMysqlTest`、`CredentialAccessLogTest`、`TaskHistoryMysqlTest`、`Audit*MysqlTest`、`Journal*MysqlTest`、`TaskArchiveWriteSerializationMysqlTest`、`TaskContractMysqlTest`、`Notification*MysqlTest` 等仍未取得本轮运行证据。
- 边界：不以编译或非 MySQL 结果替代真实 MySQL 结论；最终以父端 #140 日志与独立审核为准。

## 父端测试对接复核补记（2026-12-09）

- 已逐份复核上述测试改动，产品唯一管理员约束保持不变。移除共用夹具捕获数据库异常后回退的逻辑，直接复用既有管理员，数据库错误正常暴露；审计快照测试使用普通职位变更验证历史快照，避免额外创建管理员。
- 最终定向复测上述五类非 MySQL 测试：78/78 通过，无跳过。
- Jenkins #140 已完整结束：后端 2153 项，5 failures、115 errors、4 skipped；主要为旧管理员夹具、管理员创建即时通过的旧断言及遗漏的 liaison 清单。已按本节修正，等待下一轮真实 MySQL 验证。
- Flutter 镜像的 gzip 响应返回过期插件索引；仓库 Jenkinsfile、现有 dev Jenkins 及锁文件统一使用官方 pub.dev。锁文件只替换 133 项源地址，依赖版本与散列均保持原提交值。官方源已实际下载 flutter_local_notifications 23.0.4，未降低插件版本。
- 按已提交依赖版本构建 dev APK 成功，实际 APK 的 7 个原生插件注册校验通过；大小 77318914 字节，SHA-256 为 91725533827f3809acf704af6c079ee942175e6c70115729aeba0d6928b3cd0c。

## 集中对接验证（2026-12-09）

- Jenkins #142 完整执行后，后端 2247 项剩余 2 failures、6 errors：标签投影夹具复用了管理员的同日日志；并发测试清理时误删非本例拥有的管理员；失败审计测试仍向旧 TaskUserService 门面注入故障，实际写入已移到 TaskUserOperations。分别修正独立日志作者、用户清理归属和实际故障注入对象，产品行为及约束保持不变。
- 在现有 Jenkins 容器和真实隔离 MySQL 上定向预跑 AnnotationMysqlTest、AuditFailureMysqlTest、TaskRelationConcurrencyMysqlTest：58/58 通过，无跳过。
- 前端完整本地预跑为 3801 项通过、2 项失败；一项测试响应遗漏当前生成契约必填的 restrictedBusiness，已补齐并与时间选择器合计复测 39/39 通过。首页新增的用户 ID 展示已按用户要求删除；头像进入「我的」保留，主规格与测试映射同步修正，恢复无 ID 的截图基线。测试失败诊断图片加入忽略规则。
- 现有 Dart 格式器检出的 12 个文件仅统一排版；时间选择器使用等价空值调用表达式消除分析提示，边界选择行为由既有测试验证。静态分析无问题，845 个 Dart 文件格式校验通过。

## 全量检查与剩余夹具修正（2026-12-09）

- Jenkins #144 的前端 3803/3803 通过；后端 2247 项中 1 failure、7 errors 均来自两组日志夹具，另有 4 项既有跳过；契约检查通过，部署按失败结果拦截。
- 唯一管理员已有当日日志时，组织权限夹具复用该日志；同号评论、历史标签及创建窗口用例使用独立作者，保留原断言和一人一天一份日志约束。两组真实 MySQL 定向复测 44/44 通过。
- 通知插件附带的 Web Service Worker 加入未注册资源分类；现行通知能力仅在 Android 初始化，未知资源仍拒绝发布。现有资源分类测试 5/5 通过，完整 Web 构建通过，88 个原始资源与 20 个 gzip 资源校验成功。

VERDICT: APPROVE
