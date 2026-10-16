# Design

## Context

见 [proposal.md](proposal.md) 的 Why。落地前必须知道的现状：

- 服务端骨架已就位：Spring Boot 4.1.1 / Java 17 / JPA + Flyway（`ddl-auto: validate`，启动不建表）、六层目录 `controller`/`services`/`repositories`/`schema`/`requests`/`tests`、统一响应体 `ApiResponse`（`success` / `data` / `error{code,message,fields}`）、集中异常处理已映射 `VALIDATION_FAILED`、`NOT_FOUND`、`INTERNAL_ERROR`。
- `V1__baseline.sql` 刻意不建任何业务表。**任务表将是本仓库第一张业务表**，表的命名、列命名与逻辑删除标记没有既有先例可循。
- `backend--user`（身份、职位、会话）与 `backend--role-permission`（矩阵、审核资格）**尚未实现**，但任务的创建者判定、审核资格与增改权限都依赖它们。
- `backend--task-user`（关联表）尚未实现，而任务的派发与关联人展示依赖它。
- Flutter 工程只有两个入口与 `admin_home_page`、`admin_system_page`、`field_home_page` 三个页面；两端客户端由服务端导出的 OpenAPI 契约生成，不手写。
- 本地验证约束：沙箱禁止写 `~/.m2`，且 JaCoCo 0.8.15 的部分依赖未缓存 —— 本地构建用跳过 JaCoCo 的方式跑；项目无 H2，`application-test.yml` 指向 MySQL。

## Goals / Non-Goals

**Goals**

- 把 `backend--task` 的 15 条 Requirement 落成可运行的后端代码与表结构。
- 状态机、排序、完成率能被**不依赖真实数据库**的测试覆盖。
- 为 `backend--task-user`、`backend--journal`、`backend--ai-report` 提供稳定的任务事实接口。

**Non-Goals**

- 不实现 `backend--user` 的身份、会话与职位存储，不实现 `backend--role-permission` 的矩阵存储；两者以服务层接缝代替（见 D4、D5）。
- 不实现 `backend--task-user` 的关联表，因而不在本次写入关联人（见 D10）。
- 不实现管理端登录准入；不实现任何前端页面（属独立变更 `implement-task-frontend`）。
- 不新增或改写任何 capability 的 Requirement。

## Decisions

### D1 任务表只放任务自身的列

新增 `task` 表：`id`、`name`、`detail`、`creator_id`、`start_time`、`end_time`、`completed_time`、`status`、`created_time`、`disabled`。

- **不建「来源」列** —— 规格的「来源不是任务的存储列」要求它由创建者与当前用户派生（见 D3）。
- **不建「进度」列** —— 规格的「进度不由任务承载」。
- **不建优先级列** —— 优先级概念与字段已废除。
- `creator_id` 只存标识，**不加外键**：用户表尚不存在，且规格未要求跨表引用完整性；加外键会把任务模块锁死在用户模块的表名上。
- `created_time` 是 `standard--backend-data-model-common` 的不可变生命周期元数据，只由服务端写入且此后不改；任务的「来源」不得由它推导。

> 备选：把来源存成一列。不可行 —— 同一条任务对上级是「个人」、对下级是「公司」，一列数据无法同时是这两个值（规格已给出该反证）。

### D2 状态以枚举名字符串持久化

`TaskStatus` 取 `PENDING_REVIEW`、`REJECTED`、`IN_PROGRESS`、`CLOSED`，列类型 `VARCHAR(16)`。

> 备选：存序号。序号随枚举声明顺序变化而改义 —— 一条被遗忘的 `ALTER` 就能把「进行中」读成「已驳回」。名字字符串自带含义，迁移与排查时可直接读懂。

### D3 「来源」在读取时派生

`source = (creatorId == 当前用户 id) ? PERSONAL : COMPANY`，只在响应形状 `requests/` 中体现，实体与表都没有它。

### D4 职位事实与身份走单一接缝

新增服务层接口 `TaskActorFacts`：`currentUserId()`、`rankOf(userId)`、`hasAnyActorRankedAbove(rank)`。本变更提供临时实现：操作者 id 取自请求头，id → 职位层级取自部署配置。

**这是一个临时接缝，不是最终设计。** 它存在的原因：任务模块无法在没有身份与职位的情况下判定创建者、审核资格与增改权限，而 `backend--user`、`backend--role-permission` 尚未实现。接缝被刻意收成一个接口、三个方法，以便它们落地时只替换实现、不改任务模块的对外行为。

> 备选：让调用方在请求里直接声明自己的职位。不可行 —— 那等于让任何人都能自称管理员。职位只能由服务端侧的权威来源给出，故本次放在部署配置里而不是请求里。

### D5 权限判定按已确认矩阵的任务两列实现

`TaskPermission` 按 `backend--role-permission` 权威矩阵中 `task` 的两列判定：查看为「管理=完全放行，其余=自己或下级」，增改为「管理/创始=完全放行，老总=自己或下级，队长/员工=创建者」。审核不走矩阵，按「严格高于创建者职位」的独立资格判定。

配置来源（`职位名 → 权限实体名` 的存储）落地后，本类改为查配置而非内联分支 —— 依赖 D4 的接缝。

### D6 审核起始层是部署期配置

`pandora.task.review-start-rank`（整数层级），默认取部门老总。

> 备选：存表并配管理界面。规格只说「一个集中配置的起始职位层级」，未要求运行时可改，也未要求配置界面；先按部署期配置实现，改配置需重启。是否需要运行时可改见 QUESTIONS.md。

### D7 并发审核用条件更新，不用乐观锁

审核动作以一条条件更新落库：`UPDATE task SET status = ?, completed_time = NULL WHERE id = ? AND status = 'PENDING_REVIEW'`，**受影响行数为 0 即 `STATE_CONFLICT`**。

