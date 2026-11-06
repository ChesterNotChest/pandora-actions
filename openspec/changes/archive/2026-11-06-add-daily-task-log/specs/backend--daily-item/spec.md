## MODIFIED Requirements

### Requirement: 每日事项表保持最小形状

`daily_item` SHALL 含 id、owner_id、content、start_time、end_time、created_at、updated_at、disabled，不含状态、关联人、标签或审核字段。V42 保持不变；V45 SHALL 将旧事项结束时间回填为开始时间。审计时间由服务端设置。

#### Scenario: 旧事项迁移
- **WHEN** V45 迁移旧记录
- **THEN** end_time 等于 start_time，且不得为空


#### Scenario: V42 建立最小表
- **WHEN** 在空数据库上执行到 V42 的迁移
- **THEN** 存在 V42 原有列和 owner 范围索引；V42 阶段不存在 `end_time` 或状态列

#### Scenario: 审计字段由服务端写入
- **WHEN** 创建或修改一条每日事项
- **THEN** `created_at`、`updated_at` 为服务端 UTC 毫秒时刻；修改后 `updated_at` 刷新而 `created_at` 保持不变

#### Scenario: 迁移不修改历史数据
- **WHEN** 执行 V42
- **THEN** 只创建新表与索引，不插入、回填或改写任何既有业务数据
### Requirement: 创建与时间输入

POST SHALL 接受内容、开始和结束时刻，结束省略时沿用开始时刻；时刻 SHALL 带偏移且最多毫秒精度，结束不得早于开始。返回 id、content、start_time、end_time，不返回 owner 或审计字段；未知字段被拒绝。

#### Scenario: 创建跨天事项
- **WHEN** 提交合法跨天起止时刻
- **THEN** 保存相同瞬时并返回包含起止时刻的响应


#### Scenario: 创建成功返回最小形状
- **WHEN** 已认证用户提交合法 `content` 与带偏移的 `start_time`
- **THEN** 返回 200 和统一响应体，数据只含 `id`、`content`、`start_time`、`end_time`，时刻为 UTC `Z` 三位毫秒，不含 owner、`created_at` 或 `updated_at`

#### Scenario: 内容为空或超长被拒绝
- **WHEN** 提交去除首尾空白后为空或超过 200 个 UTF-16 代码单元的 `content`
- **THEN** 返回 400 `VALIDATION_FAILED` 并定位 `content`，不写入

#### Scenario: 时间缺少偏移或超过毫秒被拒绝
- **WHEN** 提交不带 `Z`/偏移的时刻，或小数位超过 3 位
- **THEN** 返回 400 `VALIDATION_FAILED`，不按服务端时区猜测或截断，也不创建记录

#### Scenario: 未知字段被拒绝且不落库
- **WHEN** 创建请求体携带 owner 或其他未知字段
- **THEN** 返回 400 `VALIDATION_FAILED`，不创建记录

#### Scenario: 服务端不按业务日取整
- **WHEN** 提交带具体时分秒毫秒的 `start_time`
- **THEN** 保存并读回同一瞬时，不改成业务日 00:00，也不把毫秒截成秒
### Requirement: 时间范围读取

GET SHALL 要求有效的 start_time_from 和 start_time_to，且前者早于后者；返回本人有效事项中 start_time < start_time_to 且 end_time >= start_time_from 的完整集合，按开始时刻和 id 升序排列。无结果返回空数组；无效边界返回校验错误，认证先于参数校验。

#### Scenario: 跨天事项与查询区间相交
- **WHEN** 事项开始于区间之前且结束在区间起点或之后
- **THEN** 结果包含该事项；开始于区间终点的事项不包含


#### Scenario: 左闭右开边界

- **WHEN** 范围起点和终点各有一条事项，范围内另有一条事项
- **THEN** 结果包含起点那条和范围内那条，不包含终点那条

#### Scenario: 稳定排序

- **WHEN** 多条事项的 `start_time` 相同或相近
- **THEN** 结果按 `start_time` 升序、再按 `id` 升序返回，连续两次读取顺序一致

#### Scenario: 空范围成功返回空数组

- **WHEN** 范围内没有任何本人的有效事项
- **THEN** 返回 200、`success=true` 且 `data` 为空数组，不返回错误

#### Scenario: 缺少或倒置的边界被拒绝

- **WHEN** 缺少任一范围参数、时刻格式无效，或起点不早于终点
- **THEN** 返回 400 `VALIDATION_FAILED` 并定位 `start_time_from` 或 `start_time_to`

#### Scenario: 不返回他人或已删除事项

- **WHEN** 范围内存在他人的事项或本人已逻辑删除的事项
- **THEN** 这些事项不出现在结果中，也不通过条数或标识泄露

#### Scenario: 契约声明边界必填且保持字符串

- **WHEN** 检查两份已提交的 OpenAPI 快照与共享生成客户端
- **THEN** 两个范围边界都标记为必填的 `string` 查询参数，不出现 `date-time` format，生成参数仍为 `String` 而非 `DateTime`

#### Scenario: 认证先于范围参数校验

- **WHEN** 未携带登录凭据请求 `GET /api/daily-items` 且同时缺少任一范围边界
- **THEN** 返回 401 `UNAUTHENTICATED`，不返回参数校验错误，也不调用服务读取
### Requirement: 部分更新

PATCH SHALL 接受 content、start_time、end_time 中至少一个非空字段，省略字段保持原值；更新后结束不得早于开始。owner、创建时间及删除标记不变；更新时间由服务端写入。未知字段拒绝，越权和不存在分别返回 FORBIDDEN 与 NOT_FOUND。

#### Scenario: 更新结束时刻
- **WHEN** 只提供合法 end_time
- **THEN** 仅更新结束时刻及更新时间，并返回完整起止时刻


#### Scenario: 只改内容保留时间
- **WHEN** PATCH 只提供合法 `content`
- **THEN** 内容被更新，`start_time`、owner、`created_at` 保持不变

#### Scenario: 只改时间保留内容
- **WHEN** PATCH 只提供合法 `start_time`，且不晚于原结束时刻
- **THEN** 时刻按同一瞬时更新，`content`、owner、`created_at` 保持不变

#### Scenario: 空更新被拒绝
- **WHEN** PATCH 请求体不含 content、start_time 和 end_time，或三者都为 null
- **THEN** 返回 400 `VALIDATION_FAILED`，不刷新 `updated_at`

#### Scenario: owner 与未知字段被拒绝
- **WHEN** PATCH 请求体携带 owner 或其他未知字段
- **THEN** 返回 400 `VALIDATION_FAILED`，目标记录保持不变

#### Scenario: 更新时间刷新而创建时间不变
- **WHEN** 一次合法 PATCH 成功
- **THEN** 响应返回更新后的最小形状，`updated_at` 为本次更新时的服务端时刻，`created_at` 仍为创建时的值

## ADDED Requirements

### Requirement: 每日事项支持跨天结束时刻

每日事项 SHALL 保存并返回 `end_time`；旧记录的结束时刻 SHALL 回填为其开始时刻。结束时刻不得早于开始时刻。带偏移时刻按同一 UTC 瞬时保存，保留毫秒精度。

#### Scenario: 跨天事项覆盖查询区间
- **WHEN** 事项开始于查询区间之前且结束于区间起点或之后
- **THEN** 范围查询返回该事项；开始于区间终点的事项不返回

#### Scenario: 迁移旧记录
- **WHEN** V45 应用于已有每日事项
- **THEN** 每条旧记录的结束时刻等于原开始时刻
