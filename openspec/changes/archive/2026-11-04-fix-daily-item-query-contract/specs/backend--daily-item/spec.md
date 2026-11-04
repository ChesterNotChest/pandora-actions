# Spec Delta

## MODIFIED Requirements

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
