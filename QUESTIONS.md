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
| 人员工作区（redesign-admin-personnel-workspace） | 0 |
| 客户 App（feat/add-customer-b-app） | 1 |
| 员工合同 Web 右栏（add-employee-contract-b-web） | 0 |
| 合计 | 1 |

## feat/add-customer-b-app-1

分工 A 的生成客户端尚未随当前 dev 提供。B 先依据 A 的投影和权限合同建立可注入的仓储端口，页面及状态通过端口开发。生产适配等 A 提供生成客户端后接入，保留对缺失分组和分页元数据的区分。真实联调及验收继续保留在任务 5.1。

2026-11-30 更新：分工 A 已通过 PR #106 合入 dev。员工端已接入生成客户端，成功响应保留原始 JSON 的字段出现状态，避免将无权字段显示为已授权但未填写。
