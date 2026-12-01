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
| 人员工作区（redesign-admin-personnel-workspace） | 4 |
| 客户 App（feat/add-customer-b-app） | 1 |
| 合计 | 5 |

## redesign-admin-personnel-workspace-1：组织条件与 ALL 状态的交集

- 歧义：人员表要求 `status=ALL` 同查两种状态；组织成员/候选池既有契约只读取有效在职事实，且本 change 要求无新参保持旧行为。
- 采用：旧组织请求继续经原组织列表重载；新表头条件与组织条件组合时仍强制 ENABLED，再与列条件取交集。ALL 不扩展历史成员资格。
- 范围：仅恢复本 change 的组织过滤兼容性，不调整权限、人事写命令、数据库结构或服务启动配置。

## redesign-admin-personnel-workspace-2：用户追加的工作区准备边界

- 来源：用户本轮明确追加“正在准备工作区”期间左侧栏目也不要展示。
- 采用：复用同一准备状态控制整个外壳。失败、重试未完成以及未知深链均未达到 ready，继续隐藏栏目；重试入口保留。
- 范围：仅管理端展示门控，已补入本 change 的 frontend--admin-shell delta、设计、任务及映射；不调整准备队列、字体文件、后端或部署启动配置。

## redesign-admin-personnel-workspace-3：单行日志筛选的窄屏与放大字号

- 来源：用户要求所有筛选条件、重置及筛选按钮同一行且降低高度。
- 采用：普通桌面紧凑单行；窄屏保留单行，通过局部横向滚动访问全部条件和按钮。放大字体时同步增长控件高度，错误信息在行下展示，不裁切日期或校验提示。
- 范围：用户本轮四页视觉调整和全站管理标题区域；不增加后端能力，不更改字体文件。先交用户本机审核；用户后续已明确授权提交、推送并更新 PR #110。

## redesign-admin-personnel-workspace-4：日志单屏分页与详情

- 来源：用户要求每页恰好适应首屏，禁止日志条目滚动翻页与按钮翻页同时存在，且首次打开可见操作统计标题。
- 采用：每页条数自动适配窗口，原20/50/100下拉替换为实际条数提示；记录区只按钮分页，页面向下滚动仅进入独立统计卡。详情单独对话框可滚动，避免展开改变记录区高度。窄屏表格横向滚动以保留所有列。
- 范围：仅用户本轮明确的前端布局、现有动作映射、分页与测试；不修改后端、字体资源、权限或数据库；用户后续已明确授权提交、推送当前版本。

## feat/add-customer-b-app-1

分工 A 的生成客户端尚未随当前 dev 提供。B 先依据 A 的投影和权限合同建立可注入的仓储端口，页面及状态通过端口开发。生产适配等 A 提供生成客户端后接入，保留对缺失分组和分页元数据的区分。真实联调及验收继续保留在任务 5.1。

2026-11-30 更新：分工 A 已通过 PR #106 合入 dev。员工端已接入生成客户端，成功响应保留原始 JSON 的字段出现状态，避免将无权字段显示为已授权但未填写。
