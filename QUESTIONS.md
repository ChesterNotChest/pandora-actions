# QUESTIONS

| 分类 | 数量 |
|---|---:|
| 全天任务（feat-work-all-day） | 0 |
| 删除与翻月（feat-u-shall-not-DELETE） | 0 |
| 实现决策（feat-better-for-eyes-6） | 0 |
| 关闭审核（task-close-review） | 0 |
| App 截图归档（feat-app-fronted） | 0 |
| 头像入口（feat-better-for-eyes-7） | 0 |
| 旧测试映射（fix-upload） | 0 |
| 通知归档（feat-announcement-system-backend） | 0 |
| 任务列表字段与筛选（feat-task-list-apperence） | 0 |
| 每日事项（feat-personal-plans-matter-backend） | 0 |
| 首页每日事项（feat-personal-plans-matter-frontend） | 0 |
| 资料与个人置顶（feat-better-for-eyes-8 至 10） | 0 |
| 管理端组织与人员（moyi-feat-fronted-admin） | 0 |
| 分工A 身份归位（refactor-service-a-identity） | 1 |
| 合计 | 1 |

## feat-refactor-service-a-identity-1：UserOperations 的人事依赖尚未切换为 B 的权威端口（2026-11-26）

- 背景：design.md §3 要求 `UserOperations` 原 `OrganizationPersonnelService` 依赖改为 B 的 `UserDepartmentModule.OrganizationPersonnelOperations`；B 分工（refactor-service-b-organization）尚未实施，该类型不存在。
- 本分支处置：机械搬迁保留 `OrganizationPersonnelService` 依赖与全部行为（业务保持原样）；不自行实现 B 的组织人事算法，不提前造端口。
- 待办：B 落地后由 B 或后续集成批次把 `UserOperations` 构造器依赖切换为权威端口并删除本条；切换属机械接线，不改变通知/任务/组织行为。
- 影响面：仅构造器注入类型；门面、事务属性与公开 API 不变。
