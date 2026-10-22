# 视图只看本人参与且已通过的任务，日志页提供下级日志入口

## Why

视图页当前读取 `GET /api/tasks` 时不传状态、也不区分「我创建」与「我被关联」，于是自己创建的任务、待审核与已驳回的任务都会出现在月/周/日视图里，与「视图只看我参与且已审核通过的任务」的业务口径不符。

日志模块的查看权限在权限矩阵里已是「自己及下属」（`hie`），后端也按该范围过滤，但客户端没有任何入口让上级真的去看下级日志：页眉只有日期与「日志 / 个人十大任务」切换，日志接口只接受本人的 `creatorId`。

## What Changes

- 视图页读取任务时固定排除「审核中」与「已驳回」，并只保留我是有效关联人、且不是创建者的任务；过滤落在 `GET /api/tasks`，由服务端在权限、逻辑删除、状态、关键词与日期交集之上 AND。
- `GET /api/tasks` 增加可选 `associatedOnly`，语义是「我是有效关联人且不是创建者」；不传时保持既有并集行为，避免影响其它读取方。
- 日志页页眉增加「查看下级日志」按钮，进入独立的只读列表子视图：按业务日期倒序列出下级日志（姓名、职位、日期与正文摘要），点条目进入既有只读全文。
- 新增 `GET /api/journals/subordinates`：在日志 `jrnl` 查看准则范围内返回**下级**（不含本人）的日志分页，默认最近十个业务日；不新增权限准则，权限实体保持「自己及下属」。
- 月视图补充跨天、跨月、跨年、闰年 2 月、4 周月与「跨天条 + 每日三条上限」的测试用例；只加测试，不改渲染行为。

## Impact

- 主规格：`backend--task`、`backend--journal`、`frontend--field-calendar`、`frontend--field-journal`。
- 后端：`TaskController` / `TaskService` / `TaskRepository`（查询参数与 JPQL）、`JournalController` / `JournalReader` / `JournalRepository`（新端点）。
- 契约：`pandora_server/openapi.json` 与 `pandora_actions/openapi/openapi.json`、生成的 Dart 客户端。
- 前端：视图页读取参数、日志页页眉动作、新增下级日志列表子视图与路由。
- 不新增权限准则、不新增数据库表或迁移、不引入第三方依赖。
