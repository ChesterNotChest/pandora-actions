# Design

## Context

见 [proposal.md](proposal.md) 的 Why。落地前必须知道的现状：

- 服务端已有六层目录与一张业务表：`task`（V2）、`Task` 实体、`TaskRepository`、`TaskService`、`TaskController`、`openapi.json`。任务模块的权限与职位事实来自临时接缝 `TaskActorFacts`（请求头取操作者、部署配置给职位），见归档变更 `implement-task-module` 的 D4/D5 与 `QUESTIONS.md` Q-78。
- `backend--user`（用户、职位）、`backend--team`（团队、负责人、所属部门）、`backend--department`、`backend--user-department` 均**尚未实现**：没有表、没有实体、没有服务。本变更的两张关系表却必须核验「两端存在」「团队负责人是谁」「成员是否归属团队所属部门」。
- 任务创建请求刻意没有关联人字段（Q-86），任务详情也没有关联人。本变更落地关联表后，这两处缺口应当在本变更内接上，否则「创建任务并指定关联人」这条场景仍然无法成立。
- 本地验证约束：沙箱内 Mockito 的 inline mock maker 不能通过外部进程自附加；`mvn test` 需带 `-Djdk.attach.allowAttachSelf=true` 才能跑通 `@WebMvcTest`（否则 15 项接口测试在加载上下文时失败）。JaCoCo 依赖未缓存，构建以 `-Djacoco.skip=true` 跳过。项目无 H2，`application-test.yml` 指向 MySQL，故仓储层的真实 SQL 与唯一约束没有本地数据库可验证。
- Dart 工具链在本机崩溃（前次变更已实测），因此**客户端不重新生成**；契约仍由控制器派生并提交。

## Goals / Non-Goals

**Goals**

- 把 `backend--task-user` 与 `backend--user-team` 的全部 Requirement 落成可运行的后端代码与表结构。
- 让任务模块真正能指定关联人、读出关联人、按本人关联读取主页前十条与分页候选、读写个人十大任务名单。
- 让团队负责人能维护本人负责团队的成员关系，且部门归属一致性无法被绕过。
- 关系写入的重复、越权、缺端、并发冲突各自映射到统一错误族，并有测试覆盖。

**Non-Goals**

- 不实现用户、团队、部门、用户—部门四张表；不实现它们的资料、生命周期或组织树。缺失的事实经接缝提供（D2）。
- 不实现任何前端页面；不重新生成两端客户端。
- 不在本变更内实现 `slf` 准则对关联人的支持（D8）。
- 不新增或改写任何 capability 的 Requirement。

## Decisions

### D1 关联表只放关系事实，不复制两端的属性

`task_user` 列为 `id`、`task_id`、`user_id`、`display_order`、`disabled`；`user_team` 列为 `id`、`user_id`、`team_id`、`disabled`。

- **不建创建时间列**：两张表都不按创建时间排序或追溯起点，`standard--backend-data-model-common` 明确「SHALL NOT 为不使用该元数据的记录强制新增字段」。
- **不建外键**：`user`、`team` 表尚不存在；且 V2 已确立「跨模块引用只存标识、不加外键」的先例（D1 of `implement-task-module`）。存在性由服务层经接缝核验。
- **逻辑删除而非物理删除**：移除关系置 `disabled = 1`，重新关联时复活同一行。这样「同一对标识只有一条关系」在物理上也成立，重复提交不会堆出历史行；仓储不继承 `JpaRepository`，没有删除能力。
- **`(user_id, display_order)` 唯一**：MySQL/InnoDB 的唯一索引把多个 `NULL` 视为互不相同，因此「未入选」的行可以有多条，而非空顺序在同一用户内全局唯一。另加 `CHECK (display_order IS NULL OR display_order BETWEEN 1 AND 10)` 作为第二道防线。
- 代理主键 `id` 沿用 `task` 先例；逻辑唯一键仍由唯一索引表达，`id` 不参与业务语义。

### D2 组织事实走单一临时接缝

新增 `services/OrganizationFacts`：

```java
boolean userExists(long userId);
boolean teamExists(long teamId);
Long departmentOfTeam(long teamId);            // 团队未归属部门时为 null
boolean userInDepartment(long userId, long departmentId);
boolean ownsTeam(long teamId, long userId);
int positionLevelOf(long userId);
```

