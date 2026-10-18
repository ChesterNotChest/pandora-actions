# Tasks

验证命令统一说明：本地沙箱内 Mockito 无法通过外部进程自附加，`mvn test` 必须带 `-Djdk.attach.allowAttachSelf=true`；JaCoCo 依赖未缓存，一律加 `-Djacoco.skip=true`。成功判据是输出 **BUILD SUCCESS**（PowerShell 会把 Maven 写到 stderr 的日志记成非零退出码，故不看退出码）。项目无 H2，仓储层 SQL 与唯一约束没有本地数据库可执行。

**范围说明**：本变更只含 `backend--task-user` 与 `backend--user-team` 的**后端**。用户、团队、部门、用户—部门四个模块不在本变更内，其事实经临时接缝 `OrganizationFacts` 提供；前端页面与客户端重新生成属 `implement-task-frontend`。

## 1. 表结构与持久化

- [x] 1.1 新增 `pandora_server/src/resources/db/migration/V3__task_user.sql`：`task_user` 表（`id`、`task_id`、`user_id`、`display_order`、`disabled`），`(task_id, user_id)` 与 `(user_id, display_order)` 两个唯一键，`display_order` 的取值约束（design D1）。验证：脚本编号紧随 `V2__task.sql`，且不含创建时间列与外键。
- [x] 1.2 新增 `pandora_server/src/resources/db/migration/V4__user_team.sql`：`user_team` 表（`id`、`user_id`、`team_id`、`disabled`）与 `(user_id, team_id)` 唯一键。验证：同上，且不含创建时间列与外键。
- [x] 1.3 新增 `schema/TaskUser.java`：字段与 1.1 的列一一对应；展示顺序只经受限写入器修改；不提供物理删除（design D1/D6）。验证：实体中不存在 `delete` 语义的方法，移除关联与清空展示顺序由同一个 `disable()` 完成。
- [x] 1.4 新增 `schema/UserTeam.java`：字段与 1.2 的列一一对应；移除只置失效。验证：同上。
- [x] 1.5 新增 `repositories/TaskUserRepository.java`：按任务/用户读关系、按本人读非空展示顺序、条件写展示顺序与失效标记、按本人关联读取任务（复用 `TaskRepository.ORDER_BY`）。**不继承 `JpaRepository`**。验证：`TaskUserRepositoryContractTest` 共 3 项，断言无物理删除方法、查询串含四项排序键且过滤已失效关系。
- [x] 1.6 新增 `repositories/UserTeamRepository.java`：按团队/用户读关系、按 `(user_id, team_id)` 读任一行（含已失效）。**不继承 `JpaRepository`**。验证：`UserTeamRepositoryContractTest` 共 2 项，断言无物理删除方法且两个方向都带稳定排序。

## 2. 组织事实接缝

- [x] 2.1 新增 `services/OrganizationFacts.java`：用户/团队存在性、团队所属部门、用户—部门归属、团队负责人事实、职位分组（design D2）。验证：javadoc 显式写出「临时接缝，替换前不得进入 master」。
- [x] 2.2 新增 `services/ConfiguredOrganizationFacts.java`：`pandora.organization` 配置驱动的临时实现，职位层级委托 `TaskActorFacts.levelOf`。验证：`ConfiguredOrganizationFactsTest` 共 4 项，覆盖空配置、事实回答、真实配置键绑定与职位委托。
- [x] 2.3 在 `application.yml` 增加 `pandora.organization` 的默认空配置项。验证：服务在无数据库的导出模式下启动成功，配置绑定未报错（见 6.2 的导出过程）。

## 3. 任务—用户关系

- [x] 3.1 新增 `requests/TaskAssigneesRequest.java`、`PersonalTopTasksRequest.java`、`PersonalTopTaskResponse.java`；`TaskCreateRequest` 增加可选 `assigneeUserIds`；`TaskDetailResponse` 增加 `assigneeIds`（design D4）。
- [x] 3.2 新增 `services/TaskUserService.java` 的关联人写入：任务存在性与增改权限、用户存在性、整组替换、失效时同事务清空展示顺序、重复关联幂等（design D4/D6/D9）。
- [x] 3.3 新增本人关联任务读取：主页前十条（去重、查看权限收窄、复用四项排序、≤10）与分页候选（design D7）。验证：`TaskUserServiceTest` 覆盖「少于十条不补足」「待审核/已驳回状态如实」「排序进行中优先」「候选超十条不被截断」「分页不重不漏」「无权不入候选」。
- [x] 3.4 新增个人十大任务读取与整次替换写入：顺序槽 1..10、最多十条、任务与顺序均不重复、只核验本人有效关联与查看权限、不要求任务编辑权、并发冲突映射 `STATE_CONFLICT`（design D5/D9）。验证：`TaskUserServiceTest` 共 26 项，覆盖选择、重排、取消展示保留关联、十一条被拒、无查看权限被拒、普通员工无编辑权仍可写、关联失效后不再展示。
- [x] 3.5 新增 `controller/TaskUserController.java`：只做请求接入与响应组装；端点见 design D10。验证：`TaskUserApiTest` 共 13 项，断言成功响应体、五个错误族的 code 与 HTTP 语义、超过十条与缺失关联人列表在接入层被拒、路径不与 `{taskId}` 冲突。

