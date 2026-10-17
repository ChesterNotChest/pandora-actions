# Proposal

## Why

`backend--task-user` 与 `backend--user-team` 的 Requirement 已经确认，但两张关系表与两个模块**尚无一行业务代码**：

- 任务已经能创建、审核、终止，却**无法指定关联人**。任务模块落地时把这一点显式登记为 `QUESTIONS.md` Q-86：创建请求里没有关联人字段，因为关联表属本变更。个人主页前十条、个人十大任务名单与任务详情页的关联人展示因此全部悬空。
- 团队成员关系是管理端组织架构页与「团队长维护本团队成员」的前置。没有它，团队只是一条带负责人的记录，成员归属无处表达。

两张表都不是「再加一个 CRUD」：任务—用户关系承载**个人十大任务的展示顺序**（一个可空的 1..10 顺序槽、每人最多十条、与关联事实共表但不改关联语义），用户—团队关系承载**按负责人事实判定的维护资格**与**与团队所属部门的一致性校验**。两者都引用尚未实现的模块（用户、团队、部门、用户—部门），因此必须先决定「缺的是什么事实、临时由谁提供」，否则实现只能靠猜。

## What Changes

**后端（本次主要交付）**

- 新增 `V3__task_user.sql`：任务—用户关系表。列为 `task_id`、`user_id`、`display_order`（可空，1..10）、`disabled`；`(task_id, user_id)` 唯一，`(user_id, display_order)` 唯一。**不建创建时间列** —— 该表不按创建时间排序，`standard--backend-data-model-common` 明确不为此强制加列。
- 新增 `V4__user_team.sql`：用户—团队关系表。列为 `user_id`、`team_id`、`disabled`；`(user_id, team_id)` 唯一。
- 新增 `schema/TaskUser`、`schema/UserTeam` 两个实体与对应的仓储：**不继承 `JpaRepository`**，不暴露物理删除；移除关系一律置 `disabled`，重新关联则复活同一行。
- 新增 `services/TaskUserService`：关联人整组写入（校验用户存在、核验任务增改权限、与任务变更同事务）、按任务读关联人、本人关联任务的主页前十条与分页候选、个人十大任务名单的读取与整次替换写入（顺序槽唯一、最多十条、只核验本人有效关联与查看权限、不要求任务编辑权）。
- 新增 `services/UserTeamService`：按团队/按用户双向读取成员关系、团队长新增或移除本人负责团队成员的写入口，含「成员必须归属团队所属部门」的一致性校验与权限不足的统一拒绝。
- 新增 `services/OrganizationFacts` 接缝与临时实现 `ConfiguredOrganizationFacts`：提供用户/团队存在性、团队所属部门与负责人、用户是否归属某部门、职位层级（职位事实仍取自既有 `TaskActorFacts` 接缝）。**这是临时接缝**，理由与边界见 design D2。
- 新增 `services/UserTeamPermission`：按权限矩阵团队增改两列与组织维护边界共同判定，部门老总不被放行维护普通成员。
- 新增 `controller/TaskUserController` 与 `controller/UserTeamController`：只做请求接入与响应组装，不判权限、不开事务。
- 任务模块接入本表：`TaskCreateRequest` 增加可选 `assigneeUserIds`（与任务创建同事务，失败整体回滚）、`TaskDetailResponse` 增加 `assigneeIds`；新增关联人的读取与整组替换端点。
- 失败映射沿用统一错误族：`VALIDATION_FAILED` / `NOT_FOUND` / `FORBIDDEN` / `STATE_CONFLICT` / `INTERNAL_ERROR`；重复关联幂等成功，不映射成 `STATE_CONFLICT`。
- 新增测试：关联人写入与整组替换、主页前十条（去重、状态如实、排序、上限）、候选分页不重不漏、个人名单选择/重排/取消/上限/无查看权限/无编辑权仍可写、团队成员维护四类资格、部门一致性与双向查询、两组接口的 code 与 HTTP 语义。
- 更新并提交 `pandora_server/openapi.json`。

**范围边界**

- 用户、团队、部门、用户—部门四个模块**不在本变更内**。它们的表与事实由临时接缝提供，缺口登记 `QUESTIONS.md`；接缝与真实实现之间不得被解释为「已实现」。
- 前端页面（组织架构、个人十大任务、主页）不在本变更内；客户端重新生成属 `implement-task-frontend`（Dart 工具链在本机崩溃，见该变更的记录）。

## Capabilities

### New Capabilities

（无。本变更不引入新的 capability。）

### Modified Capabilities

（无。`backend--task-user`、`backend--user-team` 与 `backend--task` 的 **Requirement 本次都不发生改变** —— 本变更是把已确认的合同落成代码，不是修改合同本身。因此 `.openspec.yaml` 标记 `skip_specs: true`。

实现中撞到的合同歧义（关联人变化是否重审、个人名单提交语义、缺失模块的接缝）不就地改写规格，而按 `procedure--prototype-workflow` 登记到根目录 `QUESTIONS.md`，待需求方定案后以独立变更改写规格。）

## Impact

- **代码**：`pandora_server/src/com/pandora/server/` 下的 `schema`、`repositories`、`services`、`requests`、`controller`、`tests` 六层；`pandora_server/src/resources/db/migration/`；`pandora_server/src/resources/application.yml`（组织事实的临时配置项）。
- **接口**：新增关联人读写、个人十大任务读写、团队成员维护与双向读取端点；`TaskCreateRequest` 与 `TaskDetailResponse` 各增一个字段。契约随之导出并提交；客户端生成推迟到前端变更。
- **数据库**：新增 `task_user`、`user_team` 两张表；不改动 `task` 及既有对象。
- **文档**：根目录 `QUESTIONS.md` 新增实现期歧义、清除已消失的 Q-86；`openspec/README.md` 的规格索引按实现状态同步。
- **分支**：全部提交只落在 `feat-task`，不提交 `master`。
