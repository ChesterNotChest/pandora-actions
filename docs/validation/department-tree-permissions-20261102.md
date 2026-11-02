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