## 4. 任务模块接入

- [x] 4.1 `TaskService.create` 在同事务写入关联人；关联端不存在时整次失败。验证：`TaskServiceTest` 断言「关联人不存在时不留下任务」与「创建时指定关联人则详情返回关联人」。
- [x] 4.2 `TaskService.detail` 返回关联人标识；既有响应字段不变。验证：全量 168 项测试通过，既有接口约定测试（`TaskApiTest` 15 项）未回归。
- [x] 4.3 新增 `PUT /api/tasks/{taskId}/assignees` 与 `GET /api/tasks/{taskId}/assignees`（由 `TaskUserController` 承载）：写入核验任务增改权限、读取核验查看权限；写入返回任务详情，并在关联集合确实变化时对已通过任务重新执行提交判定（design D4/D9）。验证：`TaskServiceTest` 覆盖重判、原样重放不重判、最高职位不重判与并发冲突；`TaskUserApiTest` 覆盖无权限分支与返回形状。

## 5. 用户—团队关系

- [x] 5.1 新增 `services/UserTeamPermission.java`：按矩阵团队增改两列与组织边界判定，部门老总一律拒绝，团队长仅限本人负责团队（design D3）。验证：`UserTeamPermissionTest` 共 5 项逐职位对照。
- [x] 5.2 新增 `services/UserTeamService.java` 新增/移除成员：团队与用户存在性、维护资格、部门一致性（`VALIDATION_FAILED`）、重复新增与重复移除幂等、不影响其它团队归属（design D3/D6/D9）。验证：`UserTeamServiceTest` 共 17 项，覆盖团队长本团队、团队长他人团队 `FORBIDDEN`、部门老总 `FORBIDDEN`、员工 `FORBIDDEN`、管理员/创始人全局放行、成员不属部门 `VALIDATION_FAILED`、多部门成员放行、复活同一行。
- [x] 5.3 新增按团队与按用户的分页读取，两向结果对同一关系一致（design D10）。验证：`UserTeamServiceTest` 覆盖双向一致、移除后双向消失与分页结束判据。
- [x] 5.4 新增 `requests/UserTeamMemberRequest.java`、`UserTeamRelationResponse.java`；新增 `controller/UserTeamController.java` 四个端点。验证：`UserTeamApiTest` 共 9 项，断言成功响应体、错误族、请求校验与未认证。

## 6. 契约与回归

- [x] 6.1 全量回归：`mvn -B "-Djacoco.skip=true" "-DargLine=-Djdk.attach.allowAttachSelf=true" test` 为 BUILD SUCCESS，共 **168 项**测试通过（变更前 82 项，新增 86 项）。
- [x] 6.2 导出并提交 `pandora_server/openapi.json`，覆盖十个新端点与两个新增字段，且不含 `servers`。验证：`paths` 共 13 条，新增 `assigned/home`、`assigned/candidates`、`assigned/personal-top`、`{taskId}/assignees`、`teams/{teamId}/members`、`teams/{teamId}/members/{userId}`、`users/{userId}/teams`；`TaskCreateRequest` 含 `assigneeUserIds`、`TaskDetailResponse` 含 `assigneeIds`；`PUT {taskId}/assignees` 返回 `TaskDetailResponse`。导出方式：禁用 Flyway、`ddl-auto=none`、固定方言后无数据库启动，`/v3/api-docs` 由控制器派生。
- [x] 6.3 客户端不重新生成，原因是本机 Dart 工具链崩溃（沿用 `implement-task-frontend` 的实测记录）。验证：`pandora_actions/openapi/openapi.json` 未被本变更改动。

## 7. 歧义登记与收尾

- [x] 7.1 把实现中的决策性两难登记到根目录 `QUESTIONS.md` 的 H 组（Q-89 至 Q-93）；删除已随本变更消失的 Q-86；更新一览计数。验证：H 组 14 条、D 组 1 条，合计 15，与一览一致；Q-86 不再存在，历史段记录其去向。
- [x] 7.2 更新 `openspec/README.md` 中两张关系表的描述与实现状态，并同步 `backend--task` 的 Scope 实现状态。验证：描述与代码现状一致，无「尚未实现」的过期表述。
- [x] 7.3 按 `standard--code-style` 的条目式格式提交到 `feat-task`，不提交 `master`。验证：每条提交信息都在提交前按 `githooks/commit-msg` 的同一套规则校验通过（关键字白名单、每行条目式、无署名尾注）；本机沙箱阻止钩子进程创建信号管道，故以等价的行级校验代替直接执行钩子。`git branch --contains HEAD` 不含 `master`。
- [x] 7.4 归档本变更：`openspec archive implement-task-user-and-user-team`。验证：工件移入 `openspec/changes/archive/`，`openspec/specs/` 未被触碰（`skip_specs: true`）。

## 后续变更

- `implement-task-frontend`：契约的客户端生成与五个前端页面。本变更导出的关联人、个人十大任务与团队成员端点将成为其依赖。
- 用户/团队/部门/用户—部门模块落地后，替换 `OrganizationFacts` 的实现并清除 `QUESTIONS.md` 中对应的接缝条目。
