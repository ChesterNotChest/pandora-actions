# Design

## Context

- `customer_user` 现在保存四项查看开关、`granted_by`、`created_at/updated_at` 和可空的 `disabled_at`；`disabled_at` 是人工撤销时刻，首次写入后保留关系行，`regrant` 复用原行并清除它。
- 现有所有“有效授权”判断都是 `disabled_at is null`：`CustomerUserRepository` 的名单/快照、`CustomerRepository` 的客户范围与任务候选、`CustomerOperations.get`、`CustomerMembershipService.requireReadable`，以及 `CustomerTaskOperations` 的绑定/读取。
- 现有写入口是 `PUT /api/customers/{id}/users/{userId}`（不存在则创建，存在则更新/重授）和 `DELETE`（人工撤销）；没有到期概念。
- 主规格只允许 `customer_membership` 的窄物理删除，并明确不得推广到 `customer_user`。因此“自动到期删除”必须作为新的、窄的显式例外；人工撤销没有获得该授权。
- 时刻契约已由 `standard--backend-api-contract` 固定：输入带显式 offset，响应 UTC `Z` 毫秒；持久化统一 UTC 毫秒。
- `customer_user.id` 仍为 `BIGINT`；全库 UUID 改造尚未实现，本变更不提前改 ID 类型，也不绑定固定迁移版本。

## Goals / Non-Goals

**Goals:**

- 为已存在授权增加可编辑的“收回时间”，到期后查询即时失权。
- 只用有界后台任务物理删除“自动到期”的关系；人工撤销仍逻辑保留。
- 用显式创建/更新语义替代 upsert 混用，唯一 `customer+user` 不出现第二行。
- 精确处理到期、延期、删除、重授、唯一组合和事务失败的先后关系。
- 让所有依赖“有效授权”的客户/任务/会员查询共享同一时间谓词。

**Non-Goals:**

- 不把人工撤销改成物理删除，不删除 `disabled_at`，不改其首次写入语义。
- 不把物理删除例外推广到 `customer_task`、`task_user`、合同、通知或其它实体。
- 不实现全库 UUID；不新建外部调度器、运维入口、备份表或兼容读取。
- 不改变客户授权维护的既有权限矩阵（仍由 `cust edit=mng` 判定），除非用户另行确认。
- 不新增通知、作者、附件、历史表或到期提醒。

## Decisions

### D-C1：保留 `disabled_at`，新增自动收回时间

- `disabled_at` 原样保留：人工撤销仍写首次时刻、保留行、重复撤销幂等；`regrant` 仍可清除它。
- 新增可空列 `revoke_at DATETIME(3)`（产品名“收回时间”，列名暂定；最终名称可由父审统一，不改语义）；NULL 表示长期有效。
- 创建省略或显式 NULL 默认 NULL；更新省略保持，显式 NULL 清空；清空只维护现存行，不恢复或改写 `disabled_at`。
- 有效谓词：

```text
disabled_at IS NULL
AND (revoke_at IS NULL OR :now < revoke_at)
```

- `revoke_at` 只表示“计划自动收回时刻”，不替代 `disabled_at`；人工撤销动作立即生效并只写 `disabled_at`，关系行保留到 `revoke_at` 到期；自动收回到期后先即时失权、再由清理任务删除。
- `CustomerUser` 增加 `isActiveAt(Instant now)`、`updateRevokeAt(Instant at)`（`null` 表示清空/长期有效）；保留 `disable(Instant)` 的首次写入语义。`regrant` 允许未来时间或 NULL（长期有效），不能把已到期的行清掉 `disabled_at` 后静默复活。
- `CustomerUserView` 增加 `revokeAt` 与 `disabledAt`，`active` 改为按请求时刻计算；`createdAt` 继续返回，供 picker 判断可选区间。`disabledAt` 只用于创始人维护名单区分人工撤销，不向普通客户读取暴露。

### D-C2：查询时即时失权（不写查询）

- 所有“有效授权”查询增加 `:now` 参数，由服务层从注入的 `Clock` 取一次并 `truncatedTo(ChronoUnit.MILLIS)`：
  - `CustomerRepository` 的 `searchPage/countSearch/findAuthorizedCandidates/countAuthorizedCandidates/findTaskCustomers/countTaskCustomers`；
  - `CustomerUserRepository` 的名单 count/page、姓名行、`findActiveGrantSnapshot*`、`findActiveGrantSnapshots`；
  - `CustomerOperations.get` 的非 `mng` 关系判断；
  - `CustomerMembershipService.requireReadable`；
  - `CustomerUserService.page` 的 count/page；
  - `CustomerTaskOperations` 通过上述仓储获得的时间过滤，不另写第二套谓词。
