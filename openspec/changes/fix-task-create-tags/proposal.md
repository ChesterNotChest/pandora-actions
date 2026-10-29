# Proposal

## Why

员工端新建任务页没有标签入口，`POST /api/tasks` 的请求体也没有初始标签字段；用户只能在任务创建成功后进入详情逐个补标签，既多一步操作，也可能出现「任务已创建、标签没加上」的半完成状态。日志创建已经支持在同一事务中写入初始标签，任务创建应复用同一套标签目录、选择与校验语义。

## What Changes

- 新建任务页增加「标签」区：读取现有已启用标签目录，支持多选、移除、提交中禁用和读取失败重试；只允许选择已有标签，不提供创建、改名、改色或删除标签定义的入口。
- `TaskCreateRequest` 增加可选 `initialTagIds`；缺省或空数组表示不选标签，重复标识按首次出现去重并保持顺序，非正整数、不存在或已停用的标签整体返回 `VALIDATION_FAILED`。
- 服务端在创建任务的同一事务内校验标签、保存任务并写入 `tag_target` 顺序关系；任一步失败整体回滚，不留下无标签的任务，也不要求客户端在创建成功后再调用标记接口。
- 创建请求携带选中标签，API 适配器只发送标识；创建成功后按服务端返回继续进入详情，失败保留表单与已选标签并显示字段错误。
- 重新导出 OpenAPI 并重新生成共享 Dart 客户端；后端、前端和接口契约测试覆盖原子性、顺序、权限、失败回滚和页面交互。
- 不修改周日历重叠实现与规格，不修改 Q1 标签颜色选择器缺陷，不新增数据库迁移。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `backend--task`: 创建任务接受初始标签并与任务原子写入。
- `backend--tag-target`: 任务创建请求的初始标签是普通标记写入的既有例外，仍只引用有效标签。
- `frontend--field-task-detail`: 新建任务表单提供已有标签选择，并随创建请求一次提交。

## Impact

- 服务端：`TaskCreateRequest`、`TaskService.create`、`TagRepository` 使用方式、OpenAPI 契约与任务接口测试。
- 客户端：`TaskDetailDraft`、`TaskDetailApiRepository.createTask`、`FieldTaskCreatePage`、共享初始标签选择组件、生成客户端与 Widget/API 测试。
- 数据：复用现有 `tag` 与 `tag_target` 表，不新增迁移、不改变标签定义权限。
- 不在范围内：一般编辑/重提的标签编辑、任务详情既有标记接口、周日历重叠、标签调色盘与 Q1 其他颜色缺陷。
