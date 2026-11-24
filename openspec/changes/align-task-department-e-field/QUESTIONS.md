# QUESTIONS

本文件记录实现过程中遇到的决策性两难与跨分工依赖。问题编号：`分支名-序号`。

## feat/task-department-e-field-1

**后端任务契约尚未提供 E 需要的字段。**

截至 `dev@7a4f3459`：

- `TaskDetailResponse` / `TaskSummaryResponse` 没有 `departmentId`、`departmentName`、`responsibleUserId`、`archived`；
- `TaskCreateRequest` 没有 `departmentId`；
- `GET /api/tasks` 没有 `creatorId`、`responsibleUserId`、归档过滤参数。

E 的四个 spec 都要求消费这些字段。我的处理：前端模型与适配层先按规格定义字段与透传参数，响应缺字段时按 `null` 渲染/不启用筛选项，测试用 fake repository 固定行为；后端契约落地后不需要再改 UI。
请确认：这些字段的最终命名与可空性由 B/C 的 change 决定，E 不做兼容性妥协（例如不再用 `creatorId` 冒充负责人）。

## feat/task-department-e-field-2

**创建任务的部门选择数据源未定。**

`frontend--field-task-detail` 要求创始人/管理员创建时必须显式选择部门，部门老总/团队长按本人负责组织预置。前端需要一份"可选部门列表"：

- 是复用 `GET /api/departments` 的管理端分页接口，还是 B 在任务契约里提供 `availableDepartmentIds`？
- 部门老总/团队长预置时，是否允许改选？

我暂时按「部门列表由现有部门读取接口提供、老总/团队长预置且只读」实现，并把预置逻辑放在表单控制器里，便于后续替换数据源。

## feat/task-department-e-field-3

**归档任务的读取入口归属未定。**

规格要求「归档任务禁止编辑，repo 层面不与一般情况共用 getter；归档专用 getter 只允许管理员调用」。这属于 B（任务权限/仓储）与 D（管理端归档区）的范围。E 只做两件事：

- 普通任务详情/总览不渲染归档任务（按列表返回为准）；
- 完成态任务详情只读、无独立删除入口。

请确认 D 负责的归档区页面是否需要 E 提供共享组件；若需要，请给接口形状。

## feat/task-department-e-field-4

**通知收件集合刷新时机未定。**

`frontend--field-notification` 要求「旧审核人移出、刷新不重置已读」。前端只消费服务端返回的当前有效集合，但需要确认：

- 顺延/权限变化后，前端是等用户手动刷新，还是跟随任务/通知页的既有刷新（下拉、返回）即可？
- 是否需要前端轮询？（既有通知页没有轮询，我按不新增轮询实现。）
