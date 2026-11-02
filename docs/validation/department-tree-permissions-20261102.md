# 职工树显示与组织范围权限验证

验证日期：2026-11-02。开发基线为 `a345a102`，验证包含本次未提交修改。用户已审阅截图并明确授权提交到 `feat-modify-department-tree-display`、创建面向 `dev` 的 PR。

## 行为范围

- 团队长的下级仅为本人负责的有效团队内员工；同部门其他团队员工不因此获得授权。
- 部门老总的下级为本人负责的有效部门内团队长、员工，包含下属团队成员与部门直属员工。团队加入流程要求成员先有对应部门关系。
- 创始人按严格较低职位判断下级，不受部门、团队限制；管理员与创始人同级，不互为下级。
- 任务、日志的范围和实际审核使用当前组织事实；本人及有效任务关联权限保留，关联不授予审核资格。
- `user.view` 仍对所有职位完全放行。日志或任务查询受限的人员只置灰，不显示锁或“无权限”文字；沿用已确认的无业务点击、无弹窗行为。

## 验证结果

| 检查 | 结果与边界 |
| --- | --- |
| Flutter 全量测试 | `flutter test --no-pub`：2854 项全部通过；对应随后删除锁和文字之前的版本 |
| 仅置灰修订的相关测试 | 人员查找页面、头像、API 三个文件：14 项全部通过；另一次任务详情夹具收敛后 20 项全部通过 |
| 前端静态分析与格式 | 改动范围 analyze 无问题；Dart 格式检查无变化 |
| 后端相关回归 | 348 项中 291 项执行通过、57 项按原有条件跳过，零失败、零错误 |
| 最终组织数据库用例 | `OrganizationSubordinateSqliteTest`：7 项全部通过，零跳过；使用隔离 SQLite 实际执行生产 JPQL |
| OpenSpec | 归档前 1.14.1 全量 strict 70 项通过；归档后全量 strict 69 项通过（活动变更减少 1 项） |
| 截图 | 当前生产 `PeopleLookupPage` 构建后实际渲染，团队长、部门老总、创始人视角均已检查；数据为本地样例，不是实际登录后端联调 |

后端相关回归命令：

```powershell
./mvnw.cmd -B -ntp '-Dtest=OrganizationSubordinateSqliteTest,Permission*Test,UserTaskActorFactsTest,Task*Test,!TaskMergeCompositionMysqlTest,Journal*Test' test
./mvnw.cmd -B -ntp '-Dtest=OrganizationSubordinateSqliteTest' test
```

组织数据库用例覆盖：

- `departmentIncludesDirectAndBothTeamMembersButNotOtherDepartment`：部门直属、两个下属团队、其他部门拒绝；同时核验日志、任务、人员级查询、任务范围与审核。
- `teamLeadExcludesOtherTeamEvenInSameDepartment`：本人团队允许，同部门其他团队拒绝，本人目标仍可访问。
- `founderUsesLowerPositionsWithoutOrganizationalMembership`：创始人跨组织访问与同级审核边界。
- `leadershipMembershipAndStatusChangesRevokeImmediately`：负责人、团队成员关系、团队和部门状态变更立即收窄范围。
- `multipleDepartmentsAreUnionAndRevokedRelationsDoNotAuthorize`：多个负责部门并集、部门关系失效、账号停用、取消负责人。
- `commentsAndTagsInheritCurrentTargetViewScope`：附属评论和标签的共享目标授权随任务、日志及组织撤权变化。
- `effectiveSelfAssociationSurvivesOrganizationBoundaryButDoesNotGrantReview`：本人有效任务关联保留，失效关系不授权，关联不授予审核权。

验证还发现本人访问资源时不必要查询下级集合的问题，已在权限入口先判断本人及不依赖下级的准则，相关任务重提与审核回归通过。

## 未完成的环境验证

后端全量初轮执行 1002 项：5 个断言失败、24 个错误、174 项跳过。断言问题已通过测试夹具适配及本人访问修复，在上述相关回归中解决。24 个错误来自以下四组测试的数据库连接或上下文初始化失败：

- `FrontendCredentialFlowMysqlTest`
- `OrganizationBusinessIntegrationTest`
- `OrganizationSummaryQueryTest`
- `TaskMergeCompositionMysqlTest`

