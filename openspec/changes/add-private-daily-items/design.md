# Design

## Context

- 任务模型（`backend--task`）带 `end_time`、状态、审核、关联人和按职位/关联范围展开的可见性。每日事项是私有记录，复用任务表会把私人计划带入任务审核、任务列表和公司可见范围，因此需要独立表与独立资源。
- 认证现状：仓库现有认证契约是 `Authorization: Bearer <token>`；`PermissionService.currentActor` 与 `CurrentActorPort` 解析可信用户。委派中提到的 cookie 只是父代理的调查提示，不属于用户需求，也不构成契约冲突；最终契约保持 Bearer，不新增 cookie 解析。若未来产品要求 cookie 会话，另立认证变更。前端已按 Bearer 同步。
- 数据模型现状：`origin/dev` 当前最新迁移为 `V41__personal_notification_deletion.sql`；核对全部 Git refs 未发现 V42。新迁移编号取 V42。
- 契约链现状：OpenAPI 由 controller 代码派生，`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 和 `pandora_actions/lib/core/api/generated` 必须同步；`scripts/ci/check_contract.py` 负责导出、生成与漂移检查，禁止手工改契约。
- 数据访问现状：项目约定实体只做逻辑删除，除 `user_team` 窄接口外数据访问层不提供物理删除；新模块沿用该约定。

## Goals / Non-Goals

**Goals:**

- 提供只属于当前操作者的每日事项表、范围读取、创建、部分更新和逻辑删除。
- 把 owner 固定在服务端身份上，任何职位和任何客户端 owner 字段都不能改变归属。
- 使用项目既有的统一响应体、错误族、UTC 毫秒时刻和 OpenAPI 契约链。
- 用可执行的迁移、Web 契约、服务鉴权和真实 MySQL 测试证明边界。

**Non-Goals:**

- 不实现员工端页面、表单、拖放或业务时区日期换算；前端按约定把新建/表单编辑日期换成业务日 00:00，拖放只改日期并保留原时分秒，后端只存取收到的瞬时。
- 不新增周期重复、提醒、完成状态、标签、关联人、评论、分享、审核、通知或管理员代管。
- 不新增权限矩阵项，不让主管/管理员/创始人绕过 owner。
- 不做分页、全文搜索、批量接口、导入导出或历史数据回填。
- 不新增乐观锁版本列；同一 owner 的并发编辑按最后写入生效，冲突由客户端刷新解决。
- 不把每日事项写入管理端业务审计日志，避免私人内容进入全管理员可见的审计记录。

## Decisions

### D1：独立表、最小字段和索引

新增 `daily_item`，只含：

```sql
CREATE TABLE daily_item (
    id BIGINT NOT NULL AUTO_INCREMENT,
    owner_id BIGINT NOT NULL,
    content VARCHAR(200) NOT NULL,
    start_time DATETIME(3) NOT NULL,
    created_at DATETIME(3) NOT NULL,
    updated_at DATETIME(3) NOT NULL,
    disabled BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (id),
    INDEX ix_daily_item_owner_range (owner_id, disabled, start_time, id)
);
```

`owner_id` 只存共享用户标识，不建物理外键；与 `V16__task.sql` 的跨模块引用约定一致，避免把每日事项模块锁死在 `app_user` 表名上。`content` 用 `VARCHAR(200)` 与任务名称同量级；`start_time` 只存绝对时刻，没有 `end_time`。索引前缀覆盖 owner、有效标记和范围排序，列表查询不需要回表排序。

### D2：最终接口契约与 owner 收窄

最终对外契约为：

| 方法 | 路径 | 请求 | 成功响应 |
|---|---|---|---|
| GET | `/api/daily-items?start_time_from=<ISO8601>&start_time_to=<ISO8601>` | 两个查询参数必填，带偏移、最多 3 位小数，左闭右开 | `ApiResponse<List<DailyItemView>>`，按 `start_time,id` 升序，不分页 |
| POST | `/api/daily-items` | `{"content":"...","start_time":"<ISO8601>"}` | `ApiResponse<DailyItemView>`，200 |
| PATCH | `/api/daily-items/{id}` | `{"content":"...","start_time":"<ISO8601>"}`，两者至少一个非 `null` | `ApiResponse<DailyItemView>`，200 |
| DELETE | `/api/daily-items/{id}` | 无请求体 | `ApiResponse<Void>`，200，`data=null` |

`DailyItemView` 只含 `id`、`content`、`start_time`，不返回 `owner_id`、`created_at`、`updated_at` 或 `disabled`。认证使用现有 `Authorization: Bearer <token>`；没有 cookie 入口。两端最终契约保持：GET 完整 list、`DailyItemView` 仅 `id`/`content`/`start_time`、Bearer；前端已同步，不引入分页或 cookie。

Controller 为四个端点显式声明 `@Operation(operationId = "dailyItemList")`、`dailyItemCreate`、`dailyItemUpdate`、`dailyItemDelete`，并加 `@Tag(name = "每日事项")`，避免 springdoc 自动追加数字后缀；OpenAPI 快照和测试按这四个具体值断言。

Controller 只调用 `permissions.currentActor(token).id()` 取 actor，再交给 `DailyItemService`。Service 不注入权限矩阵、不按职位分支。面向客户端的集合读取查询都带 `owner_id = actorId`。PATCH/DELETE 先按 id 加锁读取有效行的 owner/disabled 等归属事实（不把他人内容返回给客户端），比较 owner：不存在返回 `NOT_FOUND`，owner 不同返回 `FORBIDDEN`；只有 owner 匹配时才在同一事务内读取并修改/删除该行。请求体中的 owner 字段由严格 JSON 拒绝；查询参数中的 owner 不进入接口契约，携带时忽略且不改变归属；路径只接受 `{id}`，不提供 owner 段。这样符合项目“存在但无权与不存在相区分”的统一错误合同，也保证主管、管理员、创始人没有后门。替代方案是全部返回 404 以隐藏存在性，但会与 `standard--backend-server-foundation` 和 `standard--api-read-pattern` 的现有判据冲突，故不采用。

### D3：时刻语义

服务端只处理绝对时刻：请求接受带 `Z` 或 `±HH:MM` 的 ISO 8601，小数位最多 3 位；保存为 UTC `Instant`，响应固定为 UTC `Z` 三位毫秒。Service 调用 `BusinessTime.requireMillisecondPrecision`，不按业务日 `00:00` 取整，也不重建时分秒。

前端的新建/表单编辑日期取业务时区 00:00、拖放保留原时分秒并只改日期，都由前端在提交前完成；后端不承担业务日换算。这样拖动后的秒/毫秒不会在服务端被二次截断，也不会把 `14:30:45.123` 改写成当天零点或整秒。审批、通知等任务能力不进入本模块。

### D4：范围读取返回完整集合而非分页

日历一次只关心一个有限时间区间，且只需当前用户自己的数据。`GET /api/daily-items` 返回该区间的完整集合，按 `(start_time, id)` 稳定排序，不使用 `page`/`size`。若强行分页，前端必须循环拼接并以“最后一页刚好满页”判断结束，反而让左闭右开边界和拖放后的重读更难保证一致。标准并未要求所有集合读取都必须分页：它只规定分页读取的参数与结果形状，同时允许资源规格声明完整集合等非分页形状；本能力规格明确把“时间范围内的完整集合”声明为该资源的读取形状，因此不使用 `page`/`size`。

`start_time_from` 与 `start_time_to` 都是必填，避免“无条件全表读取”；Controller 先解析两个查询参数并校验格式与 `start_time_from < start_time_to`，Service 再防御性校验一次；相等或倒置返回 `VALIDATION_FAILED`。空结果返回成功空数组，不返回 404。

### D5：PATCH 部分更新与严格请求体

`DailyItemCreateRequest` 只含 `content`、`start_time`；创建内容用 `@NotBlank` + `@Size`，null 被拒绝。`DailyItemEditRequest` 两个字段都可空：内容使用允许 null 的 `@Pattern`（去除首尾空白后必须含非空白字符）+ `@Size`，不使用 `@NotBlank`；因此只带 `start_time` 的 PATCH、以及 `content=null` + `start_time` 的 PATCH 都合法，而显式给出空白内容仍被拒绝。编辑 DTO 用 `@AssertTrue` 的 `isAnyFieldPresent` 要求至少一个字段非 null，Service 再防御性检查一次。`null` 与省略都表示保持原值，不把 `content=null` 解释成清空。两个请求 DTO 的 compact constructor 先对 `content` 做 `strip()`，使 Bean Validation 看到去除首尾空白后的值；因此 WebMvcTest 在 mock Service 时也能验证创建空白/201、编辑空白或空 PATCH 在进入 Controller 前返回 400，以及编辑只带时间或 `content=null` + 时间成功，Service 不会收到被拒绝的请求。Service 再防御性校验一次 1–200 个 UTF-16 代码单元。`start_time` 沿用全局严格 `OffsetDateTime` 反序列化。创建时 `created_at` 与 `updated_at` 取同一次 `businessTime.now()`；更新成功时只把 `updated_at` 刷新为 `businessTime.now()`，`created_at`、`owner_id`、`disabled` 不变。

新增 `DailyItemRequestJsonStrictness`，仅对两个每日事项请求 DTO 拒绝未知属性，做法与现有 `UserRequestJsonStrictness` 相同。这样 `owner_id`、`ownerId`、`end_time` 等字段不会被 Jackson 静默忽略，而是由统一异常处理落成 400 `VALIDATION_FAILED`。不打开全局严格化，避免影响其他模块。

### D6：逻辑删除

`DailyItem` 不提供物理删除方法；`disable(Instant updatedAt)` 只把 `disabled` 置真并刷新 `updated_at`。`DailyItemRepository` 只暴露 `save`、按 id 锁定有效归属事实（owner/disabled）、按 id+owner 锁定有效行、按 owner 和时间范围读取；不提供 `delete`、`deleteById`、`deleteAll` 或按批量的删除方法。重复删除看到的是已停用行，按 `NOT_FOUND` 处理，不做幂等成功，避免把“已经删过”和“刚刚删成功”混为一谈。

### D7：迁移 V42

新增 `V42__daily_item.sql`，只建表和索引，不插入或回填。实现前再次确认 `origin/dev` 与全仓 refs 没有新的 V42/V43 冲突；若被占用则顺延编号，不改已执行脚本。`spring.jpa.hibernate.ddl-auto=validate` 会校验实体与 V42 表结构一致，不在启动时建表。

### D8：OpenAPI 与共享客户端更新策略

1. 实现完成后，用独立 CI MySQL 与 Flutter SDK 执行 `python scripts/ci/check_contract.py --refresh`。该命令打包服务端、以 test profile 启动、从 `/v3/api-docs` 导出、剔除 `servers`，同时刷新 `pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`，再执行 `scripts/generate-clients.sh` 和 `flutter analyze --no-pub`。
2. 提交两份快照、`pandora_actions/lib/core/api/generated` 下的生成物及生成器要求的锁文件变化；不手工编辑 JSON 或生成 Dart。
3. 提交前再执行不带 `--refresh` 的 `python scripts/ci/check_contract.py`，由 CI 同一脚本检查漂移、生成物未提交变化和未跟踪文件。
4. 若本机缺少 MySQL/Flutter，使用仓库既有的 refresh-client CI 作业取回产物；仍不得手工维护第二份契约。前端已按最终契约同步；实现时仍需避免两端同时改同一份生成物，按仓库既有 refresh 流程合并。

### D9：测试分层与定向执行

- `DailyItemApiTest`：`@WebMvcTest` 只加载 Web 层，验证 401、统一错误体、字段校验、请求体 owner 拒绝、查询 owner 参数忽略、owner 路径无路由、PATCH 至少一字段、范围参数解析和响应形状；另以带 ADMIN 等角色的 `UserFact` 断言 Controller 只把 `.id()` 转给 Service；不连数据库。
- `DailyItemServiceTest`：Mock 仓储与固定 `BusinessTime`，验证按 actor id 收窄、403/404、内容清理、部分更新保留未改字段、逻辑删除刷新审计时间；该层只有 id、不承担角色差异。
- `DailyItemMysqlTest`：`@SpringBootTest` + 真实 MySQL，验证真实 JPQL/索引、UTC 毫秒持久化、左闭右开、稳定排序、他人/已删除过滤、跨 owner 批量尝试不落库、逻辑删除保留行；用 ADMIN、FOUNDER、DEPARTMENT_HEAD、TEAM_LEAD 的真实测试用户验证不绕过；用 `MutableClock` 在创建与 PATCH 之间推进，精确断言 `created_at=T1`、`updated_at=T2`。
- `DailyItemMigrationMysqlTest`：在独立 schema 上执行 Flyway 到 V42，验证表列、无 `end_time`、owner 范围索引和迁移可重放。
- `DailyItemSchemaContractTest`：不连库，反射实体/DTO/Service 构造器与读取 V42 文本，守住“无 `end_time`、无 API owner、Service 不依赖角色/权限矩阵、仓储无物理删除”。
- `DailyItemOpenApiContractTest`：读取两份已提交快照，验证四个每日事项路径、明确的 `dailyItemList`/`dailyItemCreate`/`dailyItemUpdate`/`dailyItemDelete` operationId 和 snake_case 属性存在；不启动服务、不连库。
- 定向命令示例：`./mvnw -B -Dtest=DailyItemApiTest,DailyItemServiceTest,DailyItemMysqlTest,DailyItemMigrationMysqlTest,DailyItemSchemaContractTest,DailyItemOpenApiContractTest test`；MySQL 用例需显式设置 `PANDORA_MYSQL_TEST=true`。不跑与本变更无关的全量套件。

## Risks / Trade-offs

- **字段命名**：本次委派使用 `start_time`/`start_time_from` 的 snake_case，现有任务接口多用 camelCase。最终契约保留 snake_case，前端已同步；若未来统一改 camelCase，应另立契约变更并同时改 DTO、测试和 OpenAPI，避免半套命名。
- **403 会确认对象存在**：非本人已存在事项返回 403 而非 404，符合项目“存在与不存在相区分”的现有判据，但不隐藏存在性；响应不返回任何内容或标题。若产品要求完全隐藏，需要修改公共错误判据并同步规格。
- **不分页的边界**：范围读取返回完整集合，依赖用户自己的数据量和有限区间；没有 `page/size`。若后续出现超大区间，应由产品另立分页/上限规格，不在本变更偷偷加参数。
- **内容上限 200**：按任务名称量级取值，可能低于部分用户预期；需要更长文本时应另立迁移和契约变更，不能只放宽前端。
- **并发编辑**：没有版本列，同一 owner 的多端同时 PATCH 采用最后写入生效；不构成越权，但可能覆盖。需要冲突提示时另立乐观锁规格。
- **迁移编号竞争**：若其他分支先合入 V42，本变更需顺延并重跑迁移测试；已执行脚本永不修改。
- **契约生成环境**：`check_contract.py` 需要独立 MySQL 和指定 Flutter SDK；环境缺失时只能用 CI 产物，不得手改快照或生成客户端。
