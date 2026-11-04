# backend--daily-item Specification

## Purpose

定义员工私有每日事项的最小数据模型与仅本人可用的范围读取、创建、部分更新和逻辑删除接口，明确归属、时间、排序、错误与审计边界，使私人计划不进入任务审核和公司可见范围。

## Requirements

### Requirement: 每日事项仅由本人读写

`daily_item` 每行 SHALL 有且仅有一个 `owner_id`，该值只由服务端从当前认证身份派生。请求体中的 owner 字段 SHALL 被拒绝；查询参数中的 owner 不进入接口契约，携带时 SHALL 被忽略且不改变归属；路径只接受 `{id}`，不提供 owner 段。面向客户端的集合读取 SHALL 只返回当前操作者自己的有效事项；按标识修改或删除 SHALL 只有该 owner 可以执行。主管、管理员、创始人等任何职位 SHALL NOT 因职位获得额外访问权。未认证返回 `UNAUTHENTICATED`；他人已存在事项返回 `FORBIDDEN` 且不返回内容；不存在返回 `NOT_FOUND`。

#### Scenario: 本人读取只得到自己的事项
- **WHEN** 两个用户各自创建每日事项后分别读取同一时间范围
- **THEN** 每个响应只包含自己的事项，不包含对方的事项标识或内容

#### Scenario: 非本人不能修改或删除
- **WHEN** 用户对另一用户已存在的事项发起 PATCH 或 DELETE
- **THEN** 返回 `FORBIDDEN`，目标内容、时间、归属和删除标记保持不变

#### Scenario: 管理员也不绕过
- **WHEN** 主管、管理员或创始人读取、修改或删除他人每日事项
- **THEN** 仍按本人范围处理，不获得额外读取或写入结果

#### Scenario: 未认证请求被拒绝
- **WHEN** 未携带有效登录凭据请求任一每日事项接口
- **THEN** 返回 `UNAUTHENTICATED`，不执行读取或写入

#### Scenario: 请求体 owner 被拒绝
- **WHEN** 创建或修改请求体携带 owner 相关字段
- **THEN** 返回 `VALIDATION_FAILED`，不写入也不改变归属

#### Scenario: 查询与路径 owner 不形成接口
- **WHEN** GET 携带 owner 查询参数，或请求使用含 owner 段的多段路径
- **THEN** 查询参数被忽略且结果仍按认证 actor 归属；多段路径不匹配任何每日事项接口并返回 404，不调用 Service

### Requirement: 每日事项表保持最小形状

`daily_item` 表 SHALL 只含 `id`、`owner_id`、`content`、`start_time`、`created_at`、`updated_at`、`disabled`；SHALL NOT 含 `end_time`、状态、关联人、标签、审核或恢复字段。`content` 去除首尾空白后 SHALL 为 1 至 200 个 UTF-16 代码单元；`start_time` 必填。`created_at` 和 `updated_at` SHALL 由服务端以 UTC 毫秒写入，创建后 `created_at` 不变；`disabled` 只表达逻辑删除。迁移 V42 SHALL 只新增表与索引，不回填历史数据。

#### Scenario: V42 建立最小表
- **WHEN** 在空数据库上执行到 V42 的迁移
- **THEN** 存在 `daily_item` 表及本章要求的列和 owner 范围索引，且不存在 `end_time` 或状态列

#### Scenario: 审计字段由服务端写入
- **WHEN** 创建或修改一条每日事项
- **THEN** `created_at`、`updated_at` 为服务端 UTC 毫秒时刻；修改后 `updated_at` 刷新而 `created_at` 保持不变

#### Scenario: 迁移不修改历史数据
- **WHEN** 执行 V42
- **THEN** 只创建新表与索引，不插入、回填或改写任何既有业务数据

### Requirement: 创建与时间输入

`POST /api/daily-items` SHALL 接受 `content` 与 `start_time`。`content` 去空白后为 1 至 200 个 UTF-16 代码单元；`start_time` SHALL 是带 `Z` 或 `±HH:MM` 的 ISO 8601 时刻，小数位最多 3 位。服务端 SHALL 按同一 UTC 瞬时保存并输出 3 位毫秒，SHALL NOT 按业务日取整或重建时分秒。创建者只取自当前身份，请求体中的 owner、范围之外的身份字段和未知字段 SHALL 被拒绝。成功 SHALL 返回 200 和统一响应体中的 `id`、`content`、`start_time`，不返回 owner 或审计列。

#### Scenario: 创建成功返回最小形状
- **WHEN** 已认证用户提交合法 `content` 与带偏移的 `start_time`
- **THEN** 返回 200 和统一响应体，数据只含 `id`、`content`、`start_time`，时刻为 UTC `Z` 三位毫秒，不含 owner、`created_at` 或 `updated_at`

#### Scenario: 内容为空或超长被拒绝
- **WHEN** 提交去除首尾空白后为空或超过 200 个 UTF-16 代码单元的 `content`
- **THEN** 返回 400 `VALIDATION_FAILED` 并定位 `content`，不写入

#### Scenario: 时间缺少偏移或超过毫秒被拒绝
- **WHEN** 提交不带 `Z`/偏移的时刻，或小数位超过 3 位
- **THEN** 返回 400 `VALIDATION_FAILED`，不按服务端时区猜测或截断，也不创建记录