> 备选：JPA `@Version` 乐观锁。它需要新增一个规格没要求的版本列，且把「仅当仍处于待审核」的业务前提表达成通用并发控制 —— 条件更新把这条前提直接写在 SQL 里，读代码即可验。

### D8 排序在数据库内完成

集合读取（分页）与窗口期统计都在 SQL 内排序，按「进行中先于已关闭 → 结束时间近者先 → 创建时间新者先 → id 兜底」表达为
`ORDER BY CASE WHEN status = 'IN_PROGRESS' THEN 0 ELSE 1 END, end_time ASC, created_time DESC, id ASC`。

> 备选：取回后在内存里排。不可行 —— 内存排序与分页组合会跨页重复或漏项，违反 `standard--api-read-pattern` 的「跨页不重不漏」。

过滤**先于**排序：调用场景先给出自己的状态边界，排序只是对已确定的集合施加顺序。排序键不参与集合的确定。

### D9 完成率按东八区自然月，并可指定月份

`GET /api/tasks/completion-rate?month=YYYY-MM`，缺省为当前自然月（`Asia/Shanghai`）。分子为「结束时间在该月且状态为已关闭」，分母为「结束时间在该月且状态为进行中或已关闭」。分母为零时返回可判定的「不适用」结果，由前端显示「暂无可统计任务」而不是 0%。

> 备选：写死当前月。规格说「默认使用当前自然月」——「默认」二字暗示可指定，故保留可选参数；不传即当前月。

### D10 关联人本次不落表，且不静默丢弃

`backend--task-user` 的关联表不在本变更内，因此**创建请求不含关联人字段**：派发任务的关联写入与详情页的关联人展示整体推迟到该模块落地。

> 备选：先建一张 `task_user` 表把关联写进去。那会侵入另一模块的表所有权，并使该模块落地时面对一张来历不明的既有表；备选：接受关联人字段但不落库 —— 那是把失败伪装成成功，规格明确禁止。故选择「字段不存在」，把缺口显式登记而非掩盖。

### D11 业务失败用服务层异常表达，HTTP 状态在控制器映射

`services/` 下定义 `ApiException` 与 `ErrorCode`（`VALIDATION_FAILED`、`NOT_FOUND`、`FORBIDDEN`、`STATE_CONFLICT`、`INTERNAL_ERROR`）；服务层只抛 `ApiException`，**不知道 HTTP 状态**；`GlobalExceptionHandler` 负责 `ErrorCode → HttpStatus` 的映射并组装统一响应体。

> 备选：服务层直接抛 `ResponseStatusException`。那会让业务层依赖 Web 层类型，违反 `standard--backend-server-foundation` 的「services 不感知 HTTP」。

### D12 API 路径取 `/api/tasks`

资源名复数 + `/api` 前缀。契约由控制器派生并提交，两端客户端重新生成。

> 备选：裸 `/tasks`。会与静态资源托管路径、actuator 端点混在同一命名空间里，前缀把它们分开。

## Risks / Trade-offs

- **[D4 的临时身份接缝是一个真实的安全缺口]** —— 请求头可伪造，任何人可自称他人。→ 接缝收成单一接口并加显式警告；本变更的全部提交只落在 `feat-task`，**在替换为 `backend--user` 的会话身份之前不得进入 master**。
- **[与 `backend--task-user` 的边界靠人守]** —— 一旦有人为了「先跑通」在任务模块里建关联表，两个模块会各有一份。→ D10 已把这条写成决策，`backend--task-user` 落地时需要更新本变更的任务清单。
- **[本地无 H2，仓储层的真实 SQL 未被测试覆盖]** —— `ORDER BY CASE`、条件更新与月份边界都只在编译期与人工审阅下成立。→ 服务层用内存假仓储覆盖状态机与派生逻辑；SQL 由 `@DataJpaTest` 在有 MySQL 时补测，本次不假装它已被覆盖。
- **[JaCoCo 依赖未缓存 + 沙箱禁止写 `~/.m2`]** —— 本地 `mvn verify` 无法完成。→ 本地验证用 `-Djacoco.skip=true`；CI 在线解析依赖，不受影响。覆盖率报告因此在本机欠一次实测。
- **[表与列命名无既有先例]** —— `task`、`disabled`、`created_time` 是本仓库第一次落地的命名。→ 已登记 QUESTIONS.md，待第二张表落地时统一；改名代价此时最小。
- **[本机无法重新生成两端客户端]** —— `dart run build_runner build` 与 `flutter analyze` 均以原生访问违例崩溃（Dart 3.13.3，`ExceptionCode=0xC0000005`），pub 预编译随后因临时文件未生成而报 `PathNotFoundException`；`dart --version` 与最简脚本可正常运行，说明不是 Dart 缺失而是该工具链在本机不可用。→ 服务端派生的契约仍可导出并已提交（禁用 Flyway、`ddl-auto=none`、固定方言后可无数据库启动）；客户端的生成随 `implement-task-frontend` 在可用环境执行，本变更不假装它已完成。

## Migration Plan

1. `V2__task.sql` 新增 `task` 表与状态列的取值约束。只新增，不改动 `V1` 与任何既有对象。
2. 部署：Flyway 在应用启动时按序执行；应用自身不建表、不改表。
3. 回退：本变更只新增一张表，不触碰既有数据。应用回退到上一版本时，该表被 Flyway 记录为已应用但无人读取，既有功能不受影响；确需移除表时由运维单独执行，不写进迁移脚本（迁移脚本只增不改）。

## Open Questions

- 任务表的列命名（`disabled`、`created_time`）与其它模块的命名是否统一 —— 可在第二张业务表落地时一并定，不影响本变更的行为与任务拆分。
