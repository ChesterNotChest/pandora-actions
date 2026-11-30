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
| 任务 C 组织事实归属与依赖接线（moyi-phase-one-C） | 0 |
| 分工A 身份归位（refactor-service-a-identity） | 0 |
| 人员工作区（redesign-admin-personnel-workspace） | 2 |
| 合计 | 2 |

## redesign-admin-personnel-workspace-1：组织条件与 ALL 状态的交集

- 歧义：人员表要求 `status=ALL` 同查两种状态；组织成员/候选池既有契约只读取有效在职事实，且本 change 要求无新参保持旧行为。
- 采用：旧组织请求继续经原组织列表重载；新表头条件与组织条件组合时仍强制 ENABLED，再与列条件取交集。ALL 不扩展历史成员资格。
- 范围：仅恢复本 change 的组织过滤兼容性，不调整权限、人事写命令、数据库结构或服务启动配置。

## redesign-admin-personnel-workspace-2：用户追加的工作区准备边界

- 来源：用户本轮明确追加“正在准备工作区”期间左侧栏目也不要展示。
- 采用：复用同一准备状态控制整个外壳。失败、重试未完成以及未知深链均未达到 ready，继续隐藏栏目；重试入口保留。
- 范围：仅管理端展示门控，已补入本 change 的 frontend--admin-shell delta、设计、任务及映射；不调整准备队列、字体文件、后端或部署启动配置。
