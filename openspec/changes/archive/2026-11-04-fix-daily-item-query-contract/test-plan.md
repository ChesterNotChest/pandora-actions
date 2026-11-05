# Test Plan

## backend--daily-item

### Requirement: 时间范围读取

#### Scenario: 左闭右开边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeIsLeftClosedRightOpenAndSorted
- Assertion scope: 真实 MySQL 中在 `FROM`、`INSIDE`、`TO` 各创建事项；`list(owner, FROM, TO)` 只返回 `from`、`inside-1`、`inside-2`，不返回终点 `to`；以 `TO` 为起点、`TO.plusSeconds(1)` 为终点时返回 `to`，证明右端点为下一区间的左闭起点；从毫秒后一位起读和从 `INSIDE` 起读都不包含 `FROM` 起点项。

#### Scenario: 稳定排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeIsLeftClosedRightOpenAndSorted
- Assertion scope: 两条 `INSIDE` 事项按 `id` 升序返回；同一范围连续两次读取的 `List` 完全相等；追加 45 条后单次范围读取返回全部 48 条，末尾为 `extra-44`，不按默认分页截断。
- Coverage note: 追加的 45 条只检查总数和末条，没有逐条断言其排序。

#### Scenario: 空范围成功返回空数组

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::emptyRangeReturnsEmptyArray
- Assertion scope: 已认证 GET 带两个范围参数、Service 返回空集合时，HTTP 200、`success=true`、`data` 为数组且为空，不返回错误体。

#### Scenario: 缺少或倒置的边界被拒绝

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::rangeRequiresBothBoundsAndFromBeforeTo
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemServiceTest.java::listRejectsInvalidRangeAndScopesToActor
- Assertion scope: 已认证请求缺 `start_time_from`、缺 `start_time_to`、格式无效、起点等于或晚于终点时返回 400 `VALIDATION_FAILED`，分别定位 `start_time_from` 或 `start_time_to`，Service 零交互；Service 直接收到 `null` 边界或倒置边界时抛出同字段的校验错误，合法调用以 actor id 作为 owner 并向下传递起止时刻。

#### Scenario: 不返回他人或已删除事项

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemMysqlTest.java::rangeExcludesOtherOwnersAndDeletedItems
- Assertion scope: 真实 MySQL 中 owner 的有效项 `keep`、owner 已删除项 `deleted`、另一 owner 的有效项 `foreign` 同处一个范围；owner 读取只得到 `keep` 的 id 和 content，另一 owner 读取只得到 `foreign`，不返回已删除项或对方的标识与内容。

#### Scenario: 契约声明边界必填且保持字符串

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java::rangeBoundsAreRequiredStrings
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemOpenApiContractTest.java::generatedDailyItemRangeUsesRequiredStrings
- Assertion scope: 分别读取服务端与客户端两份 OpenAPI 快照的 GET `/api/daily-items` parameters；对 `start_time_from`、`start_time_to` 断言 `in=query`、`required=true`、schema `type=string`、schema 不含 `format`；生成 Dart 客户端两个参数均为 `required String?`，调用必须传参但类型允许显式 null。

#### Scenario: 认证先于范围参数校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::missingRangeParamsStillAuthenticateFirst
  - [X] pandora_server/src/com/pandora/server/tests/DailyItemApiTest.java::rangeRequiresBothBoundsAndFromBeforeTo
- Assertion scope: 无 Bearer 且完全不带两个范围参数时返回 401 `UNAUTHENTICATED`，Service 零交互；带有效 Bearer 但逐个缺少边界时返回 400 `VALIDATION_FAILED` 并定位字段。两者共同证明认证先于边界校验，而不是 Spring 在认证前因必填参数缺失返回 400。
- Coverage note: 未覆盖携带无效、过期或格式错误 Bearer 且缺参的组合；现有用例覆盖无凭据和有效凭据两侧，足以固定顺序回归的主要分界。
