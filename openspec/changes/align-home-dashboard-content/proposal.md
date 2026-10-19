# Proposal

## Why

员工端首页是每天打开应用后的第一屏，但当前四个独立大圆角卡片、完整页眉与可见状态文字一起挤占内容，任务标题和日志只能靠单行滚动，四区在窄屏上也不够“同时可见、可直接读完”。同时，右上「公司十大任务」被做成了管理员手动选择、排序和逐条显示开关的独立配置，但原始需求截图表达的是用户自己设计的首页展示逻辑，管理员手选公司任务是后续误引；该配置既没有真实的服务端读写契约，也不符合最新要求“按当前用户关联、有查看权、今天或未来截止的任务自动取前十条”。右下仍按近十日日志展示，无法区分“今天正常未写”和“数据缺失/读取失败”。这些偏差需要在同一轮首页内容与数据口径调整中收敛，并把这套设计完整写入一个新的 OpenSpec change。

## What Changes

- 首页四区改为**统一内容面 + 细十字分隔**，去掉四个独立外框与重复卡片间距；保持两行两列、四个内容区同时可见。区标题使用现有 body 档（16 / 600），正常一行、窄屏最多两行。
- 首页任务区**不显示任何可见状态文字**（待审核、已驳回、进行中、已关闭一视同仁）；任务行底色、颜色角色、完整读屏状态与详情页真实状态保留。任务标题最多两行、日志正文 2–3 行、目标原文完整换行；日期使用既有 `YYYY.MM.DD 周X` 与次要文字色。
- 首页取消完整页眉；顶部安全区之后仅保留约 24 逻辑 px 的紧凑操作区（为原 48px 留白的一半）。仅当外壳提供 `openTaskCreate` 时，在右侧显示约 24px 可视直径的圆形加号（命中区至少 48px），可视圆不覆盖四区内容；无动作时保留同高留白。其他页面页眉与下拉刷新、安全区、可见性、生命周期不变。
- 日志主页面把当天日期从正文移入实际 `PageHeader`，与固定的「日志 / 个人十大任务」切换动作同排并置；日期跟随编辑器业务日锚点，跨日未载入今天时保持上一业务日，载入后随编辑器更新；窄屏/放大字号不溢出、不重复日期，返回刷新与草稿合同不变。
- 右上「公司十大任务」不再读取管理员手选配置，改为**自动查询当前用户有效关联且有查看权、截止日期为东八区今天或未来**的任务：先过滤、再按截止时间升序并以任务 id 稳定兜底排序，排序后取前十条；所有任务状态均可出现，无关联、已删除任务、失效关联、无查看权均排除。新增只读端点 `GET /api/tasks/assigned/upcoming-home`；原 `GET /api/tasks/assigned/home`（左下自动前十条）保持不变。
- 右下改为**今天的日志摘要**：今天已写则展示该条摘要并可进入只读全文；今天正常未写则显示友善提醒与真实「写日志」入口，不把未写当成数据缺失或失败，不取旧日志补位，不提供空态重试。真正读取失败仍保留失败说明与重试。
- 左下可见标题由「与自己有关联的任务」改为「个人十大任务」；数据、自动前十条口径与排序不变，不替换为管理员手选名单，也不等同于个人十大任务的本人编辑名单。
- 管理端**退役公司十大任务独立配置**：移除编辑、保存、预览与入口，清理已无调用的配置模型、控制器、候选查询与适配器分支；保留任务正常增删改查、筛选、状态与权限，保留公司十大目标编辑和个人十大任务编辑。
- 新增本 change 的 proposal / design / specs deltas / tasks / verification；`frontend--field-home`、`frontend--admin-task`、`backend--task-user`、`frontend--design-language`、`standard--frontend-visual-style` 均给出与本轮设计一致的 Requirement 变更。`backend--journal` 复用现有按创建人及日期区间查询，不伪造新增能力，因此不产生 delta。主规格由对应 owner 同步写入，本 change 只读现有 main specs。

## Capabilities

### New Capabilities

（无。本轮是既有首页、管理端任务、任务—用户关系与两端视觉规范的联合修正，不新增 capability。）

### Modified Capabilities

- `frontend--field-home`: 四区视觉密度、顶部紧凑操作区、右上自动即将到期任务、右下今天日志、左下标题与状态/换行呈现。
- `frontend--field-journal`: 当天日期移入实际页眉，与固定双面切换并置；日期跟随编辑器业务日，保留返回刷新与草稿合同。
- `frontend--admin-task`: 删除管理员公司十大任务独立配置 Requirement；保留任务 CRUD 并明确不再提供该配置入口。
- `backend--task-user`: 新增主页即将到期关联任务的只读查询口径与 `GET /api/tasks/assigned/upcoming-home`。
- `frontend--design-language`: 首页紧凑顶部与自然换行局部例外，其余页面的页眉与单行文本规则不变。
- `standard--frontend-visual-style`: 首页统一内容面、细十字、紧凑新建按钮及任务状态无可见文字视觉例外。

## Impact

- 员工端：`pandora_actions/lib/field/features/home/**`、`lib/field/pages/field_home_page.dart`、`lib/field/pages/field_journal_page.dart`、`lib/field/features/journal/ui/journal_date_bar.dart` 与首页/日志相关测试；导航动作复用既有 `FieldPageActions`，不新增路由。
- 管理端：`pandora_actions/lib/admin/pages/admin_task_page.dart`、`lib/admin/features/task/**` 中公司十大任务配置相关文件与分支，`lib/admin/shell/admin_nav.dart` 说明文字；任务 CRUD、筛选、状态、权限与目标/个人名单编辑不动。
- 后端：`pandora_server` 的任务—用户查询控制器/服务/仓储增加只读查询与端点；复用现有任务状态、关联、查看权限与业务日期能力，**不新增数据表、不新增任务字段、不改写状态机**。
- 契约与客户端：新端点需要由负责契约/生成客户端的流程导出；本轮代理不手写生成客户端文件，不新增管理员配置表或配置 API。
- 兼容性：旧 `/api/tasks/assigned/home` 保留；个人十大任务编辑名单、公司十大目标配置和任务 CRUD 不受影响。管理端独立配置原本没有服务端持久化，删除 UI 不需要业务数据迁移。
- 验证与交付目标：OpenSpec strict validate、管理端任务专项测试、格式与静态分析由本轮完成；真实 API 联调、APK 与 dev/生产验收是整体交付目标，由主代理/对应 owner 在授权流程中继续，本轮代理不执行 commit/push/部署/Jenkins/DB 写入。
