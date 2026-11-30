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
| 员工合同 Web 右栏（add-employee-contract-b-web） | 2 |
| 合计 | 2 |

## add-employee-contract-b-web-1：生产 PDF 文件选择器机制

`EmployeeContractPane.onPickPdf` 需要一个桌面端系统文件选择回调，但仓库当前未安装 `file_picker` 等选型依赖，需求文档也未指定具体插件。当前生产入口不传该回调（选择按钮无操作），控制器与前置校验路径已就绪并可用测试直连验证；待明确插件选型（涉及桌面平台依赖与打包体积）后，在页面装配处注入回调即可，不改控制器与窗格。

## add-employee-contract-b-web-2：合同窗格暂挂在详情弹窗内的原位切换

design.md 假设依赖 `redesign-admin-personnel-workspace` 提供的员工双栏右栏，但该分支尚未合入 dev，当前人员详情仍是单栏弹窗。本分支按任务 1.2「在员工详情顶部接管理合同和返回资料」以乐观接缝实现：管理员在详情弹窗 actions 看到「劳动合同」入口，点开原位切换为合同窗格（宽 720），「返回资料」切回；窗格与控制器不感知宿主形态。双栏工作区合入后，只需把 `EmployeeContractPane` 从弹窗移到右栏插槽，控制器装配与任务 1.1 的依赖注入保持不变。

