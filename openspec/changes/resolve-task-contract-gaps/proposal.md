# Change: resolve task contract gaps

## Why

前端真实接口接入已确认两个后端合同缺口：人员与任务集合缺少服务端关键字/日期过滤；任务完整编辑需要把内容与关联人置于同一事务。公司十大任务不再需要独立配置：右上按用户确认自动读取本人有效关联、东八区今天或未来截止的最近十条，只读接口由 dev 的 `backend--task-user` `GET /api/tasks/assigned/upcoming-home` 提供。

## What Changes

- 任务列表增加可选关键字及闭区间日期交集过滤；用户列表增加可选关键字过滤。
- 一般编辑与驳回重提请求增加可选关联人集合，并保持旧请求兼容。
- 首页「公司十大任务」引用 `backend--task-user` 的 `GET /api/tasks/assigned/upcoming-home` 自动读取；不新增公司任务配置表或管理端手选配置接口，不恢复人工设置面板/适配器入口。

## Impact

- 本变更不再新增数据库迁移；V21 `task_home`/`task_home_slot` 已作为历史迁移存在，原样保留，不再作为首页公司十大任务的当前实现。
- OpenAPI 需要重新导出并刷新客户端；本变更不直接修改生成物或前端。