- 查询只读，不因到期写 `disabled_at`、不补建关系、不触发清理；到期和人工撤销在读取上等价地“无授权”。
- 非 `mng` 人员无有效关系时仍返回 403；`mng` 看客户详情不受个人授权影响。到期不改变 403/404 的既有错误顺序，不泄露客户是否存在。
- 不把 `revoke_at` 判断放到客户端；服务端是唯一判定点。

### D-C3：自动到期清理

- 新增 `CustomerUserExpiryCleanupService`（一个服务文件），沿用 `EmployeeContractCleanupService`/`AvatarCleanupService` 的 Spring `@Scheduled` 模式：

```text
@pandora.customer-user.expiry-cleanup-interval-ms（默认 60000）
@pandora.customer-user.expiry-cleanup-batch-size（默认 100）
@pandora.customer-user.expiry-cleanup-max-pages（默认 10）
```

- `runOnce()` 使用进程内 keyset 游标 `(lastRevokeAt,lastId)` 推进，不每轮只取最早一批：
  1. 取一次 `now = clock.instant().truncatedTo(MILLIS)`；
  2. 按 `revoke_at ASC, id ASC` 取 `(revoke_at,id) > 游标` 且 `revoke_at IS NOT NULL AND revoke_at <= :now` 的最多 `batch-size` 行；首批之外的行即使首批全失败也不会被永久饿死；
  3. 逐行开真实新事务：`TransactionTemplate` 在构造时设置 `PROPAGATION_REQUIRES_NEW`，调用 `transaction.execute(...)`，不通过同类 `this` 自调用，避免 `@Transactional` 失效；
  4. 事务内 `findByIdForUpdate` 锁行、复核同一谓词、再调用带同一谓词的 `deleteExpiredById(id, now)`，返回 0/1；
  5. **每扫描一行就把游标推进到该行**（无论删除成功、复核后已不满足到期条件还是事务失败）；最多 `max-pages` 批；页空/末页时把游标重置为 null，下一轮从头开始；
  6. 单行失败只记日志并继续，游标仍前进；失败行在下一轮绕回后重试，不阻塞其后到期行。
- 游标是进程内优化，不落库、不新增表；重启后从头发起，最多重扫一轮，不改变删除合同的正确性。
- 到期清理不因 `disabled_at` 非空而跳过：只要 `revoke_at` 非空且 `<= now`，此前人工撤销过的行同样删除。人工撤销动作本身仍只写 `disabled_at`，不调用删除。
- 延期更新与清理使用同一行锁：更新先锁 `customer` 再锁关系行，清理只锁关系行。更新先提交时复核看到未来时间而跳过；清理先删除时更新拿到空行，按锁后行不存在统一返回 404 `NOT_FOUND`，不重建。409 只用于重复创建或重授时间冲突，不用于该竞争。
- 不写额外审计行：自动到期是系统清理，不伪造操作者；人工撤销的既有审计不变。
- 索引：新增 `idx_customer_user_revoke (revoke_at, id)` 供到期扫描；保留既有 `(user_id, disabled_at, customer_id)`，必要时新增客户维度 `(customer_id, disabled_at, revoke_at, user_id)` 供名单分页，但不删除旧索引。

### D-C4：收回时间编辑边界与 picker

- 更新值必须满足 `revoke_at >= created_at`；可以早于当前编辑时刻（立即失权），但不得早于创建时刻。
- 时间一律以 UTC 毫秒持久化；请求必须带显式 offset，超过 3 位小数拒绝；服务端不以 JVM/数据库时区猜测。
- 更新时缺少 `revokeAt` 表示保持原值；显式 `null` 清空为长期有效；清空只更新 `revoke_at`，不恢复或改写 `disabled_at`。
- APP picker 显示到分钟，必须把服务端 `createdAt` 向上取整到下一分钟作为创建当日最早可选分钟：秒或毫秒任一非零时取 `createdAt` 截断到分钟后再加 1 分钟；恰好为整分钟时取该分钟。早于该分钟的选项禁用并显示“不可早于授权创建时间”，不得因此整体禁用同日更晚的合法时刻；例如 `createdAt=10:23:45.123` 时 10:23 不可选、10:24 及同日更晚可选，`createdAt=10:23:00.000` 时 10:23 可选。
- 选择不早于 `createdAt` 的过去时刻（含创建当日合法分钟）时提示“保存后立即收回”；提交前仍用精确 `createdAt` 校验，picker 的分钟值不得回退到该分钟起点造成 `< createdAt`。
- 显示按设备本地时区格式化为 `yyyy-MM-dd HH:mm`，提交按 UTC；不能在客户端用本地时间判断是否到期。
- picker 提供明确的“清空收回时间（长期有效）”动作；清空提交显式 `null`，不是省略字段；界面显示“长期有效”而非日期；已人工撤销的行清空后仍显示撤销状态。
- 更新成功后刷新该客户授权列表；若当前操作者自己的关系被收回，后续请求按 403 失权，页面沿用既有 `handleFailure` 清理，不保留可操作草稿。

