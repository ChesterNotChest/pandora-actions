## ADDED Requirements

### Requirement: 任务集合读取支持仅本人关联的过滤

`GET /api/tasks` SHALL 接受可选 `associatedOnly`（布尔，默认 `false`）。为 `true` 时，集合 SHALL 只包含满足以下两条的任务：当前操作者在 `task_user` 中存在有效关联（`disabled = false`），且任务创建者不是当前操作者。该条件 SHALL 与权限范围、逻辑删除、`status`、`keyword` 及日期交集全部 AND，`count` 与取页 SHALL 使用同一谓词。

`associatedOnly` SHALL NOT 扩大查看范围：既有的权限范围谓词继续生效，本参数只在其中再收窄。不提供该参数或传 `false` 时，集合 SHALL 保持本规格既有的「创建者 ∪ 有效关联人」行为不变。

#### Scenario: 只返回我关联且不是我创建的任务

- **WHEN** 请求 `GET /api/tasks?associatedOnly=true`，操作者既是任务 A 的创建者又被关联到任务 A，且被关联到任务 B
- **THEN** 只返回任务 B，不返回任务 A，也不返回操作者仅凭创建者身份可见的任务

#### Scenario: 关联关系失效后不再出现

- **WHEN** 操作者与某任务的有效关联被置为失效，再次请求 `associatedOnly=true`
- **THEN** 该任务不再进入集合，集合总数与分页同步减少

#### Scenario: 与状态过滤同时生效

- **WHEN** 请求同时给出 `associatedOnly=true` 与 `status=IN_PROGRESS&status=CLOSED`
- **THEN** 只有我关联、不是我创建、且状态为进行中或已关闭的任务进入集合，待审核与已驳回任务即使存在有效关联也不出现

#### Scenario: 不传参数时行为不变

- **WHEN** 请求 `GET /api/tasks` 不提供 `associatedOnly`
- **THEN** 集合仍按既有「创建者 ∪ 有效关联人」与权限范围返回，不因本参数新增收窄
