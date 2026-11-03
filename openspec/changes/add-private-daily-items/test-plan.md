# Test Plan

> 本计划中标注 `[ ]` 的具名测试均为本次变更计划新增，尚未创建或运行；`[X]` 行为已阅读源码确认可复用的现有契约测试；机械检查使用仓库现有命令，也尚未在本变更中运行。`[ ]` 表示映射待实现或待检查后确认，不代表失败。该说明不替代下方逐场景的断言范围。

## backend--daily-item

### Requirement: 每日事项仅由本人读写

#### Scenario: 本人读取只得到自己的事项

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeExcludesOtherOwnersAndDeletedItems
- Assertion scope: 真实 MySQL 中 A、B 两个 owner 各创建事项；A 读取覆盖两者的范围只返回 A 的 id/content，B 的 id 不出现；B 读取同样只返回 B 的；已删除项也不出现。

#### Scenario: 非本人不能修改或删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::nonOwnerCannotEditOrDelete
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::crossOwnerMutationsAreForbiddenAndLeaveAllRowsUnchanged
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::nonOwnerPatchAndDeleteReturnForbidden
- Assertion scope: 对他人的有效事项执行 PATCH 或 DELETE 抛出/返回 `FORBIDDEN`；HTTP 403 响应体不含目标 content；目标 content、start_time、owner_id、disabled、updated_at 全部保持不变。
- Coverage note: Service 用例验证领域拒绝，MySQL 用例同时覆盖批量遍历：对他人多条事项逐条尝试 PATCH/DELETE 均被拒，所有行保持不变；API 用例验证 HTTP 403 与错误体不泄露内容。

#### Scenario: 管理员也不绕过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::privilegedRolesDoNotBypassOwnership
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::controllerForwardsOnlyActorId
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemSchemaContractTest.java::serviceHasNoRoleOrPermissionDependency
- Assertion scope: 真实 MySQL 中以 ADMIN、FOUNDER、DEPARTMENT_HEAD、TEAM_LEAD 测试用户读取他人范围仍只返回本人有效事项；对其余 owner 的事项执行 PATCH/DELETE 返回 `FORBIDDEN` 且目标行不变。API 用例让 `PermissionService` 返回带 ADMIN 角色的 `UserFact`，验证 Controller 只把 `.id()` 转给 Service，不转发角色；Service 构造器不依赖 `PermissionService`、`Role`、`PermissionEvaluator` 或权限操作枚举。
- Coverage note: 行为证据在真实 MySQL 与 API 转发层；Service 只有 owner id、不承担角色差异，结构合同证明其没有按职位分支。

#### Scenario: 未认证请求被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::allEndpointsRequireAuthorization
- Assertion scope: 无 `Authorization` 头调用 GET/POST/PATCH/DELETE 均返回 401，`error.code=UNAUTHENTICATED`；Service 零交互。

#### Scenario: 请求体 owner 被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createRejectsOwnerAndUnknownFields
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::patchRejectsOwnerAndUnknownFields
- Assertion scope: POST/PATCH 请求体带 `owner_id`、`ownerId` 或其它未知字段时返回 400 `VALIDATION_FAILED`，Service 零交互，因而不写入或改变归属。
- Coverage note: 两个严格请求体用例覆盖创建与修改入口；未知字段由同一 `DailyItemRequestJsonStrictness` 配置拒绝。

#### Scenario: 查询与路径 owner 不形成接口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::queryOwnerParameterIsIgnored
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::ownerPathSegmentHasNoRoute
- Assertion scope: GET 带 `owner_id`/`ownerId` 查询参数时仍以认证 actor id 调用 Service，不按查询参数切换 owner；`/api/daily-items/{ownerId}/{id}` 等多段 owner 路径不匹配任何每日事项接口并返回 404，Service 零交互。
- Coverage note: 两个 API 用例分别证明查询 owner 被忽略、路径 owner 不构成接口，不把“不接受 owner”误写成只测请求体。

### Requirement: 每日事项表保持最小形状

#### Scenario: V42 建立最小表

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMigrationMysqlTest.java::v42CreatesMinimalTableAndOwnerRangeIndex
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemSchemaContractTest.java::tableAndEntityHaveNoEndTimeOrStatus
- Assertion scope: 真实 MySQL 的 `information_schema` 中 `daily_item` 列集合恰好为 id、owner_id、content、start_time、created_at、updated_at、disabled，其中 content 为 VARCHAR(200) NOT NULL、三个时刻为 DATETIME(3) NOT NULL、disabled 默认 false；存在 `(owner_id, disabled, start_time, id)` 索引；不存在 `end_time`、状态、关联人、标签、审核或恢复列；实体字段与 V42 文本一致；再次执行 Flyway 为 no-op，版本仍为 V42。
- Coverage note: 迁移用例验证真实库结构，结构合同用例验证实体与 SQL 文本的同源约束。