实现 `ConfiguredOrganizationFacts` 由部署配置提供用户集合、团队（负责人、所属部门）与用户—部门归属；**职位层级委托既有 `TaskActorFacts.levelOf`**，不复制第二份职位表。配置形如：

```yaml
pandora:
  organization:
    users: [1, 2, 3]
    user-departments:
      1: [100]
    teams:
      10: { owner-id: 3, department-id: 100 }
```

**这是临时接缝，不是最终设计。** 它存在的原因与 `TaskActorFacts` 相同：关系模块无法在没有用户、团队、部门事实时判定存在性、负责人与部门一致性，而那四个模块尚未实现。它们落地后，本接口的实现改为调用其服务层实现，关系模块的对外行为不变。

> 备选：在本变更里顺手建 `user`、`team`、`department`、`user_department` 四张表。不可行 —— 那会侵入四个模块的表所有权，使它们落地时面对来历不明的既有表；也会把「两张关系表」的变更变成「半个组织模块」。
>
> 备选：把职位层级也写进 `pandora.organization`。不做 —— 职位事实已经有唯一来源（`TaskActorFacts`），复制第二份后，两处配置不一致时权限判定会随调用路径而变。

### D3 用户—团队维护资格 = 矩阵基础准则 + 组织边界

`UserTeamPermission.canMaintainMembers(actorId, teamId)`：

| 操作者职位 | 结果 |
|---|---|
| 管理员、创始人（层级 3） | 允许任意团队 |
| 部门老总（层级 2） | **拒绝**，即使团队属于本人负责部门 |
| 团队长（层级 1） | 仅当本人是该团队负责人 |
| 员工（层级 0） | 拒绝 |

矩阵的团队增改一列给出基础准则（管理/创始/老总为 `mng`，队长为 `crt`，员工为 `stp`）。部门老总在矩阵上「完全放行」，但 `backend--user-team` 的组织边界明确禁止其直接维护普通成员 —— 故本类在基础准则之外叠加组织边界，**矩阵不能绕过组织边界**。

> 备选：只看矩阵，把部门老总的 `mng` 当通行证。不可行 —— 那正是 `backend--team` 与 `backend--user-team` 同时禁止的越权：部门老总的直接维护对象是下属团队及负责人，不是普通成员。

### D4 关联人与任务变更同事务，重新判定由任务侧执行

- `POST /api/tasks` 的请求增加可选 `assigneeUserIds`：任务与关联在同一 `@Transactional` 内写入。任一关联人不存在 → `NOT_FOUND`，整次创建回滚，不留下「任务建了、关联没写」的半截结果。
- 新增 `PUT /api/tasks/{taskId}/assignees` 做整组替换：先核验任务存在与操作者对任务的增改权限（复用 `TaskPermission.canEdit`），再校验用户存在，最后在同一事务内启用新关联、置失效被移除的关联。
- `TaskDetailResponse` 增加 `assigneeIds`，`GET /api/tasks/{taskId}/assignees` 提供单独读取；两者都要求任务查看权限。

**关联人变化后的重新判定**：`backend--task` 要求已通过任务的「名称、详情、关联人或起止时间」变更后重新执行提交判定，而 `backend--task-user` 又要求「写入关联 SHALL NOT 自行改变任务状态」。本实现把两者拆到各自的落点：

- `TaskUserService.replaceAssignees` 是关系写入，**状态中立**：只写关联事实，不碰 `status`；
- `TaskService.replaceAssignees` 是任务侧的「改变关联人」操作：在同一事务内先写关系，若集合确实变了且任务处于进行中，再执行一次提交判定（进行中 → 待审核）。

端点返回任务详情而不是关联人列表，使调用方能看到重新判定后的真实状态。集合未变（原样重放）不触发重判 —— 否则一次幂等重放就会把已通过的任务送回待审核。两条规格的措辞张力登记在 `QUESTIONS.md` Q-89。

> 备选：只给关联表一个独立端点，任务创建不接受关联人。那样 `backend--task-user` 的「创建任务并指定关联人，失败则整体失败」场景无法成立，Q-86 也关不掉。
>
> 备选：在 `TaskEditRequest` 里也塞关联人。不做 —— 一般编辑改的是任务内容，关联人是另一类事实；用同一个请求体会让「没传关联人」究竟是「不改」还是「清空」变成歧义。整组替换放在专门端点，语义没有二义。
>
> 备选：让关系服务自己改任务状态。不可行 —— 那正是 `backend--task-user` 明文禁止的「写入关联自行改变任务状态」，也会把任务状态机拆到两个模块里。

