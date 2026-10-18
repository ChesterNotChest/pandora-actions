# Tasks

既有主规格为验收依据，逐条记录 Requirement／Scenario 的实现、测试及真实外部依赖。本轮按 Q-96 完成前端代码、接收端口与不依赖 API 的逻辑／控件验证；实际 API 绑定、业务联调及需要真实登录态的最终镜像性能测量后置，不以 Mock 或假会话冒充通过。任务勾选表示本轮前端实现及适用验证完成，后置验证仍保留在 Q-96 与覆盖记录中。

## 1. frontend--admin-goal

- [x] 1.1 实现「页面提供展示配置与未结束池两个列区」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。
- [x] 1.2 实现「十大目标与目标池两栏等高对齐」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。
- [x] 1.3 实现「展示配置从进行中目标中显式选取并排序」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。
- [x] 1.4 实现「十大目标编辑采用拖动把手与圆形叉号」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。
- [x] 1.5 实现「目标的创建编辑与归档动作可验收」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。
- [x] 1.6 实现「归档目标页只读可达且与编辑分离」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal.md 记录证据及真实依赖。

## 2. frontend--admin-goal-archive

- [x] 2.1 实现「归档页只展示已归档目标」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal-archive.md 记录证据及真实依赖。
- [x] 2.2 实现「归档页只读且不提供恢复」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal-archive.md 记录证据及真实依赖。
- [x] 2.3 实现「归档查询权限与编辑权限分开」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-goal-archive.md 记录证据及真实依赖。

## 3. frontend--admin-home

- [x] 3.1 实现「管理端有首页并展示统计信息」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-home.md 记录证据及真实依赖。
- [x] 3.2 实现「首页各指标取自各自实体的真实计数」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-home.md 记录证据及真实依赖。
- [x] 3.3 实现「绿墙按业务日期聚合真实日志量」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-home.md 记录证据及真实依赖。
- [x] 3.4 实现「首页统计跨模块聚合且不建立统计表」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-home.md 记录证据及真实依赖。

## 4. frontend--admin-organization

- [x] 4.1 实现「组织架构以树形结构呈现」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-organization.md 记录证据及真实依赖。
- [x] 4.2 实现「组织树与当前节点操作采用清晰主从布局」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-organization.md 记录证据及真实依赖。

## 5. frontend--admin-personnel

- [x] 5.1 实现「人员增删仅限管理员」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-personnel.md 记录证据及真实依赖。
- [x] 5.2 实现「完整的人员生命周期」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-personnel.md 记录证据及真实依赖。
- [x] 5.3 实现「重置他人密码是独立授权动作」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-personnel.md 记录证据及真实依赖。
- [x] 5.4 实现「人员管理以列表形式呈现」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-personnel.md 记录证据及真实依赖。

## 6. frontend--admin-shell

- [x] 6.1 实现「管理端采用左侧导航加右侧工作区」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-shell.md 记录证据及真实依赖。
- [x] 6.2 实现「导航按业务闭环组织」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-shell.md 记录证据及真实依赖。
- [x] 6.3 实现「管理端导航提供目标管理入口」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-shell.md 记录证据及真实依赖。
- [x] 6.4 实现「管理端登录须具备职位准入资格」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-shell.md 记录证据及真实依赖。
- [x] 6.5 实现「管理端只读长文本可通过鼠标与键盘完整阅读」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-shell.md 记录证据及真实依赖。

## 7. frontend--admin-system

- [x] 7.1 实现「展示既有运行时信息」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-system.md 记录证据及真实依赖。
- [x] 7.2 实现「返回管理端首页」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-system.md 记录证据及真实依赖。

## 8. frontend--admin-task

- [x] 8.1 实现「管理端提供任务的完整增删改查」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-task.md 记录证据及真实依赖。
- [x] 8.2 实现「管理端设置公司十大任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--admin-task.md 记录证据及真实依赖。

## 9. frontend--client-entrypoints

- [x] 9.1 实现「双入口结构」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.2 实现「两套产物独立构建」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.3 实现「共享代码的边界」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.4 实现「共用界面元素的单一实现」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.5 实现「员工端登录表单下移并预留上方品牌区域」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.6 实现「管理端以发布构建加载当前页面所需资源」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.7 实现「管理端首屏静态资源传输具有明确预算」，通过对应 Scenario 的行为验证并在 coverage/frontend--client-entrypoints.md 记录证据及真实依赖。
- [x] 9.8 实现「浏览器加载验收区分冷暖缓存并记录真实可用时间」的验收工具与真实性判定，策略测试通过；真实已登录最终镜像测量随 Q-96 后置，coverage/frontend--client-entrypoints.md 如实保留未执行范围，不宣称已取得该测量结果。