#### Scenario: 审计字段由服务端写入

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::createAndPatchPersistUtcMillisAndAuditColumns
- Assertion scope: 使用 `MutableClock`；创建时时钟为 T1，数据库 `created_at=updated_at=T1`（UTC 毫秒）；推进到 T2 后 PATCH，数据库 `updated_at=T2`、`created_at` 仍为 T1；响应中的 `start_time` 与数据库 `start_time` 为同一瞬时。

#### Scenario: 迁移不修改历史数据

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMigrationMysqlTest.java::v42LeavesExistingRowsUntouchedAndDoesNotBackfill
- Assertion scope: 先迁移到 V41 并写入一条哨兵业务行，再执行 V42；哨兵行的列值不变，`daily_item` 为空，迁移只新增表与索引。

### Requirement: 创建与时间输入

#### Scenario: 创建成功返回最小形状

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createReturnsMinimalShape
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::createTrimsContentAndUsesActorAsOwner
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemSchemaContractTest.java::apiShapesExposeNoOwnerOrAuditColumns
- Assertion scope: POST 返回 200、`success=true`；`data` 仅含 `id`、`content`、`start_time`，`start_time` 为 UTC `Z` 三位毫秒；响应不含 owner/created_at/updated_at；Service 收到的 owner 为 actor id，content 已去除首尾空白，创建/更新时间取自服务端 `BusinessTime`。
- Coverage note: API 用例验证 HTTP/JSON 形状，Service 用例验证归属与内容清理，结构合同用例验证 DTO 组件没有 owner/end_time/审计字段。

#### Scenario: 内容为空或超长被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createValidatesContentLengthBoundaries
- Assertion scope: DTO compact constructor 先 strip；Bean Validation 对纯空白和 201 个 UTF-16 代码单元的 content 在进入 Controller 前返回 400 `VALIDATION_FAILED`，字段定位 `content`，Service 零交互；恰好 200 个代码单元的 content，以及原始 202 个代码单元但首尾包含可去除空白、strip 后 200 的 content，均通过校验并调用 Service；拒绝路径不产生写入。

#### Scenario: 时间缺少偏移或超过毫秒被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createRejectsTimeWithoutOffsetOrExcessPrecision
- Assertion scope: 不带 `Z`/偏移的 `start_time` 和小数位为 4 位的 `start_time` 均返回 400 `VALIDATION_FAILED`；请求体反序列化失败沿用统一 `body` 字段语义；Service 零交互，不按 JVM 时区猜测、不截断。

#### Scenario: 未知字段被拒绝且不落库

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::createRejectsOwnerAndUnknownFields
- Assertion scope: 带 `end_time`、`created_at`、`disabled` 等未知字段的 POST 返回 400 `VALIDATION_FAILED`，Service 零交互，因而不产生写入。

#### Scenario: 服务端不按业务日取整

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::createAndPatchPersistUtcMillisAndAuditColumns
- Assertion scope: 以 `2026-11-04T14:30:45.123+08:00` 创建后，数据库与读回响应对应 `2026-11-04T06:30:45.123Z`，不是业务日 00:00 或整秒；PATCH 只改内容时该时刻不变。

### Requirement: 时间范围读取

#### Scenario: 左闭右开边界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeIsLeftClosedRightOpenAndSorted
- Assertion scope: 起点、区间内、终点各一条事项，读取只返回起点和区间内两条；终点那条不返回；换用相邻区间时边界行为一致。

#### Scenario: 稳定排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeIsLeftClosedRightOpenAndSorted
- Assertion scope: 同一 start_time 的多条事项按 id 升序；不同 start_time 按时间升序；连续两次读取顺序完全一致。

#### Scenario: 空范围成功返回空数组

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::emptyRangeReturnsEmptyArray
- Assertion scope: 范围内无事项时返回 200、`success=true`、`data=[]`，不返回 404 或错误体。

#### Scenario: 缺少或倒置的边界被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::rangeRequiresBothBoundsAndFromBeforeTo
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::listRejectsInvalidRangeAndScopesToActor
- Assertion scope: 缺少 `start_time_from`、缺少 `start_time_to`、格式无效、起点等于或晚于终点均返回 400 `VALIDATION_FAILED` 并定位对应字段；合法时 Service 以 actor id 作为 owner 查询。
- Coverage note: API 用例验证 HTTP 字段定位，Service 用例验证范围比较与 owner 收窄。

#### Scenario: 不返回他人或已删除事项

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeExcludesOtherOwnersAndDeletedItems
- Assertion scope: 范围内他人的有效事项和本人的已删除事项均不出现在结果；结果条数与 id 集合只含本人有效项，不泄露被排除项的内容或标识。

### Requirement: 部分更新

#### Scenario: 只改内容保留时间

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::patchOnlyContentKeepsStartTime
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::patchAndDeleteReturnUnifiedResponses
- Assertion scope: PATCH 只带 content 时 content 被清理并更新，start_time、owner、created_at 不变；HTTP 返回 200 和更新后的 `id`/`content`/`start_time`。
- Coverage note: Service 用例验证字段保留，API 用例验证 PATCH 成功响应形状。

#### Scenario: 只改时间保留内容

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::patchOnlyStartTimeKeepsContent
- Assertion scope: PATCH 只带 start_time 时按同一瞬时更新，content、owner、created_at 不变；不按业务日取整或重建时分秒。

