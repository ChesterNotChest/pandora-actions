# Spec Delta

## ADDED Requirements

### Requirement: 任务集合读取支持我的任务与事件类型过滤

`GET /api/tasks` SHALL 接受可选布尔 `mineOnly`（默认 `false`）和可选枚举 `eventType`（`PERSONAL` / `COMPANY`）。`mineOnly=true` 时集合 SHALL 只含当前操作者创建的任务或当前操作者在 `task_user` 存在有效关联的任务；`eventType=PERSONAL` SHALL 只含当前操作者创建的任务，`COMPANY` SHALL 只含他人创建的任务。两个条件 SHALL 与权限范围、逻辑删除、`status`、`keyword`、日期交集及彼此全部 AND，`count` 与取页 SHALL 使用同一谓词和既有排序。事件类型 SHALL 由创建者与查看者派生，SHALL NOT 新增存储列。参数 SHALL NOT 扩大查看范围；未知 `eventType` SHALL 返回 `VALIDATION_FAILED`；不提供参数时既有行为不变。

#### Scenario: 我的任务只含我创建或我关联

- **WHEN** 操作者被关联到任务 A、创建了未关联自己的任务 B、并且下级创建了既未关联操作者又不是操作者创建的任务 C，请求 `GET /api/tasks?mineOnly=true`
- **THEN** 集合只返回 A 和 B，C 不出现，`total` 与取页同源

#### Scenario: 事件类型按查看者派生

- **WHEN** 同一任务由他人创建并关联给操作者，先请求 `eventType=COMPANY` 再请求 `eventType=PERSONAL`
- **THEN** 前者的集合包含该任务、后者不包含；操作者自己创建的任务结果相反，且与摘要 `source` 一致

#### Scenario: 我的任务与事件类型组合

- **WHEN** 请求同时给出 `mineOnly=true` 与 `eventType=COMPANY`
- **THEN** 只返回他人创建并有效关联操作者的任务，我创建但未关联我的任务不出现

#### Scenario: 组合条件与总数同源

- **WHEN** 请求同时给出 `mineOnly=true`、`eventType=PERSONAL`、部分 `status`、`keyword` 与日期交集
- **THEN** 每页与 `count` 使用同一谓词，排序仍为既有四键，分页不因先取回再筛而错位

#### Scenario: 未知事件类型被拒绝

- **WHEN** 请求 `eventType` 取 `PERSONAL`、`COMPANY` 之外的值
- **THEN** 返回 `VALIDATION_FAILED` 并在字段集中指明 `eventType`，不读取任务集合

#### Scenario: 不提供参数时行为不变

- **WHEN** 请求 `GET /api/tasks` 不提供 `mineOnly` 与 `eventType`
- **THEN** 集合仍按既有权限范围、`associatedOnly`、`associatedUserId`、状态、关键词、日期与排序返回