### D-C5：创建与更新现有关系拆开

为消除旧 `PUT` 的 upsert/重授混用，采用显式拆分（属于对外契约破坏性变更，生成客户端同步）：

| 方法与路径 | 语义 | 关键错误 |
|---|---|---|
| `POST /api/customers/{id}/users` | 创建新关系；body 含 `userId`、四项 bool、可选 `revokeAt`；省略或显式 NULL 都保存 NULL（长期有效） | 同 `customer+user` 已存在 → 409 `STATE_CONFLICT`，不写第二行；客户/用户不存在 → 404；无权 → 403；字段非法 → 400 |
| `PUT /api/customers/{id}/users/{userId}` | 只编辑已存在关系；body 含四项 bool、可选 `revokeAt`；省略保持、显式 NULL 清空；不清 `disabled_at` | 关系不存在（从未创建或已自动删除）→ 404，不插入；`revokeAt < createdAt` → 400 `VALIDATION_FAILED(revokeAt)`；已撤销行保持撤销 |
| `POST /api/customers/{id}/users/{userId}/regrant` | 显式重授仍存在的行：清 `disabled_at`，允许未来 `revokeAt` 或 NULL（长期有效） | 关系不存在 → 404；`revoke_at` 已过且未给未来值/NULL → 409；不插入第二行 |
| `DELETE /api/customers/{id}/users/{userId}` | 仅对当前有效关系人工撤销：首次写 `disabled_at`，保留行；已撤销/已到期/缺失幂等 | 无权 → 403；不物理删除；不把已到期行改成人工撤销 |
| `GET /api/customers/{id}/users` | 默认当前有效名单；创始人维护可加 `includeInactive=true` | 既有权限/分页语义不变；含状态下拉时仍只创始人可读 |