#### Scenario: 空更新被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::patchRequiresAtLeastOneField
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::emptyPatchIsRejected
- Assertion scope: `{}`、`{"content":null}`、`{"start_time":null}` 由 DTO 的 `@AssertTrue hasAnyField` 在 Bean Validation 阶段返回 400 `VALIDATION_FAILED`，Service 零交互，因而不刷新 updated_at；Service 用例另行防御性验证直接调用时的同一判据。
- Coverage note: API 用例验证 Web 层 400 与 Service 零交互，Service 用例验证领域层防御判据。

#### Scenario: owner 与未知字段被拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::patchRejectsOwnerAndUnknownFields
- Assertion scope: PATCH 带 `owner_id`、`ownerId`、`end_time` 等字段时返回 400 `VALIDATION_FAILED`，Service 零交互，因而不触碰目标记录。

#### Scenario: 更新时间刷新而创建时间不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::createAndPatchPersistUtcMillisAndAuditColumns
- Assertion scope: 合法 PATCH 后 `updated_at` 等于推进后的 `MutableClock` 时刻 T2，`created_at`、`owner_id`、`disabled` 保持原值；响应仍只含 id/content/start_time。

### Requirement: 逻辑删除

#### Scenario: 删除后不再出现在范围读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::deleteMarksDisabledAndRefreshesUpdatedAt
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::patchAndDeleteReturnUnifiedResponses
- Assertion scope: Service 用例验证 `disable` 置真且 `updated_at` 为服务端时钟；MySQL 用例验证该行仍存在、disabled 为真、updated_at 刷新；API 用例验证 DELETE 返回 200、`success=true`、`data=null`；随后覆盖该事项的范围读取不返回它。
- Coverage note: Service 验证领域状态，MySQL 验证持久化与过滤，API 验证 DELETE 成功响应形状。

#### Scenario: 重复删除返回不存在

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::deletingMissingOrAlreadyDeletedItemReturnsNotFound
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::deleteMissingReturnsNotFound
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange
- Assertion scope: 对不存在或已 disabled 的事项再次 DELETE 返回 404 `NOT_FOUND`；真实 MySQL 下第二次 DELETE 同样返回 `NOT_FOUND`；不产生第二次状态变化，不把重复删除伪装成成功。
- Coverage note: Service 用例验证领域判据，API 用例验证 HTTP 404，MySQL 用例验证真实仓储对已停用行的过滤。

#### Scenario: 删除保留数据行且无物理删除接口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::deleteKeepsPhysicalRowAndHidesFromRange
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemSchemaContractTest.java::repositoryExposesNoPhysicalDelete
- Assertion scope: 删除后按 id 仍能查到原行且 disabled 为真；`DailyItemRepository` 的公开方法中不存在 `delete`、`deleteById`、`deleteAll`、`remove` 或批量物理删除方法。
- Coverage note: MySQL 用例证明行被保留，结构合同用例证明数据访问层没有物理删除入口。

### Requirement: 统一错误与契约同步

#### Scenario: 错误体结构一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::errorsUseUnifiedResponseShape
  - [X] pandora_server/src/com/pandora/server/tests/GlobalExceptionHandlerTest.java::unexpectedExceptionIsWrappedAndSanitized
- Assertion scope: 参数失败、未认证、无权限、不存在四类响应均满足统一 `ApiResponse` 形状；`success=false`，`error.code` 分别为 `VALIDATION_FAILED`、`UNAUTHENTICATED`、`FORBIDDEN`、`NOT_FOUND`，字段错误在 `error.fields`，正文不含堆栈、异常类名或内部路径；全局未预期异常用例另行验证 500 `INTERNAL_ERROR`、`data` 为空且不泄露内部秘密或异常类名。
- Coverage note: 每日事项汇总用例覆盖本资源的四类失败；`[X]` 行是已阅读源码确认的现有全局异常契约，覆盖 500 分支，不声称已在本变更中运行。

#### Scenario: OpenAPI 与生成客户端同步

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java::snapshotsContainDailyItemEndpoints
  - [ ] python scripts/ci/check_contract.py
- Assertion scope: 两份已提交快照都含 `/api/daily-items` 的 GET/POST 与 `/api/daily-items/{id}` 的 PATCH/DELETE，operationId 精确为 `dailyItemList`、`dailyItemCreate`、`dailyItemUpdate`、`dailyItemDelete`，并含 `start_time`、`start_time_from`、`start_time_to` 属性，且不存在 `owner_id`/`ownerId` 请求或查询属性；随后从 test profile 服务端导出实际 OpenAPI，与两份快照比较，重新生成共享客户端后 `flutter analyze --no-pub` 通过，生成目录无未提交变化或未跟踪文件。任一差异使检查失败。
- Coverage note: 快照内容用例验证端点与字段确实写入契约；`check_contract.py` 是计划中的机械漂移检查，不是已运行结果；`--refresh` 生成步骤在 design D8，检查行只验证提交后的快照与生成物一致。
