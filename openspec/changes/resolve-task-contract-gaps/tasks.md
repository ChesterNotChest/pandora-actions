# Tasks

## 历史实施与退役

- [x] （历史已实施；后按 Q-107/dev 定案退役）新增 V21 公司十大任务配置根与固定槽位。
- [x] （历史已实施；后退役）新增公司十大任务管理读取、主页读取与版本化写入服务端接口。
- [x] （历史已实施；后退役）任务逻辑删除同步紧凑移除公司配置。
- [x] 按 Q-107/dev 定案退役管理端公司十大任务手选配置：活动需求不再要求配置表/管理接口，适配器不恢复人工配置入口。
- [x] 首页右上改引用 `backend--task-user` 的 `GET /api/tasks/assigned/upcoming-home`；V21 历史迁移原样保留，不删除、不作为当前功能。
- [x] 从本变更 delta 删除公司十大任务独立配置 Requirement 及场景，保留排序/过滤与原子编辑 Requirement。

## 合同实现

- [x] 用户列表增加可选 keyword，保持旧调用兼容。
- [x] 任务列表增加可选 keyword/rangeStart/rangeEnd，过滤、权限、分页总数同源。
- [x] TaskEditRequest 增加可选 assigneeUserIds，一般编辑与重提同事务更新。
- [x] 运行后端单元测试与 MySQL 组合测试。
- [x] 重新导出 OpenAPI 契约并刷新生成客户端（2026-10-20，真实 SpringDoc 导出，两次生成零漂移）。