## 10. frontend--design-language

- [x] 10.1 实现「页眉承载页面上下文且不设置刷新入口」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.2 实现「页眉图标动作具有可理解的说明与反馈」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.3 实现「可重新读取的数据页面统一支持下拉刷新」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.4 实现「下拉刷新与内容拖动具有明确边界」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.5 实现「刷新保留上下文与未保存编辑并如实呈现结果」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.6 实现「刷新复用加载协调并保持分页结果一致」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.7 实现「放不下的单行文本自动滚动并可手动拖动查看」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.8 实现「多行文本块以独立纵向滚动呈现且不截断」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.9 实现「堆叠超出的内容可纵向拖动查看」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.10 实现「两个拖动方向各有所指」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.11 实现「拖动手势在各处一致」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.12 实现「提示不得依赖颜色单独表意」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.13 实现「日期与星期的显示格式统一」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.14 实现「分页列表按视口可见需求加载」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。
- [x] 10.15 实现「任务的着色统一为低饱和半透明」，通过对应 Scenario 的行为验证并在 coverage/frontend--design-language.md 记录证据及真实依赖。

## 11. frontend--field-ai

- [x] 11.1 实现「呈现客观数据」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。
- [x] 11.2 实现「分析结果分为三个独立板块」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。
- [x] 11.3 实现「默认摘要并独立展开全文」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。
- [x] 11.4 实现「全文采用统一且可完整阅读的层级」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。
- [x] 11.5 实现「预览与排版不编造分析内容」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。
- [x] 11.6 实现「报告日期与生成失败如实呈现」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-ai.md 记录证据及真实依赖。

## 12. frontend--field-calendar

- [x] 12.1 实现「默认进入月视图」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.2 实现「视图呈现的内容为任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.3 实现「参考实现不构成要求」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.4 实现「月周日三级视图与逐级返回」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.5 实现「月格最多三个任务行并可进入所在周」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.6 实现「年月选择面板确认后生效」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.7 实现「周视图按周一开始」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.8 实现「日视图按日期筛选并覆盖该日完整任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.9 实现「月视图在加载与失败时保持整月平铺」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。
- [x] 12.10 实现「周视图任务条加高可读且不重叠者合行」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-calendar.md 记录证据及真实依赖。

## 13. frontend--field-home

- [x] 13.1 实现「主页四格固定标题与位置」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.2 实现「公司十大任务读取管理端设置」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.3 实现「个人关联任务展示前十条」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.4 实现「本人日志展示近十个自然日」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.5 实现「主页摘要允许详情阅读」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.6 实现「主页只读，点击任务进入完整详情」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.7 实现「首页严格保持四宫格」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。
- [x] 13.8 实现「四格分别呈现读取状态且不互相替代」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-home.md 记录证据及真实依赖。

## 14. frontend--field-journal

- [x] 14.1 实现「「日志」指个人日志而非运行日志」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。
- [x] 14.2 实现「每人每天一条」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。
- [x] 14.3 实现「日志记录当天工作与未来计划」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。
- [x] 14.4 实现「日志的新增与历史查询」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。
- [x] 14.5 实现「当天编辑与历史阅读分区」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。
- [x] 14.6 实现「可以关联任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-journal.md 记录证据及真实依赖。

## 15. frontend--field-navigation

- [x] 15.1 实现「员工端底部导航」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-navigation.md 记录证据及真实依赖。
- [x] 15.2 实现「无导航不可达的顶层页面」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-navigation.md 记录证据及真实依赖。
- [x] 15.3 实现「日志页与个人十大任务面互为两面，可翻转切换」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-navigation.md 记录证据及真实依赖。
- [x] 15.4 实现「未选中页不产生常驻加载态与无效请求」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-navigation.md 记录证据及真实依赖。

## 16. frontend--field-personal-top-tasks

- [x] 16.1 实现「日志入口另一面为个人十大任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.2 实现「从本人有效关联任务中选择」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.3 实现「名单最多十条」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.4 实现「名单与顺序持久保存」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.5 实现「展示顺序由本人指定」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.6 实现「编辑名单通过左侧把手拖动排序并以圆形叉号移出」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.7 实现「编辑模式以已选名单为主要区域」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.8 实现「任务选择列表展示本人全部有效关联且可查看的任务」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.9 实现「勾选选择结果经确认回写个人名单草稿」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.10 实现「拖动落点明确并跨可视范围自动滚动」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.11 实现「不足十条与空状态」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.12 实现「关联移除后不再展示」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.13 实现「已关闭任务不自动替换」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.14 实现「标题可进入既有详情页」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。
- [x] 16.15 实现「复用既有列表呈现」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-personal-top-tasks.md 记录证据及真实依赖。