没有更改连接配置或跳过断言来宣称全量通过。MySQL 方言、并发锁和真实身份数据联调尚未验证；SQLite 结果不能替代这些检查。远程 CI 状态另行核对，本报告不宣称 CI 或生产验证通过。

## CI 失败修复与复验（2026-11-03）

远端 PR #53 的 Actions 运行 `41469420260` 在 backend/frontend 两个 job 失败；quality-gate 仅汇总这两个 job。修复在隔离工作树完成，未推送、未合并。

### 后端：4 个断言失败 + 12 个错误

全量结果 `Tests run: 1012, Failures: 4, Errors: 12, Skipped: 1`。失败集中在 `JournalMysqlTest`、`TaskMergeCompositionMysqlTest`、`AnnotationMysqlTest`、`AuditTrailMysqlTest`、`TaskContractMysqlTest`、`TaskRelationConcurrencyMysqlTest`、`TaskTargetOverviewMysqlTest`、`TaskTargetPersonMysqlTest`，均表现为新的组织范围拒绝（403 / 无权限）。

根因不是生产查询，而是测试身份替身 `ModuleTestConfiguration.TestUsers` 只保存职位，没有组织下级事实；旧用例因此默认“部门老总/团队长可按职位看所有低职位人员”。修复：

- `TestUsers` 增加显式 `subordinate(actorId, targetId)` 声明，并在计算 `subordinateIds` 时继续要求职位严格更低；角色被提升后声明立即失效。生产组织查询仍由 `UserFactsAdapter` 的执行路径覆盖。
- 8 个受影响测试声明当前部门/团队下级；`TaskMergeCompositionMysqlTest` 的关联可见性用例补建真实部门，并在团队关系与任务关联都清空后断言 403，验证撤权而非保留旧职位特权。

本地使用隔离 MySQL 8.4.10 容器（非 CI runner）复验：

- 定向失败类：`Tests run: 71, Failures: 0, Errors: 0, Skipped: 0`。
- 全量 `python scripts/ci/check_backend.py`（即 `mvnw -B -ntp clean verify`）：`Tests run: 1012, Failures: 0, Errors: 0, Skipped: 1`；`BUILD SUCCESS`；行覆盖率 92.21%、分支覆盖率 78.13%；生成唯一 `server-1.0.0.jar` 与 manifest。
- 说明：后台 PowerShell 管道回传的进程码为 1，但 Maven 与 checker 均已打印 `BUILD SUCCESS`、覆盖率及 artifact manifest；这是 PowerShell 将 stderr 计入管道状态导致的包装层现象，不是测试失败。

### 前端：测试全通过，仅报告上传失败

job `125358761635` 的步骤结论：checkout、工具链、`run_checks.py frontend`、`frontend-build` 均为 `success`；唯一 `failure` 是 `actions/upload-artifact` 的 `Upload progress stalled`（5 分钟后报错，16 分钟后才补传 82,074 字节）。远端日志同时记录 `🎉 2854 tests passed.`。这不是前端代码失败。

修复：`ci.yml` 中 backend/frontend/contract 的诊断报告上传步骤增加 `continue-on-error: true`。测试、分析、构建等必需步骤仍会失败并阻断 quality-gate；只有报告上传的网络/服务停滞不再否定已通过的检查。该处理与正式规格“检查报告与必需检查分离”一致。

本地复验：

- `flutter test --no-pub`：2854 项全部通过（`All tests passed!`）。
- `dart format --output=none --set-exit-if-changed lib test tool`：606 个文件，0 变更，退出 0。
- `flutter analyze --no-pub`：`No issues found!`，退出 0。
- 定向人员查找/任务详情用例 33 项通过。

### 规格与基础设施

- `python scripts/ci/run_checks.py specs`：`Totals: 69 passed, 0 failed (69 items)`，退出 0；归档目录保持原状。
- `python scripts/ci/run_checks.py infrastructure`：`Ran 105 tests ... OK (skipped=5)`，退出 0。

### 仍未验证

- 未推送，因此没有新的远端 Actions 运行；上述 job 结论是修复前的失败证据，不是修复后的 CI 通过证据。
- 本地 MySQL 为 Docker 8.4.10，不能替代 CI 自托管 runner 的 MySQL 方言、并发锁与真实账号数据联调。
- 未在本地复现 artifact 上传停滞；`continue-on-error` 只保证该基础设施失败不再使检查变红，不保证报告一定上传成功。
