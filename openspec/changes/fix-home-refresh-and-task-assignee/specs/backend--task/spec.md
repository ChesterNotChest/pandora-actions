# Spec Delta

## ADDED Requirements

### Requirement: 创建任务请求必须包含关联人

`POST /api/tasks` 的请求体 SHALL 要求 `assigneeUserIds` 非空：缺省、`null` 或空数组 SHALL 返回 400 `VALIDATION_FAILED`，并在 `error.fields.assigneeUserIds` 给出「请至少选择一个关联人」，且不得进入服务层创建逻辑。

导出的 OpenAPI 契约 SHALL 同步表达该约束：`TaskCreateRequest.required` 包含 `assigneeUserIds`，且该属性带 `minItems: 1`；`pandora_server/openapi.json`、`pandora_actions/openapi/openapi.json` 与生成客户端 SHALL 保持一致。

关联人存在性校验、初始标签校验与任务创建仍 SHALL 在同一事务内完成；编辑（`PUT /api/tasks/{id}`）、驳回后重提与关联人整组替换接口 SHALL NOT 受此约束影响。

#### Scenario: 缺省关联人

- **GIVEN** 用户具备任务创建权限
- **WHEN** 用户提交不含 `assigneeUserIds` 的创建请求
- **THEN** 返回 400 `VALIDATION_FAILED`，`error.fields.assigneeUserIds` 为「请至少选择一个关联人」，任务不被创建

#### Scenario: 空关联人数组

- **GIVEN** 用户具备任务创建权限
- **WHEN** 用户提交 `assigneeUserIds: []`
- **THEN** 返回同样的 400 校验失败，任务不被创建

#### Scenario: 至少一个关联人

- **GIVEN** 用户提交一个存在的用户标识
- **WHEN** 其余字段校验通过
- **THEN** 任务按既有规则创建并写入该关联关系

#### Scenario: 契约表达必填与数量下限

- **GIVEN** 从当前代码导出的 OpenAPI 文档
- **WHEN** 读取 `components.schemas.TaskCreateRequest`
- **THEN** `required` 包含 `assigneeUserIds`，该属性带 `minItems: 1`，两份快照与生成客户端同形

#### Scenario: 编辑与重提不受影响

- **GIVEN** 已存在任务的编辑请求或驳回重提请求
- **WHEN** 用户提交内容修改
- **THEN** 请求体不含关联人字段也能成功，既有关系保持不变
