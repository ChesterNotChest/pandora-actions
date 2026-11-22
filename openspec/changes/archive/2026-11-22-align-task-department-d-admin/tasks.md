# Tasks

## 1. 组织工作区与命令适配

- [x] 1.1 完成单值归属目录及认证命令适配，以 HTTP 测试验证 frontend--admin-organization / 组织页只读单值归属与命令写入 / 组织树由单值字段构建、负责人槽调用负责人命令、旧接口失败不回退。
- [x] 1.2 完成结构树、负责人槽、成员栈、用户池及确认和错误恢复，以 controller/widget 测试验证 frontend--admin-organization / 用户池拖拽分配 / 拖入部门与团队、拖回用户池、拖拽失败回滚、拖拽不扩大权限，以及 创始人管理员只读区 / 顶层不能被拖拽。
- [x] 1.3 完成独立管理员归档查询及只读树/任务详情，以 HTTP/widget 测试验证 frontend--admin-organization / 部门归档树 / 管理员查看归档部门、归档任务只读、非管理员不可见、归档读取不触发自动工作。

## 2. 人员生命周期与只读角色

- [x] 2.1 完成角色只读和仅资料字段写入，以表单及 HTTP 测试验证 frontend--admin-personnel / 人员页角色只读且无变更控件 / 管理员看到只读角色，以及 人员页归属只读且写入只走组织命令 / 人员表单无归属写字段。
- [x] 2.2 完成独立顶层身份展示、离职保护、复职及重复身份证提示，以 controller/widget/HTTP 测试验证 frontend--admin-personnel / 复职入口与重复身份证提示 / 离职人员复职、新增命中在岗身份证、新增命中离职身份证。
- [x] 2.3 完成单值归属详情及创建/复职后组织分配入口，以归属 controller/flow 测试验证 frontend--admin-personnel / 人员详情呈现单值部门与团队 / 展示单值部门与团队、空归属、归属读取失败，以及 人员页归属只读且写入只走组织命令 / 复职后回组织页分配。

## 3. 导航与审计回归

- [x] 3.1 验证 frontend--admin-shell / 管理端不提供任务管理入口、路由或页面 / 导航与页面不再提供任务管理、直接访问任务管理地址、管理员归档树只读查阅任务、非管理员不获得归档例外；执行计划中的 navigation/routes/widget 检查。
- [x] 3.2 支持迁移操作者快照展示，以审计 widget/adapter 测试验证既有 frontend--admin-operation-audit / 系统日志列表显示结果并提供安全详情 / 展开安全详情。
- [x] 3.3 按 test-plan 逐项核对真实断言和定位，执行相关回归、静态检查及官方 verify；维护 QUESTIONS.md 决策记录，记录外部 A/B/C 集成限制。

## Workflow follow-up

- 官方 sync 完成后维护三个能力的 Anvil 测试映射 sidecar，再归档 D change；保留其他分工的活动变更。
- 提交、推送 moyi-feat-fronted-admin，并向 dev 创建 PR，陈述验证与外部集成限制。