## 17. frontend--field-profile

- [x] 17.1 实现「陈列个人信息」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.2 实现「修改个人信息」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.3 实现「提供修改本人密码入口」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.4 实现「页面底部提供红色退出登录按钮」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.5 实现「退出前确认」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.6 实现「退出后不能恢复原登录状态」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.7 实现「展示活跃度与工作量」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。
- [x] 17.8 实现「统计随数据变化」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-profile.md 记录证据及真实依赖。

## 18. frontend--field-task-detail

- [x] 18.1 实现「任务的可见属性」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-task-detail.md 记录证据及真实依赖。
- [x] 18.2 实现「详情如实呈现状态与状态型进度」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-task-detail.md 记录证据及真实依赖。
- [x] 18.3 实现「详情返回进入它的来源页面」，通过对应 Scenario 的行为验证并在 coverage/frontend--field-task-detail.md 记录证据及真实依赖。

## 19. 跨能力集成与交付

- [x] 19.1 全部18份规格由独立官方Flash DSH交付，核对所有权与逐Requirement/Scenario证据，不用单页冒烟代替全量。
- [x] 19.2 按用户决定将API层独立、暂缓具体绑定；逐页数据与操作接收器满足消费需求，纯逻辑及交互边界测试通过，无手写接口DTO、Mock服务、运行时假数据或演示登录。
- [x] 19.3 flutter analyze 与全部适用 flutter test 通过，格式检查与OpenSpec严格校验通过，失败已按根因修复。
- [x] 19.4 两端release构建通过并验证相互隔离、管理端/admins深链、同源资源、预压缩、缓存与16MiB冷加载预算。
- [x] 19.5 浏览器和移动形态验证两主题、文字缩放、小屏、登录、路由、长文本、拖动、刷新和草稿保留，保存可复现证据。
- [x] 19.6 检查QUESTIONS.md与实现假设一致，正式代码中无占位、假成功、缺失动作或未验证的完成声明。

## 20. 同步 dev 后的审查修正

- [x] 20.1 rebase 最新 dev，核对前端提交与后端变更保留，清退未决问题编号重用及空契约的过期描述。
- [x] 20.2 按当前代码核对前端审查意见，修正 release 网络权限、生成器注释与格式门禁，并验证门禁使用所选 Flutter 自带 Dart。
- [x] 20.3 完成前后端适用回归、双入口构建和契约一致性检查，更新 PR 及实际验证记录；后端 API 检查只读，页面仍不绑定 API 或 Mock。

## 21. 对齐 dev 并接通真实业务 API（2026-10-18）

首轮按 Q-96 暂缓 API 接入的边界在本轮由用户明确恢复；前述已勾选任务保留原验收范围，本轮完成情况由以下任务单独记录。

- [x] 21.1 合并最新 dev，保留双方代码和未决问题，解决 feat-frontend 到 dev 的冲突。
- [x] 21.2 接入共享请求层与真实认证链路，统一凭据、错误和会话失效处理。
- [x] 21.3 接通员工端各页面现有后端能力，验证读写、分页、权限、草稿和详情跳转，不接生产 Mock。
- [x] 21.4 接通管理端组织、人员、目标、任务和统计接口，逐项记录真实缺失的后端能力。
- [x] 21.5 完成适用测试、真实服务组合联调、契约导出和生成物零漂移、双入口分析及发布构建。
- [x] 21.6 更新覆盖与验收记录、清退已解决的 API 后置问题，分批提交并推送 feat-frontend，验证 PR 合并状态与 CI。

## Workflow follow-up

- 按仓库格式提交实际完成且已验证的变更。
- 按最新目标分批提交，保留变更及任务记录供后续审查。


## 22. 实际界面校正（2026-10-18）

- [x] 22.1 对照 ActualOutcome 与日历 arrangement-goal-svg 修正月、周、日视图布局，验证窄屏、跨日任务与长文本。
- [x] 22.2 调整日志当天编辑区、引用与操作的空间组织，验证首屏比例、小屏、键盘和放大字体下不裁切。
- [x] 22.3 校正首页四宫格及管理端已复现的拥挤布局，保留业务结构、权限、数据与等高约束。
- [x] 22.4 正常空结果移除可见重试按钮，保留刷新与辅助技术等价操作、业务创建入口以及读取失败的重试。
- [x] 22.5 给开发测试库 ChesterNotChest 幂等补充合法关联的业务验收数据，记录创建范围、查询证据与撤销方式，不伪造 AI 结果。
- [x] 22.6 用实际生产组件渲染截图复核，完成适用测试、静态分析及两端发布构建，更新验收记录。