- 后端 `pandora_server/src/com/pandora/server/requests/CustomerDtos.java` 的 `CustomerUserWrite` **从 record 改为同文件 `UpdateRequest` 的 JsonSetter + presence 模式类**：字段含四项 bool、`Instant revokeAt` 和只表示“请求是否出现该键”的 `revokeAtPresent`；四项 bool 也用 `@JsonSetter` 绑定，但无 presence 语义（缺省/NULL=false，维持整单替换）。`revokeAt` 用 `@JsonSetter("revokeAt")` 设置值并将 present 置 true（显式 null 也置 true），`hasRevokeAt()` 供服务层判断。`revokeAt` 三态固定为：缺键=保持、显式 null=清空、非空=设置。创建请求同样以缺省/NULL 为长期有效，不借更新时间语义。
- Dart 在 `pandora_actions/lib/core/api/customer_update_patch.dart` 增加窄子类 `CustomerUserWritePatch extends api.CustomerUserWriteRequest`，复用同文件 `toJson` 模式，不引新依赖：四项 bool 照常输出；`revokeAtPresent=false` 时不输出 `revokeAt`，`true` 且值为 null 时输出 `"revokeAt": null`，非空时输出 UTC 时间；`CustomerApiRepository.setCustomerUser` 继续调用生成的 `apiCustomersIdUsersUserIdPut`，不 raw HTTP、不改生成器。清空、保持、设置三态分别映射到该子类构造参数。
- 实际序列化必须被测到：后端 setter 单测读取真实 JSON 的缺键/显式 null/非空并断言 `hasRevokeAt` 与字段值；HTTP 测试用真实请求体断言保持/清空/设置；Flutter 的 `toJson` 单测与仓储 MockClient 捕获请求体断言“缺键/显式 null/非空”三种形状，不能只用假仓储断言业务参数。
- 创建请求不得通过 `PUT` 隐式发生；更新不得插入。唯一键 `uk_customer_user_pair` 是最后防线，唯一冲突映射 409 并回滚事务。
- `POST` 创建时若同一组合已有任意状态行（有效、人工撤销、自动到期未清理）一律 409，提示改用更新现有关系；自动删除后的新建才走 `POST`。
- `PUT` 只编辑四项 bool/收回时间，即使目标行已人工撤销也保持撤销；要恢复授权必须调用单独的 regrant 动作。若现有 `revoke_at` 已到期，regrant 必须同时给出未来的 `revokeAt` 或显式 NULL，否则 409，不能清掉撤销后立刻又到期。
- 自动到期删除后的迟到 `PUT` 返回 404；客户端只能重新创建，不允许服务端静默重建旧关系。
- `GET ...?includeInactive=true` 只用于创始人维护：返回有效、人工撤销、已到期待清理三种行，携带 `active/disabledAt/revokeAt`，仍按 `userId ASC, id ASC` 稳定分页。默认列表仍只返回有效行，普通读取路径不扩大。
- 没有这个维护视图时，已存在但不可见的行会与 `POST` 的 409、`PUT` 的 404 形成死路；因此维护视图必须有“已撤销/已到期待清理”分组，可对仍存在的行编辑或显式重授。选择员工时若命中已有行，客户端提示到该分组编辑，不把 409 显示成普通失败。
- 客户端落点：`customer_models.dart` 的 `CustomerUser` 增加 `active/revokeAt/disabledAt`，`customer_repository.dart` 的 `listCustomerUsers` 增加 `includeInactive`；`customer_api_repository.dart` 使用 `CustomerUserWritePatch` 并继续调生成端点；`customer_user_access_section.dart` 增加状态分组、收回时间 picker/清空与创建/更新分流。新增人员走创建，点已有行只走更新，已撤销行另走显式重授动作；删除仍表示人工撤销。

### D-C6：旧重授/保留语义的落点

- 人工撤销：只对当前 `active` 行写第一次 `disabled_at`；已撤销、已到期或缺失均幂等无操作。重复撤销不覆盖；撤销动作本身不删除，行继续保留，但若 `revoke_at` 非空且到期，后续清理仍会删除，不设永久保留例外；审计保持现有 `CUSTOMER_USER_REMOVE`。
- 明确重授：只通过单独 regrant 动作作用于仍存在的行，清 `disabled_at`，四项 bool 按本次请求；若 `revoke_at` 已过且未同时给未来时间或 NULL，拒绝。重授不插入第二行，更新接口本身不执行重授。
- 自动到期：`disabled_at` 保持为空，查询先失权，清理后行消失；删除后重新授权是新的创建，不复用旧 id。
- 更新四项 bool 不得清 `disabled_at`，也不得隐式清 `revoke_at`；延期或清空只能通过显式 `revokeAt` 字段完成，清空不改写 `disabled_at`。

### D-C7：事务、锁顺序与审计

- 写事务顺序统一：字段校验 → 权限 → 锁 `customer` 行 → 锁 `customer_user` 行（`FOR UPDATE`）→ 复核/写入 → 审计成功记录提交。
- 创建：客户行锁后按 `(customerId,userId)` 当前读；已存在则 409，绝不再走旧 upsert。若并发仍撞唯一键，捕获并映射 409，事务回滚，不写半条记录。
- 更新：客户行锁 + 关系行锁后重读 `disabled_at/revoke_at/created_at`；关系不存在返回 404；`revokeAt < createdAt` 返回 400；更新不清 `disabled_at`。重授使用独立动作，同一锁序下复核 `revoke_at`，非法返回 409。
- 人工撤销：锁后只写首次 `disabled_at`；不存在或已撤销幂等成功；不调用任何物理删除仓储。
- 清理：每行独立 `REQUIRES_NEW`，锁后复核 + 条件删除；单行异常不影响其它行，也不把失败伪装成删除成功。
- 审计快照增加 `revokeAt`（不改变既有 `disabled` 字段）；创建/更新/人工撤销沿用现有动作，自动清理不写审计。
- 任一成功审计写入失败必须回滚对应写事务；失败审计沿用现有 `audit.failure`，不得留下已成功但未审计的业务写入。

### D-C8：迁移、索引与 UUID 联动

