## Why
用户明确要求所有评论不可删除，并同步实现；删除能力必须直接移除，不能通过逻辑删除、保留拒绝接口或兼容回退继续存在。

## What Changes
- 任务与日志评论仅追加、读取；移除删除按钮与确认、客户端端口、HTTP 路由、服务方法、仓储删除所需读取及实体停用方法。
- 移除 canDelete 响应字段，重新从服务端派生 OpenAPI 并生成客户端，不手改生成物。
- 评论实体不可变；旧 disabled 标记仅只读过滤旧记录，不新增写入或恢复方法，不自动恢复或删除历史数据。
- 同步评论、两端页面、权限和公共数据约束及测试计划，验证旧地址无映射、主体权限和分页发表不回归。

## Capabilities
### Modified Capabilities
- `backend--comment`: 所有评论不可删除及仅追加合同。
- `frontend--field-journal`: 日志评论取消删除能力。
- `frontend--field-task-detail`: 任务评论取消删除能力。
- `backend--role-permission`: 任何身份不授予评论删除。
- `standard--backend-data-model-common`: 禁删评论不适用逻辑删除回退。

## Impact
共享评论服务、实体、仓储、HTTP、前端组件与端口、派生契约和生成客户端、相关测试。历史已删除记录不恢复，不修改已执行迁移，不影响标签删除或任务本身合法生命周期。