## 23. 按用户确认的 SVG 基线修正日志、视图和页眉（2026-10-18）

第 22 组记录的是上一轮完成的代码与验证；用户复核后指出仍有实质布局偏差，不能以其测试、构建通过代表本组视觉验收。用户确认的 SVG 及后续补充、当前主规格共同约束本组，验收由主代理完成。

- [x] 23.1 冻结用户确认的六张 SVG，纳入月周仅名称、日志单正文、引用胶囊 Tag 和保留页眉的规格修正，并核对日志开发库现有表结构。
- [x] 23.2 日志领域、草稿、正文编辑、只读全文和存储编码统一为单正文，无损兼容旧工作/计划内容及引用，不改后端表结构或历史记录。
- [x] 23.3 实现独立引用选择流程、跨分页勾选与已选胶囊 Tag、固定确认和取消不改草稿，验证长名称、小屏、键盘与引用较多时的可达性。
- [x] 23.4 恢复员工业务页面的正常页眉区域，保留必要上下文与返回，去掉压成数像素的空页眉实现，不增加栏目标题、刷新和占位动作。
- [x] 23.5 按确认基线及最新补充校正月视图跨天连接、周视图向下分行且互不遮挡、日视图信息层级，月周条内不再展示状态文字。
- [x] 23.6 主代理亲自对照冻结 SVG 审查实际生产组件渲染，验证交互、回归、静态分析与发布构建，记录差异与证据后按仓库格式提交。
- [x] 23.7 由独立 DSH 探索首页四宫格与画风方案，允许再一层子代理协助，产出可审阅 SVG 并由主代理复核窄屏与文字层级。
- [x] 23.8 将日志双面切换固定在页眉，个人十大任务添加入口改为列表末尾虚线加号条，重排任务名及次级信息并移除无意义序号标签；验证草稿、拖动、详情返回与窄屏可达。
- [x] 23.9 移除常驻只读徽标，保留真实只读权限、必要说明与辅助技术信息，并核对本人资料及归档页面。

## 24. Web 复核修正与开发容器部署（2026-10-18）

- [x] 24.1 复核管理端实际生产组件在窄桌面、常规桌面及放大字体下的拥挤与长文本问题，完成必要布局修正和行为回归。
- [x] 24.2 主代理亲自审阅实际 Web 截图，完成适用前端门禁及管理端 release 构建；打包与当前后端同源的可回滚发布产物。
- [x] 24.3 核对并修正阻塞现有 CI 的 MySQL 测试夹具隔离问题，保留门禁与原有断言，不修改业务唯一键或跳过测试。
- [x] 24.4 通过 PR 合入 dev，跟踪必要状态检查和 Jenkins 开发环境部署；核对应用健康、实际静态资源哈希、压缩响应、登录和深链，保留原发布和回退方式，记录部署结果。
- [x] 24.5 修复首页格内列表回滚误触发整页下拉的问题，新增旧实现失败、修正后通过的交互回归；清理原验收 seed 的任务/目标名称，不增加字段或后端变更。

## 25. 首页分区信息密度与内容可见性（2026-10-18）

- [x] 25.1 首页两处任务分区移除全部可见状态标签，保留名称、日期、状态配色与辅助技术语义；保留两行两列的内容组织，去除重复外框与内边距，以细分隔线区分区域，按内容自然排布而不预留空状态行；优化标题换行与日志摘要密度，同步规格并验证窄屏、放大字体、点击及各区独立滚动。
- [x] 25.3 首页取消完整页眉，顶部保留约半个原页眉加原内边距的紧凑空白区，新建入口改为右侧小圆按钮；保留安全区、至少 48px 点击范围、刷新及生命周期，其他页面保持标准页眉。
- [ ] 25.2 主代理审阅生产组件实际截图，完成适用验证、员工端新版 APK 构建与分发，并将本次修正纳入 dev 发布。

## 26. 首页数据与组织成员闭环（2026-10-18）

- [x] 26.1 按 `align-home-dashboard-content` 实现本人即将到期任务查询、今天日志、个人十大任务标题与错误配置清退，完成专项验证及主规格同步。
- [x] 26.2 按 `complete-admin-membership-flow` 补齐部门/团队成员入口、真实部门候选与人员详情往返，保留权限边界并完成真实路由及竞态回归。
- [ ] 26.3 完成全量前端与隔离 MySQL 门禁，跟踪 dev 发布并验证真实 API、资源和新版 APK。
