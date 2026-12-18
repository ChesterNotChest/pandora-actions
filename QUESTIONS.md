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
| 客户 App（feat/add-customer-b-app） | 0 |
| 员工合同 Web 右栏（add-employee-contract-b-web） | 0 |
| 客户对接、导入与后台通知计划（plan/customer-liaison-import-and-notifications） | 0 |
| 客户导入 Web 与对接审核（plan/customer-import-web-and-liaison-review） | 0 |
| 合同到期管理员提醒（plan/customer-contract-enhancements） | 2 |
| 合同识别与薪资（plan/customer-contract-enhancements） | 1 |
| 合计 | 3 |

## 待用户确认

### feat-better-for-eyes-11：合同到期定时提醒的候选合同筛选范围（待确认）

- 选项 A：仅筛选在职员工且未停用的固定合同。
- 选项 B：筛选所有未停用固定合同。
- 选项 C：筛选当前且未续签的合同。
- 状态：待用户回复。`trigger-contract-expiry-admin-reminders` 的 `design.md` 标明待决；本轮不擅自选定，也不实现对应筛选分支。

### feat-better-for-eyes-12：短信与邮件双渠道的处理方式（待确认）

- 选项 A：双渠道各自处理。
- 选项 B：手机号优先。
- 状态：待用户回复。`trigger-contract-expiry-admin-reminders` 的 `design.md` 标明待决；本轮不擅自选定，也不实现对应编排分支。


### feat-better-for-eyes-14：合同 OCR 服务与费用（待确认）

- 选项 A：阿里云 OCR 逐页提取，再复用现有语言模型；产生 OCR 调用费用，ECS 角色增加相应 OCR 权限。
- 选项 B：用户指定其他 OCR 服务。
- 状态：待用户回复。具体 SDK 与部署配置随选定的服务确定。