#### Scenario: 未知字段被拒绝且不落库
- **WHEN** 创建请求体携带 owner、`end_time` 或其他未知字段
- **THEN** 返回 400 `VALIDATION_FAILED`，不创建记录

#### Scenario: 服务端不按业务日取整
- **WHEN** 提交带具体时分秒毫秒的 `start_time`
- **THEN** 保存并读回同一瞬时，不改成业务日 00:00，也不把毫秒截成秒

### Requirement: 时间范围读取

`GET /api/daily-items` SHALL 要求 `start_time_from` 与 `start_time_to`，两者均为带偏移的 ISO 8601 时刻且 `start_time_from < start_time_to`。读取 SHALL 只返回当前操作者有效事项中 `start_time_from <= start_time < start_time_to` 的记录，按 `start_time` 升序、`id` 升序稳定排序。该读取 SHALL 在统一响应体的 `data` 中返回该范围的完整数组，不使用 `page`/`size`；无匹配时 SHALL 成功返回空数组。缺失、格式错误或倒置的边界 SHALL 返回 `VALIDATION_FAILED` 并定位字段。两份 OpenAPI 快照 SHALL 将两参数声明为必填 `string` 且无 `date-time` format；生成客户端 SHALL 保持 `String`。控制器 SHALL 认证先于边界校验，未认证缺参返回 `UNAUTHENTICATED`。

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

`PATCH /api/daily-items/{id}` SHALL 接受可选的 `content` 与可选的 `start_time`，但至少一个字段非 `null`；省略或 `null` 的字段保持原值，给出的字段按创建规则校验并写入。更新 SHALL NOT 改变 owner、`created_at` 或 `disabled`；SHALL 将 `updated_at` 刷新为服务端当前 UTC 毫秒。请求体中的 owner、未知字段 SHALL 被拒绝；他人事项 SHALL 返回 `FORBIDDEN`，不存在 SHALL 返回 `NOT_FOUND`。成功 SHALL 返回 200 和更新后的 `id`、`content`、`start_time`。

#### Scenario: 只改内容保留时间
- **WHEN** PATCH 只提供合法 `content`
- **THEN** 内容被更新，`start_time`、owner、`created_at` 保持不变

#### Scenario: 只改时间保留内容
- **WHEN** PATCH 只提供合法 `start_time`
- **THEN** 时刻按同一瞬时更新，`content`、owner、`created_at` 保持不变

#### Scenario: 空更新被拒绝
- **WHEN** PATCH 请求体不含 `content` 和 `start_time`，或两者都为 `null`
- **THEN** 返回 400 `VALIDATION_FAILED`，不刷新 `updated_at`

#### Scenario: owner 与未知字段被拒绝
- **WHEN** PATCH 请求体携带 owner、`end_time` 或其他未知字段
- **THEN** 返回 400 `VALIDATION_FAILED`，目标记录保持不变

#### Scenario: 更新时间刷新而创建时间不变
- **WHEN** 一次合法 PATCH 成功
- **THEN** 响应返回更新后的最小形状，`updated_at` 为本次更新时的服务端时刻，`created_at` 仍为创建时的值

### Requirement: 逻辑删除

`DELETE /api/daily-items/{id}` SHALL 仅由 owner 执行逻辑删除：成功返回 200 且 `data=null`，将 `disabled` 置为真并刷新 `updated_at`，数据行 SHALL 保留。删除后该事项 SHALL 不再出现在范围读取中；重复删除或不存在 SHALL 返回 `NOT_FOUND`。数据访问层 SHALL NOT 提供按主键、批量或全表的物理删除方法。

#### Scenario: 删除后不再出现在范围读取
- **WHEN** owner 删除一条每日事项后再次读取覆盖该事项的范围
- **THEN** 该事项不出现在结果中，但数据行仍存在且 `disabled` 为真

#### Scenario: 重复删除返回不存在
- **WHEN** 对同一事项再次发起 DELETE
- **THEN** 返回 `NOT_FOUND`，不产生第二次删除效果

#### Scenario: 删除保留数据行且无物理删除接口
- **WHEN** 检查删除后的数据库和数据访问层
- **THEN** 原行仍在，且数据访问层不存在按主键、批量或全表物理删除的方法

### Requirement: 统一错误与契约同步

每日事项接口 SHALL 使用项目统一响应体与错误族：参数失败 `VALIDATION_FAILED`（400）、未认证 `UNAUTHENTICATED`（401）、无权限 `FORBIDDEN`（403）、不存在 `NOT_FOUND`（404）、未预期失败 `INTERNAL_ERROR`（500）。OpenAPI SHALL 由控制器派生并提交；两份契约快照与共享生成客户端 SHALL 与实现同步，SHALL NOT 手工编辑契约或生成客户端。

#### Scenario: 错误体结构一致
- **WHEN** 任一每日事项请求以参数、认证、权限或不存在失败
- **THEN** 返回统一响应体，`success=false`，`error.code` 为对应错误族，字段错误位于 `error.fields`，不含堆栈或内部路径

#### Scenario: OpenAPI 与生成客户端同步
- **WHEN** 实现完成后执行契约导出与客户端生成检查
- **THEN** 两份契约快照包含四个每日事项端点及其稳定 operationId，生成客户端与契约一致且静态分析通过，不出现契约漂移