### D5 个人十大任务是整次替换，不是增量

`PUT /api/tasks/personal-top` 的请求体是**本人名单的完整目标状态**：

```json
{"entries":[{"taskId":12,"displayOrder":1},{"taskId":9,"displayOrder":3}]}
```

- 条目数量 ≤ 10；`displayOrder` 各在 1..10 且不重复；`taskId` 不重复（重复分别映射 `VALIDATION_FAILED`）。
- 未出现在 entries 里的任务，其展示顺序被清空（等价于「取消展示」），**关联行保留**。
- 每条 entry 必须对应本人一条有效关联（否则 `NOT_FOUND`「选中的任务没有有效关联」），且本人具备该任务的查看权限（否则 `FORBIDDEN`）；不核验任务增改权限。
- 写入顺序为「先清空本人全部非空顺序，再逐条写入」。任一步失败整体回滚，原名单不变。
- 并发写入撞上 `(user_id, display_order)` 唯一约束时，捕获为 `STATE_CONFLICT` 并整次失败。

> 备选：接受有序的 `taskIds` 数组、下标即顺序。也可以，但错误表里明确列了「展示顺序超出 1..10」与「顺序槽冲突」，显式顺序才让这两类失败可表达、可测试。
>
> 备选：增量 upsert（只更新提交的条目，其余保留）。会让「取消展示」没有表达方式，也会让「整次提交原子生效」的边界含糊 —— 提交三条时，未提交的七条算不算这次提交的一部分？整次替换没有这个问题。

### D6 关系失效与重新关联都落在同一行

- 关联人被移除：置 `disabled = 1`，**并在同一事务清空该行的 `display_order`**（规格：关联失效时 SHALL 在同一事务清空展示顺序）。
- 重新关联：查同一 `(task_id, user_id)` 行（含已失效），复活为 `disabled = 0`；不新增行，也不保留旧顺序。
- 团队成员移除：置 `disabled = 1`；重复移除保持成功幂等。重复新增同样幂等成功。

> 备选：移除即物理删除。数据访问层不再提供删除能力是仓库级要求，关系表也没有理由例外；物理删除还会让「重新关联」变成新行，历史上出现两条同键记录。

### D7 排序与分页复用任务查询口径

主页前十条与候选读取都**复用** `TaskRepository.ORDER_BY`（进行中先于已关闭 → 结束时间近者先 → 创建时间新者先 → id 兜底），不另立第二套排序：

- 前十条：`PageRequest.of(0, 10)`，只为「主页自动前十条」这一场景截断；不足十条就返回实际条数，不补足。
- 候选：按 `standard--api-read-pattern` 分页，`page` 从 0 起、`size` 上限 100，返回 `hasNext`；不套用十条上限。
- 「去重」由 `(task_id, user_id)` 唯一键保证：一条关系只对应一条任务，`IN` 子查询不会把同一任务展开成多行。
- 可见性收窄在查询里完成（传入可见创建者集合；`null` 表示不限），不在取回后筛 —— 后者会让被筛掉的条目占掉一页的名额，破坏「跨页不重不漏」。

### D8 任务详情的关联人接上，`slf` 仍不接

本变更把关联人接进任务创建与详情（D4），从而关闭 Q-86 的「无法指定关联人」与「详情无关联人」两半。**`TaskPermission` 的 `slf` 准则仍只认创建者**：当前权威矩阵的任务两列没有 `slf`，接上关联人不会改变任何现有判定；直接改 `slf` 会让权限判定依赖关系表，而该依赖只有在矩阵调整时才被需要。该差异保留在 Q-87。

### D9 失败映射区分「关系不存在」「无查看权限」与「无维护资格」

- 任务不存在 → `NOT_FOUND`（沿用 `ApiException.taskNotFound()`）；目标用户不存在 → `NOT_FOUND`「请求的用户不存在」；目标团队不存在 → `NOT_FOUND`「请求的团队不存在」。
- 名单里选中的任务已无有效关联 → `NOT_FOUND`；关联仍在但本人无该任务查看权限 → `FORBIDDEN`。两者分开，是因为前者是「关系没了」，后者是「关系在、但你看不了」。
- 无任务增改权限、非本人负责团队的团队长、部门老总越界、员工维护成员 → `FORBIDDEN`，文案统一，不透露目标对象归属。
- 重复关联、重复移除一律成功返回，不返回 `STATE_CONFLICT`。

