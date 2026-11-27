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
| 任务 C 组织事实归属与依赖接线（moyi-phase-one-C） | 2 |
| 分工A 身份归位（refactor-service-a-identity） | 1 |
| 合计 | 3 |

## moyi-phase-one-C-1：任务组织 JDBC 事实的最终归属

任务 2.3 要求“将任务组织 JDBC 事实按表进仓储”，而已审核的 design.md 第 1 表要求将 TaskOrganizationJdbcAdapter 整文件搬至 TaskRepository 包并保持原查询。前者可能要求拆到用户、部门和团队仓储，后者要求整文件保留。当前按已审核的逐文件设计整文件迁移，不复制 A/B 的仓储实现；待分工负责人明确最终归属并按 Anvil 规则复审后再调整。

## moyi-phase-one-C-2：持久化上下文仓储的测试构造

B 的设计确定了 `PersistenceContextRepository` 的包名与 `clear()`、`flush()` 等方法，但未指定构造器。C 的生产代码通过 Spring 注入；直接构造的测试暂假设其构造器接受 `EntityManager`，以保持真实持久化上下文操作。B 交付后需按实际构造或 Bean 接线核对，不能以空实现替代事务验证。

## feat-refactor-service-a-identity-1：UserOperations 的人事依赖尚未切换为 B 的权威端口（2026-11-26）

- 背景：design.md §3 要求 `UserOperations` 原 `OrganizationPersonnelService` 依赖改为 B 的 `UserDepartmentModule.OrganizationPersonnelOperations`；B 分工（refactor-service-b-organization）尚未实施，该类型不存在。
- 本分支处置：机械搬迁保留 `OrganizationPersonnelService` 依赖与全部行为（业务保持原样）；不自行实现 B 的组织人事算法，不提前造端口。
- 待办：B 落地后由 B 或后续集成批次把 `UserOperations` 构造器依赖切换为权威端口并删除本条；切换属机械接线，不改变通知/任务/组织行为。
- 影响面：仅构造器注入类型；门面、事务属性与公开 API 不变。