- 前向迁移只 `ALTER TABLE customer_user ADD COLUMN revoke_at DATETIME(3) NULL`（NULL=长期有效）并加索引；不删 `disabled_at`，不 `UPDATE` 存量行，不备份、不双读。
- 存量行保持 `revoke_at NULL`，不填默认日期、不做无意义回填；把生效授权填成过去会立刻失权，填成未来会凭空改变授权期限，二者都不做。
- 现有 `disabled_at` 非空行保持原样；若它们已有可用的 `revoke_at`，到期清理按同一谓词删除；若 `revoke_at` 为空/未到期，则继续保留。迁移本身不删除任何行。
- 迁移文件名实施时取当前 head 的下一个可用序号；`customer_user` 仍 `BIGINT`，不提前 UUID；若 `refactor-resource-uuid-identifiers` 先落地，按该计划的类型/外键顺序迁移，不绑定固定版本。

### D-C9：NULL 语义已确定

- `revoke_at NULL` 表示长期有效，已按根问题 `plan/customer-liaison-import-and-notifications-1` 的答复固定。
- 创建省略/显式 NULL 都默认 NULL；更新省略保持，显式 NULL 清空；清空只维护现存行，不恢复或改写 `disabled_at`。
- 维护权限继续沿用现行只有创始人（`cust edit=mng`），不扩展角色。

### D-C10：后续规格与测试落点

- `backend--customer-user`：定义共用有效谓词、收回时间字段与编辑边界、即时失权、人工撤销动作只写 `disabled_at`、自动到期窄删除、创建/更新/重授冲突。客户范围、任务候选/绑定、创建任务客户、会员读取引用该“有效”定义，不各复制整段 MODIFIED。
- `standard--backend-data-model-common`：只新增 `customer_user` 自动到期删除例外；人工撤销动作和其它实体不变。
- `frontend--field-customer-detail`：picker 下界、即时失权、创建/更新分流、重授冲突提示。
- 拟建/更新测试（具体 locator 在 test-plan 逐场景落）：
  - `tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java`：边界、即时失权、NULL 长期有效、显式清空、清空不恢复 `disabled_at`、人工撤销只写 `disabled_at`。
  - `tests/CustomerUserTest/CustomerUserRevokeAtHttpTest.java`：创建省略/显式 NULL、更新省略保持、更新显式 NULL 清空、偏移与毫秒、真实请求体三态。
  - `tests/CustomerUserTest/CustomerUserWriteSerializationTest.java`：真实 JSON 缺键、显式 null、非空时间反序列化后 `hasRevokeAt` 与字段值。
  - `tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java`：到期一律删除、首批全失败后游标仍推进并处理后续行、逐行 `TransactionTemplate` 新事务、失败隔离、有界批量。
  - `tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java`：延期 vs 删除、清理先删后迟到更新统一 404。
  - 更新 `CustomerUserMysqlTest`、`CustomerUserConcurrencyMysqlTest`、`CustomerFoundationMysqlTest`、`CustomerPermissionMysqlTest`、`CustomerTaskMysqlTest`、`TaskCreateCustomerTransactionMysqlTest` 中仍在断言旧 `disabled_at` 语义的用例；更新前不能标 `[X]`。
  - `pandora_actions/test/field/customers/customer_user_access_test.dart`：分钟 picker 向上取整、同日合法过去时刻、清空长期有效且不恢复撤销、创建/更新分流、失权/冲突。
  - `pandora_actions/test/api_field/customer_user_write_patch_test.dart`：`toJson` 缺键/显式 null/非空三态。
  - `pandora_actions/test/api_field/customer_api_repository_test.dart`：MockClient 捕获真实 PUT 请求体三态，确认仍调用生成端点。

## Risks / Trade-offs

- 新增 `revoke_at` 与 `disabled_at` 两个时间语义并存，若命名/文案不清会混淆；规格和 UI 必须固定“收回时间=自动到期、撤销=人工即时且保留”的区别。
- 拆分 API 是破坏性变更，旧生成客户端/调用方会收到新的未找到/冲突错误；必须同批更新 OpenAPI、生成物和 APP。
- 清理任务只锁关系行、更新先锁客户再锁关系行；若未来别处反向先锁关系再锁客户，会引入死锁，需保持锁序。
- 到期后到清理前的行仍存在，任何按 `disabled_at` 手工查询/运维脚本都可能把它当无效历史；本变更不提供第二套有效字段，所有入口必须走共享谓词。
- 自动清理不写审计会丢失“系统何时删除”的可追溯性；当前不新增系统审计动作，若父审要求再补，不能伪造成操作者审计。