### D10 接口面与分页参数

| 端点 | 用途 |
|---|---|
| `GET /api/tasks/assigned/home` | 主页自动前十条（≤10，不分页） |
| `GET /api/tasks/assigned/candidates?page&size` | 个人十大任务候选（分页全量） |
| `GET /api/tasks/assigned/personal-top` | 本人已保存名单（按展示顺序） |
| `PUT /api/tasks/assigned/personal-top` | 整次替换本人名单 |
| `GET /api/tasks/{taskId}/assignees` | 任务的关联人标识 |
| `PUT /api/tasks/{taskId}/assignees` | 整组替换任务的关联人，返回任务详情（含重新判定后的状态） |
| `POST /api/teams/{teamId}/members` | 团队长新增本人团队成员 |
| `DELETE /api/teams/{teamId}/members/{userId}` | 团队长移除本人团队成员 |
| `GET /api/teams/{teamId}/members?page&size` | 团队的成员关系（分页） |
| `GET /api/users/{userId}/teams?page&size` | 用户归属的团队关系（分页） |

集合读取的路径都带 `/assigned` 这一段而不是与 `/api/tasks/{taskId}` 平级的单段字面量：匹配优先级虽由框架保证，但没有必要让读代码的人去回忆这条规则。成员关系挂在团队与用户两个资源下，与 `backend--user-team` 的「按任一端查询」一一对应。读取形状只含标识，不含用户姓名或团队名 —— 那两张表属未实现模块。

## Risks / Trade-offs

- **[D2 的接缝让「存在性」与「负责人」暂时是可配置的事实]** —— 配置写错时，越权可能被放行或被误拒；HTTP 层测到的是配置驱动的行为，不是真实组织数据。→ 接缝收成一个接口并显式标注；本变更只落 `feat-task`；`QUESTIONS.md` 登记该缺口与替换方式。
- **[D2 复用 `TaskActorFacts` 的职位来源]** —— 用户模块落地前，`pandora.task.actors` 既是任务模块的职位来源，也是团队维护资格的职位来源；改配置会同时影响两处。→ 这是「唯一来源」的代价，好过复制两份；替换时两处一起换。
- **[唯一约束与 CHECK 没有本地数据库验证]** —— 项目无 H2，`@DataJpaTest` 需要 MySQL；D1 的三条约束只在 SQL 审阅与 MySQL 语法下成立。→ 仓储查询以窄接口约定测试守卫；迁移脚本在部署/CI 的 MySQL 上首次真正执行，风险如实记录，不假装已覆盖。
- **[创建任务与关联人的原子性靠 `@Transactional`，单测无法证明回滚]** —— 内存替身没有事务管理器。→ 服务层单测覆盖「校验失败不修改已写入的关系」的部分路径；整体回滚依赖 Spring 事务语义，属于审阅项，不写成「已验证」。
- **[D5 的整次替换需要客户端提交完整名单]** —— 客户端若只想改一条也必须提交全部十条。→ 与「整次提交原子生效」一致；若将来需要增量语义，应作为规格变更而不是接口悄悄放宽。
- **[身份仍取自请求头]** —— 本变更沿用 `X-Actor-User-Id`，Q-78 的安全缺口未修复，且新增端点同样可被伪造身份调用。→ 本变更同样只落 `feat-task`，在替换为会话身份前不得进入 master。
- **[Dart 工具链不可用]** —— 契约导出后，两端客户端不会重新生成。→ 与 `implement-task-frontend` 相同的处理：如实记录，不手写第二份客户端。

## Migration Plan

1. `V3__task_user.sql`、`V4__user_team.sql` 只新增表与索引/约束，不改动 `V1`、`V2` 及任何既有对象。
2. 部署：Flyway 在应用启动时按序执行；应用自身不建表、不改表。
3. 回退：两张表只被新模块读取。应用回退到上一版本时，表被 Flyway 记录为已应用但无人读取，既有功能不受影响；确需移除时由运维单独执行，不写进迁移脚本（迁移脚本只增不改）。
4. 数据：本变更不迁移任何历史数据；`V2` 的任务记录没有关联行，主页前十条与候选人初始为空，这是正确结果而不是缺陷。

## Open Questions

见根目录 `QUESTIONS.md` 的 H 组新增条目（关联人变化是否触发重审、个人名单的提交语义、关系写入的接口面、缺失组织模块的接缝）。本变更按设计中的现状实现，并把每条的影响写在条目里。
