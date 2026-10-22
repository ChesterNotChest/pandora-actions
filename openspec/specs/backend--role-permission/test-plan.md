# backend--role-permission 测试覆盖

规格：[spec.md](spec.md)

本台账为本轮增量：只记录本 change 涉及或改变的 Requirement/Scenario；未涉及的既有映射未逐条重审。新增/变化行已复核实际断言与本轮运行结果。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 管理端登录不按职位拦截 | 员工以有效凭据登录管理端 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::employeeCanLoginToAdminConsole<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::employeeAdminLoginIsGrantedWithoutPositionGate | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 职位变化不使管理端会话失效 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::positionChangeDoesNotDenyAdminSession | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 凭据错误与停用账号仍被拒绝 | 已覆盖 | [AuthServiceTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthServiceTest.java)::credentialFailuresAreIndistinguishable<br>[AuthControllerTest.java](../../../pandora_server/src/com/pandora/server/tests/AuthControllerTest.java)::loginFailuresLogoutAndDisabledSessions | 已复核断言并运行；本轮结果与边界见下方验证记录。 |
| 管理端登录不按职位拦截 | 资源权限矩阵保持不变 | 已覆盖 | [PermissionEvaluatorTest.java](../../../pandora_server/src/com/pandora/server/tests/PermissionEvaluatorTest.java)::employeeHierarchyDegeneratesToSelfForEveryRelationship | 已复核断言并运行；本轮结果与边界见下方验证记录。 |

| 评论授权不授予高职位代删 | 本人评论 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::commentsOnlyAuthorMayDeleteEvenForAdministratorsAndFounders | 管理员、创始人和普通可见用户均不能删除他人评论；作者重复删除成功。 |
| 标签定义管理与目标标记分别授权 | 管理与选择分离 | 已覆盖 | [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::definitionsAreFounderOnlyAndValidated<br>[AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java)::targetResponsesIncludeFreshOrderedTags | 非创始人（含管理员）定义管理 403；管理员创建者可为进行中任务增标签；历史/关闭任务写入 409。 |

## 最近验证

- 时间：2026-10-22 +08:00；交付实现 `68d4f35`、`a07569b`、`88319b2`、`eb930f2`。
- 主 spec SHA256：`f3b29461e38781c925d14a55086fbb1bcc0430f094f09536ac4e24a3e2e51298`。
- 前端：`flutter test --no-pub --reporter expanded` → 2316 通过、0 失败、0 跳过；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1`。
- 后端对应认证/权限：`mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` → 23 通过、0 失败、0 跳过。仅对应本轮后端行；不代表数据库或外部模型全套通过。
- 构建：`flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` 成功；静态分析无问题。
- 后端全套真实 MySQL：`mvnw.cmd test`，`PANDORA_MYSQL_TEST=true`、`AI_REAL_MODEL_TEST=false` → 778 项中 777 通过、0 失败/错误、1 外部模型人工验收跳过；隔离库与账号已清理。
- 范围：本轮只更新上述变化场景；未受影响的既有条目与有效历史记录保留。完整验证及限制见 [verify.md](../../changes/refine-calendar-time-admin-scope/verify.md)。

## 本分支增量验证（feat-tag-n-comment）

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`5c610b4e124420ab11a7cfd2be2f28cf1ae341c7ee13350030dfefcd43cd89ea`。
- 评论/标签授权实现未改动既有矩阵；对应测试在 [AnnotationMysqlTest.java](../../../pandora_server/src/com/pandora/server/tests/AnnotationMysqlTest.java) 中通过真实 MySQL 执行。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）backend job 成功。
- 本轮本地未启动隔离 MySQL，未重复全量后端；最终精确 head 的 CI 以 PR 页面为准。前文的既有验证记录保留为历史实施证据。
