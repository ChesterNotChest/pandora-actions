# OpenSpec 规格目录

当前主规格共 79 份，分为 25 份后端业务规格、31 份前端页面规格、20 份公共标准和 3 份流程规格。命名规则见 [procedure--spec-naming](specs/procedure--spec-naming/spec.md)。后端 backend-- 按业务表或独立业务能力划分，standard-- 定义跨模块技术约束；前端按页面和共享交互能力划分。

登录、密码、会话及失败防护统一归 [用户模块](specs/backend--user/spec.md)；职位权限与管理端登录规则归 [权限模块](specs/backend--role-permission/spec.md)；日志保存与报告失败的衔接由 [日志模块](specs/backend--journal/spec.md) 定义，[报告模块](specs/backend--ai-report/spec.md) 引用。Web 托管、缓存与版本更新约束见 [管理端 Web 托管](specs/standard--backend-admin-web-hosting/spec.md)，前端首屏预算见 [客户端入口](specs/frontend--client-entrypoints/spec.md)。员工端字形视觉约束见 [前端视觉标准](specs/standard--frontend-visual-style/spec.md)，具体员工端和管理端交互由相应页面主规格定义。

已完成实现、在主规格同步后归档的 changes 与未实施归档记录均保留原始提案、任务和审查材料。归档状态、核验依据及未决范围见 [change 归档索引](changes/README.md)；主规格与其 test-plan 侧车反映当前确认的行为和测试定位，不更改历史 change 中的任务勾选状态。历史规则以对应 change 原文作为历史记录，当前合同以本目录主规格为准。

| 规格 | 用途 |
|---|---|
| [backend--admin-audit-log](specs/backend--admin-audit-log/spec.md) | 定义系统内已认证业务写操作的技术审计，覆盖成功与可识别的失败，保存安全的操作前后快照与结果；成功审计与业务同事务，失败在原业务回滚后用独立事务追加。审计只追加，不保存密码、token、证件、电话、原始请求/响应、堆栈或长正文，也不是运维 stdout 或通用监控。 |
| [backend--ai-report](specs/backend--ai-report/spec.md) | 定义 AI 分析报告这一张实体表的标识、内容与持有者，以用户和日期确定报告唯一粒度，并规定生成画像与建议所需的输入。报告内容是一次完整 JSON，键固定为 `portrait`（个人画像）、`recentAdvice`（近期建议）、`careerAdvice`（职业规划建议）三个非空字符串字段，按要点组织且有长度上界；报告只依据该用户已保存的逐日日志原文与其个人上下文生成，生成主体是系统，模型失败不写入、不用旧报告顶替。本模块承载报告生成的触发、前置合同、模型输出合同与失败约束；日志原文保存和页面呈现由相应模块负责。 |
| [backend--comment](specs/backend--comment/spec.md) | 定义任务与个人日志共用的评论实体及其外部合同，包括目标类型、正文、作者、分页、发表及所有评论不可删除的规则。评论的可见范围继承目标资源，独立于原文、任务状态与报告生成，不扩展目标的业务权限。 |
| [backend--customer](specs/backend--customer/spec.md) | 定义客户基础资料及企业或个人类型，个人客户接口由创始人全量维护，其他人员按显式关联浏览。管理员仅在客户导入预览和提交时获得专用准入；所有受限字段由服务端在返回前裁剪，不借用组织树或任务审核资格扩大授权。 |
| [backend--customer-import](specs/backend--customer-import/spec.md) | 定义管理端 Web 的管理员客户 Excel 导入的只读预览、同名客户判新、整行创建/更新/跳过和原子提交；只处理客户一行字段，不引入会员、绑定、订单、批次或导入任务。 |
| [backend--customer-liaison](specs/backend--customer-liaison/spec.md) | 客户对接记录以最小事实保存客户、书写人、对接时间和正文，支持具有客户查看权的人员新增，并通过分页接口供客户详情按时间回看；不引入修改、删除、附件或通知字段。书写人姓名只是读取时对当前用户事实的投影，不是对接记录的作者姓名快照列。 |
| [backend--customer-task](specs/backend--customer-task/spec.md) | 客户任务关系独立于任务内容审核保存，仅为已有任务和客户提供明确连接；绑定与解绑必须同时具备任务维护资格和本人的客户授权，查看也必须满足各资源当前权限的交集。 |
| [backend--customer-user](specs/backend--customer-user/spec.md) | 客户用户关系是普通人员查看客户的唯一自身关联来源，原联系方式、地址、备注、会员权益四组及新增活动参与次数、未中奖次数两项布尔权限决定字段可见范围；授权维护归创始人，按客户受控读取名单并显示真实人员姓名。 |
| [backend--daily-item](specs/backend--daily-item/spec.md) | 定义员工私有每日事项的最小数据模型与仅本人可用的范围读取、创建、部分更新和逻辑删除接口，明确归属、时间、排序、错误与审计边界，使私人计划不进入任务审核和公司可见范围。 |
| [backend--department](specs/backend--department/spec.md) | 定义部门这一张实体表的标识、名称、可空负责人槽，以及部门创建、负责人任命和逻辑删除的行为。部门成员归属由用户表的单值 `department_id` 表达，负责人任命派生对应职位。部门访问规则引用职位—权限实体配置，以当前有效负责人作为部门修改的关联事实。部门包含团队；部门老总仅能在本人负责部门范围内维护组织关系，范围内查看与增改由权限矩阵决定。部门逻辑删除递归清理组织与人员归属，并使其任务派生为归档。团队与成员的具体操作分别见 backend--team 与 backend--user-team。 |
| [backend--employee-contract](specs/backend--employee-contract/spec.md) | 劳动合同独立保存员工的签约事实和私有 OSS 附件，只向管理员提供受控维护读取；统一以业务自然日派生状态及到期提醒，通过事务锁保证同一员工有效合同期间不重叠并保留停用历史。 |
| [backend--goal](specs/backend--goal/spec.md) | 定义目标这一张实体表的业务字段及读取、编辑、归档合同。目标状态只有「进行中」与「已归档」两态；管理端编辑的公司十大动向使用本表内容，选取与顺序保存在独立主页配置中，不写回目标记录。目标模块负责存储、权限和配置有效性，员工主页按有效配置读取。 |
| [backend--holiday-calendar](specs/backend--holiday-calendar/spec.md) | 提供面向后端各业务模块的全国节假日与调休日期公共查询，隔离第三方来源并明确未知、可信覆盖、降级及数据新鲜度。 |
| [backend--journal](specs/backend--journal/spec.md) | 定义逐天日志这一张实体表的身份、原文和创建人，以人和日期确定唯一记录。日志模块负责近三天改写、历史读取、日期区间查询及向报告模块提供已保存原文，日志的页面表现由页面规格负责。 |
| [backend--notification](specs/backend--notification/spec.md) | 定义应用内任务审核及任务/日志相关查看型通知的持久事件、按当前权限生成的收件关系、个人独立已读和多人共享处理结果；让历史通知持续可追溯，同时不让既有收件资格替代目标任务当前的查看或审核权限。 |
| [backend--role-permission](specs/backend--role-permission/spec.md) | 定义职位—权限实体关系这一张配置表的记录形式、权限实体三段语义及权威矩阵，作为各业务表判定访问的共同配置来源。职位的取值由用户表规格维护，资源表和页面通过引用本规格使用权限。管理端登录不再按职位设置门槛，但登录开放不改变本规格的资源权限矩阵与放行结果。 |
| [backend--tag](specs/backend--tag/spec.md) | 定义任务与个人日志共用的标签实体、颜色值与公司级管理合同。标签定义仅由创始人维护，引用随定义修改而更新，删除解除标记但不删除业务目标，与任务状态、日志正文及报告数据保持独立。 |
| [backend--tag-target](specs/backend--tag-target/spec.md) | 定义标签到任务或个人日志的多对多标记关系，涵盖目标类型、编辑资格、重复操作与所选顺序。该顺序决定任务的标签颜色，必须在保存、刷新、跨设备和并发操作后保持可解释且一致的行为。 |
| [backend--task](specs/backend--task/spec.md) | 任务表的字段、固定所属部门、保留创建人、当前负责人及五状态合同：创建时负责人默认为创建人，此后合法顺延只改负责人并追加不可变版本。维护由当前负责人执行，审核人按当前负责人和有效组织上级动态确定，具备操作资格的实际操作者恰好是审核人时自审通过。逻辑删除等同进入已完成，已完成是终点且禁止编辑、重新打开或顺延；部门逻辑删除派生任务归档，普通与管理员归档只读查询分离。保留起止时间约束，任务查询先过滤后按已确认口径排序，任务优先级概念与字段已废除；进度以状态表达，完成率按当前自然月统计。 |
| [backend--task-history](specs/backend--task-history/spec.md) | 为管理员提供从功能启用后开始记录的完整任务版本、按任务查看历史和安全恢复能力；历史独立于有界脱敏的系统审计，恢复不会覆盖版本链或绕过任务现有授权、状态、审核和通知规则。 |
| [backend--task-user](specs/backend--task-user/spec.md) | 定义任务—用户关系这一张关联表的记录粒度、两端标识、多对多语义与个人十大任务的展示顺序偏好，供任务指定关联人、权限判定与员工端个人名单引用。本模块提供关联事实、受审核状态约束的关联写入合同，以及按场景区分的本人关联任务读取：旧自动前十接口、首页今天或未来截止日读取与候选全量分页；任务自身的字段与状态由 `backend--task` 承载。 |
| [backend--team](specs/backend--team/spec.md) | 定义团队的标识、名称、可空负责人槽和所属部门。每个团队归属一个部门；部门老总仅能在本人负责部门范围内维护团队组织，团队长可按权限矩阵修改本人负责团队的名称并维护其成员归属，但不得创建团队、任命负责人或改属部门；范围内查看与增改由权限矩阵决定。负责人任命派生团队长职位，成员归属由用户表的单值 `team_id` 表达并与部门一致。团队逻辑删除清理对应归属，不归档部门任务。 |
| [backend--user](specs/backend--user/spec.md) | 定义用户这一张实体表的身份与个人信息、职位枚举和联系信息，以及人员录入、变更、离职、账号建立与密码处理、登录失败防护和会话撤销的服务端约束。本规格是用户模块的唯一权威落点：密码的散列转换与持久化、密码校验、统一登录失败结果、失败频控防护、认证可观测与会话撤销合同均在此定义，供管理端登录与各页面引用。部门与团队归属由本表单值 `department_id/team_id` 表达，本规格作为人员归属与报告持有者的用户事实来源；职位权限与管理端登录规则仍由 `backend--role-permission` 承载，本规格不重复定义角色矩阵，也不按职位决定管理端登录资格。 |
| [backend--user-department](specs/backend--user-department/spec.md) | 定义用户表 `department_id` 的单值部门归属，以及部门分配、移动和回候选池的命令。团队所属部门由团队实体显式关联；命令保持人员归属、负责人槽和任命派生职位一致，按有效来源与目标校验授权。旧用户—部门关系表及其运行时接口退役。 |
| [backend--user-team](specs/backend--user-team/spec.md) | 定义用户表 `team_id` 的单值团队归属，以及团队分配、移动和移除命令。团队所属部门与负责人由团队表维护，人员归属不替代负责人槽；命令同步部门归属、释放旧负责人槽，并保持任命派生职位一致。组织关系查看不授予写权限，维护按当前组织范围与权限校验。旧用户—团队关系表及其运行时接口退役。 |
| [frontend--admin-customer-import](specs/frontend--admin-customer-import/spec.md) | 定义管理端 Web 的管理员客户 Excel 导入：浏览器本地解析 xlsx、同名判新、紧凑草稿与预览后的原子提交，仅管理员可导入。 |
| [frontend--admin-goal](specs/frontend--admin-goal/spec.md) | 管理端的目标管理页，在一个页面内提供两个等高列区：公司十大目标的展示配置，以及目标池表格，并可进入独立的归档目标页。目标池只包含进行中的目标；目标数据与两态生命周期归 backend--goal，展示配置独立保存目标标识及顺序，并由员工主页读取。页面 SHALL NOT 改动右上的「公司十大任务」。 |
| [frontend--admin-goal-archive](specs/frontend--admin-goal-archive/spec.md) | 独立的管理端归档目标页：只读查看不再进行（已归档）的目标，供目标管理页进入。查询按目标查看权限放行，与编辑权限分开；本轮不提供恢复、编辑或删除。 |
| [frontend--admin-home](specs/frontend--admin-home/spec.md) | 兼容原管理端首页书签。独立首页和日志绿墙展示已退役，登录后默认进入目标管理。四项实时计数移至客户导入工作区。 |
| [frontend--admin-operation-audit](specs/frontend--admin-operation-audit/spec.md) | 定义 Web 管理端“系统日志”页面：技术上是成功与失败业务写操作的操作审计，作为统一展示端而非事件来源限制。页面只读、仅管理员可用，按服务端安全字段呈现结果、动作、目标与结构化详情，支持结果筛选、紧凑筛选、分页、失败原因、脱敏复制及安全快照前后差异；不提供原始请求或响应、编辑、删除、清空和导出。本能力仅存在于 Web 管理端，APP 不新增审计页面或入口，员工端日志补写与员工日历保持独立。 |
| [frontend--admin-organization](specs/frontend--admin-organization/spec.md) | 管理端组织架构页按部门、下属团队、团队负责人及成员呈现树形关系。组织维护同时受横向组织范围与纵向职位权限约束：管理员与创始人保留全局范围，部门老总限本人负责部门，团队长限本人负责团队；组织关系维护及任命不扩大资料、任务、日志或审核权限。 |
| [frontend--admin-personnel](specs/frontend--admin-personnel/spec.md) | 管理端人员管理页面保留列表与人员生命周期入口，用户资料与权限来自 backend--user；不再展示、录入或编辑职称，不建立职业序列或晋升通道结构。人员归属维护与继续分配遵循组织范围、职位权限及合法组织层级。密码重置是独立授权动作，资料编辑不指定他人新密码，初始与重置密码一次性交付。已确认的电话号码属于用户数据，姓名、电话、身份证号、邮箱与生日的字段边界已确认；其他新增信息仍待确定。 |
| [frontend--admin-reference-appearance](specs/frontend--admin-reference-appearance/spec.md) | 统一管理端各页面的视觉层级、导航、布局和响应式行为，使其符合已审核的效果图，并保留真实数据、权限和业务交互。 |
| [frontend--admin-shell](specs/frontend--admin-shell/spec.md) | 管理端跨页面共用的左侧导航与右侧工作区，导航按业务闭环组织，并提供目标管理页入口；侧栏底部身份区域提供明确的登出入口。公司十大任务手选配置已撤销，Web 也不再提供任务管理入口或页面。管理端仅允许当前在职管理员准入；资源权限仍由职位权限矩阵判定。原布局、导航分组与业务权限规则保持不变。 本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。 |
| [frontend--admin-task-history](specs/frontend--admin-task-history/spec.md) | 为 Web 管理员提供独立的任务历史工作区，以任务列表、版本时间线及版本详情三列查阅任务变化，并通过显式确认恢复到旧版本；系统日志继续显示原有操作与新增恢复审计，不承担完整版本存储。 |
| [frontend--client-entrypoints](specs/frontend--client-entrypoints/spec.md) | Flutter 工程里两个入口如何并存：两个入口文件与各自产物彼此独立，共享目录只放与业务领域无关的通用能力，两端共用的界面元素只实现一份。 本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。 |
| [frontend--design-language](specs/frontend--design-language/spec.md) | 员工端跨页面共用的呈现与交互约定，以及两端共用的界面文字约束。这里不放任何单个页面的业务要求 —— 那些归各自的 capability；只放「凡是出现某某情形就该怎么呈现」这一类规则，使新加的界面自动受其约束，而不必每次口头交代。规则含页眉职责、统一下拉刷新、文本与条目的放不下处理、手势方向与提示，以及日期格式、列表分页加载这类跨页面约定。日历任务文字按 `frontend--field-calendar` 静态换行或省略，不自动滚动。两端共用的美术语言引用 `standard--frontend-visual-style`。 |
| [frontend--field-ai](specs/frontend--field-ai/spec.md) | 员工端 AI 分析页面保留任务与日志客观数据，分别展示个人画像、近期建议和职业规划建议；任务统计只使用本人有效关联且可查看的任务，并可在任务统计区域切换统计月份，日志与报告保持各自原日期；各板块默认以对应原文的完整首个要点作摘要，板块与板块内要点均可独立展开或收起，条目展开时以换行全文完整可读、折叠时保留单行横向拖动，全部内容不截断用户文本，并按报告归属日期注明报告日期，如实区分生成中、无内容与生成失败；仅在服务端判定可重试时对本人当日失败生成提供重试。报告内容变化时不继承旧条目展开状态。三个板块与摘要直接取自后端固定的三个报告字段，页面不新增字段、不编造分析内容。 |
| [frontend--field-background-notifications](specs/frontend--field-background-notifications/spec.md) | 定义员工端 Android 使用阿里云 EMAS 系统推送完成登录后的设备注册、账号绑定、系统通知展示与点击进入既有详情；不改变通知页界面，不保留 WorkManager、本地通知或轮询，接受 provider 延迟与 best-effort 丢失，不承诺实时，也不使用前台服务或推流。 |
| [frontend--field-calendar](specs/frontend--field-calendar/spec.md) | 员工端视图页面以任务为内容，提供月、周、日三级子视图：月格按任务行显示前三个、更多以下方 `+n` 提示，支持年月确认选择与按需出现的「回到本月」；月点日期、任务行或 `+n` 提示进入该日期所在周，周与日点任务项进入完整详情，逐级返回不互相矛盾。周从周一开始，以七列日期泳道、顶部固定两行全天区与纵向 24 小时时间轴按真实业务时刻呈现任务；完整整日片段进入全天区并按连续可见日跨列，隐藏日断条并由每日 `+N` 承接，首末不足整日片段留在下方泳道；同日重叠按真实边界分段聚合、跨天按日切段，初始滚动取本周裁剪后最早可见泳道片段；日历任务文字静态换行或省略，不自动滚动。 |
| [frontend--field-customer-detail](specs/frontend--field-customer-detail/spec.md) | APP 客户详情以服务端字段投影呈现基础资料、会员和授权范围，创始人在同一详情原位维护，其他人员仅查看资料与授权；具有客户查看权的人员可在对接记录列表新增记录；任务来源返回保持原任务及列表上下文。 |
| [frontend--field-customer-list](specs/frontend--field-customer-list/spec.md) | APP 客户列表从我的页进入，承载服务端授权后的客户摘要与创始人的新建、资料维护入口，保持既有五个底部栏目以及分页和失败反馈方式。 |
| [frontend--field-daily-plans](specs/frontend--field-daily-plans/spec.md) | 员工端首页的私有每日事项月历：按业务日期展示、创建、编辑、删除，并允许把事项拖到其他日期而保留原时刻；数据只属于当前账号，与共享审核任务完全隔离。 |
| [frontend--field-holiday-calendar](specs/frontend--field-holiday-calendar/spec.md) | 为员工端四处月历提供统一的放假和补班标记及周末日期表现，使用户在查看任务、日志、每日事项和人员详情时获得一致的日期信息。 |
| [frontend--field-home](specs/frontend--field-home/spec.md) | 员工端首页展示真实会话问候、事件纪与任务看板摘要，以及仅本人可见的每日事项月历。公司摘要先进入对应全屏板块，再由任务列表进入详情；每日事项支持创建、编辑、删除和拖动改期。通知入口独立进入通知列表。 |
| [frontend--field-home-expanded](specs/frontend--field-home-expanded/spec.md) | 定义从员工端首页公司摘要进入的全屏板块页面，包括公司目标完整阅读和公司重要事项列表。全屏页沿用原板块数据范围与权限，允许纵向阅读并承接任务详情导航，返回时逐级恢复来源和查看位置。 |
| [frontend--field-journal](specs/frontend--field-journal/spec.md) | 日志首页以本人的日志月历为主，绿色浅填充标记已写日期，今天使用边框。点击日期按既有权限阅读；本人日志按创建后 24 小时窗口编辑，D-1/D-2 缺失确认后补写一次，页眉只提供创建日志入口。正文编辑、引用、草稿、报告反馈和历史列表复用既有能力。 |
| [frontend--field-navigation](specs/frontend--field-navigation/spec.md) | 员工端跨页面共用导航：日志以本人月历为主页面；个人十大任务归视图栏，从视图页眉进入并可返回原视图。五个底部顶层入口及其他页面的导航要求保持原样；外壳对未选中的顶层页不产生常驻加载态与无效请求。 本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。 |
| [frontend--field-notification](specs/frontend--field-notification/spec.md) | 定义员工端通知中心的列表、详情和目标页面访问体验，区分个人阅读状态与共享业务处理结果；让收件人从时间顺序的事件摘要进入详情，再访问有权限的任务或日志页面，历史失权通知不泄露目标信息。 |
| [frontend--field-person-calendar](specs/frontend--field-person-calendar/spec.md) | 定义一个目标员工的员工视图：以人员详情为主，身份头 + 单张横向电话/邮箱/锚点月完成率卡在日历区外；日历区为日/周/月可切换的 358×396 固定卡（月任务月历+日志 marker、周任务泳道+日志日轴、日日志区+紧凑任务行），下方为 selectedDay 所属月已授权日志列表；任务在卡内滚动；完成率与 AI 分析同源，目标数据仍由服务端严格授权。它不是第六个顶层入口，不复制人员目录、日志首页、任务布局或标签色板。 |
| [frontend--field-personal-top-tasks](specs/frontend--field-personal-top-tasks/spec.md) | 「个人十大任务」归视图栏，入口在视图页眉：本人从与本人有有效关联的任务中自选最多十条并持久保存展示顺序，标题可点击进入既有完整详情页；该页不承接全任务浏览、全任务过滤或任务创建，全任务浏览由视图页的月周日视图承接。 |
| [frontend--field-profile](specs/frontend--field-profile/spec.md) | 我的页面保留个人信息与修改入口、本人修改密码入口、确认退出登录；取消职称和晋升通道。退出须使服务端凭据失效。活跃度热力图按当前自然月每天是否保存日志呈现，工作量按 AI 界面口径统计本月截止的本人已完成任务。 |
| [frontend--field-tag-management](specs/frontend--field-tag-management/spec.md) | 定义 App 内创始人维护共享标签的页面及固定十二色选择流程，支持真实持久化的创建、改名、改色和删除。 |
| [frontend--field-task-detail](specs/frontend--field-task-detail/spec.md) | 独立任务详情页面呈现名称、详情、关联人、截止时间及真实五状态，进度区域直接显示状态而不换算百分比；任务审核与终止遵循后端合同，已完成任务是生命周期终点，不提供编辑、重提、审核、终止或关联人改动入口，不提供独立删除能力，逻辑删除仅表示进入已完成；不恢复日志条、职称或已废除的任务优先级与紧急程度字段。新建任务表单以只读的整合日期时间入口选择起止时间，一般编辑与驳回重提复用同一整合日期时间入口编辑起止日期与时分；不提供自由文本日期或时分输入。 |
| [frontend--field-task-overview](specs/frontend--field-task-overview/spec.md) | 员工端从视图页眉打开任务总表，默认只显示「我当前负责」与「我有效关联」的任务，以飞书风格五列数据表展示任务名称（含标签）、截止日期、完成情况、进度备注与负责人；可用宽度不足时整表左右滑动。状态、范围、时间下拉筛选同行且可左右滑动；总表默认独立于日历日期，通过服务端授权集合上的组合条件分页，支持详情返回刷新与明确失败处理。显式旧审核上下文保留审核队列与全部可见范围的兼容预选；当前首页铃铛进入通知中心。 |
| [frontend--people-lookup](specs/frontend--people-lookup/spec.md) | 定义可复用的移动端组织层级人员查找，提供只读浏览、姓名/账号搜索及业务范围注入，不定义人员选中后的操作。 |
| [procedure--ci-pipeline](specs/procedure--ci-pipeline/spec.md) | 流水线怎么跑：编译在流水线完成而部署目标不承担编译、客户端产物先于服务端打包、镜像在部署目标构建、凭据不落版本库，以及任一阶段失败即阻断后续。 |
| [procedure--prototype-workflow](specs/procedure--prototype-workflow/spec.md) | 规定每次需求修改后的规格对齐检查及未决问题登记，并记录已结束的单向原型模式：该模式下规格与未决问题只留在 master、代码单向流向原型分支、原型按正式内容构建并连真实后端、员工端 APK 由本机构建而持续集成只覆盖服务端与管理端 Web、原型的校验以本地与流水线共用的入库脚本为入口、验收状态如实记录，不审不查的豁免只到原型为止，以及它在未决问题清零后如何结束。 |
| [procedure--spec-naming](specs/procedure--spec-naming/spec.md) | 规格库自身的命名、分类与迁移规则：四类门类前缀、后端一表一规格、前端一页一规格、公共能力独立、只依已确认内容划分，以及迁移记录与历史归档的要求。 |
| [standard--api-read-pattern](specs/standard--api-read-pattern/spec.md) | 跨两端共用的读取合同：把「集合读取」与「单对象读取」定义为用途清楚的读取形状 —— 面向场景的摘要与单对象详细获取；规定字段按场景实际需要选取，以及统一权限、稳定排序、分页结束、空结果与不存在的判据。对外资源路径、分页参数与分页结果字段引用 `standard--backend-api-contract` 的统一合同；本合同不重复这些细节，也不规定内部方法命名，不替代各资源与各页面的字段合同。 |
| [standard--backend-admin-web-hosting](specs/standard--backend-admin-web-hosting/spec.md) | 管理端 Web 产物如何从服务端对外提供：`/admins` 下的静态资源、预压缩分发、缓存与版本更新、单页应用深层路由的回退，以及与构建基础路径成对的约定。产物本身不进版本库。构建侧的压缩产物归 `standard--self-contained-build`，浏览器首屏传输预算与测量归 `frontend--client-entrypoints`。 |
| [standard--backend-api-contract](specs/standard--backend-api-contract/spec.md) | 接口定义如何只有一份且不漂移：对外资源路径与分页参数、分页结果使用统一约定；具体端点与字段由服务端实现派生、随版本库提交的 OpenAPI 固定，业务规格保留端点对应的业务输入输出语义，不维护第二份机器接口定义；两端据此生成客户端而不手写，导出与生成的链路本身由持续集成把关。 |
| [standard--backend-containerized-deployment](specs/standard--backend-containerized-deployment/spec.md) | 服务端的部署形态：单一容器同时承载接口与管理端产物、镜像不含构建工具链、配置经环境变量注入、内存受限运行、数据库不对公网暴露、数据持久化，以及容器的健康检查。 |
| [standard--backend-data-access](specs/standard--backend-data-access/spec.md) | 服务端与数据库之间的那层规矩：连接池按环境区分，数据形状按其变更原因分处 `schema/`（实体）与 `requests/`（通讯形状），表结构只由版本化迁移脚本演进 —— 应用启动时不建表、不改表。集合读取与单对象读取按场景选择字段并分页。 |
| [standard--backend-data-model-common](specs/standard--backend-data-model-common/spec.md) | 业务实体的逻辑删除与历史保留、旧归属关系表的一次性退役、服务端创建时间生命周期元数据与多公司预留约束。任务逻辑删除等同进入已完成，归档只由所属部门逻辑删除派生；评论不可删除且无逻辑删除回退。单表字段、实体和关联关系已拆入对应表规格，本规格不代替任一表规格。 |
| [standard--backend-message-delivery](specs/standard--backend-message-delivery/spec.md) | 定义后端公共外部消息发送能力的职责边界、结果语义、Textbelt 短信与 SMTP 邮件协议行为、环境配置和部署注入方式，供合同提醒等业务按调用方给定收件人与内容调用，不建立业务持久化或额外平台。 |
| [standard--backend-object-storage](specs/standard--backend-object-storage/spec.md) | 定义后端公共 OSS 对象存取的职责、部署配置、凭证来源、错误分类和资源边界。各业务资源自行维护对象引用、文件校验及授权，共享能力不建立文件业务实体，也不以本地文件系统作为替代存储。 |
| [standard--backend-server-foundation](specs/standard--backend-server-foundation/spec.md) | 服务端的地基：分层的目录结构与各层职责、所有业务接口共用的统一响应体、按错误族映射且不泄露内部信息的异常处理、组织维护请求按字段格式、基准操作资格与引用存在性的统一判定顺序、身份与权限判定所在的服务层、健康检查端点，以及按环境分离的配置。 |
| [standard--backend-transport-security](specs/standard--backend-transport-security/spec.md) | 服务端一侧对外流量的加密与来源地址信任边界：以 TLS 提供服务并拒绝明文、证书自签名且 SAN 含实际访问地址、证书与口令经挂载与环境变量注入而不进镜像，明确生产配置下缺少 TLS 时拒绝启动，非生产未注入时保持原行为；客户端来源地址默认取直接 TCP 对端，只有显式配置的可信代理才采信当前实现支持的转发头。客户端如何信任这张证书由 `standard--client-certificate-trust` 规定，本规格只承担服务端证书与来源地址提取职责。 |
| [standard--client-certificate-trust](specs/standard--client-certificate-trust/spec.md) | 客户端如何信任服务端证书这条跨两端的安全协议：正常证书链一律按系统信任库判定；仅在系统信任库拒绝之后，对固定主机追加一次「匹配既定证书」的受限自签信任回退（原生形态）；Web 形态不做该回退，交由浏览器 TLS 机制处理且不假称运行原生指纹固定；固定值随证书轮换联动发布，验证入口对指纹、主机与有效期做比对。服务端证书本身的签发、外置与启用仍由 `standard--backend-transport-security` 承载。 |
| [standard--code-style](specs/standard--code-style/spec.md) | 仓库级的提交、脚本与业务规格书写规范：提交信息的内容与格式、保证规范生效的 Git 钩子、脚本入库时的换行与执行位，后端业务按表、前端业务按页面的 SPEC 粒度，以及后端领域目录与业务规格的对应关系。非业务规格保持既有边界；业务规格按分工逐批迁移。Java 或 Dart 源码的缩进与排版保持既有约定；仓库布局与忽略规则引用 `standard--repo-layout`。 |
| [standard--codearts-traceability](specs/standard--codearts-traceability/spec.md) | 规定业务模块、技术标准与页面主规格同 CodeArts 需求管理的双向关联格式，使表模块、页面行为和 Epic、Feature、Story 的覆盖范围可追溯。保留后端按表、前端按页面的规格粒度，并明确尚未录入和后续维护的处理方式。 |
| [standard--conditional-read](specs/standard--conditional-read/spec.md) | 定义 APP 实际周期轮询的服务端 ETag/304 与客户端条件缓存合同，在当前认证和权限事实之上，提前识别未变化的授权表示，减少重复查询、结果组装、序列化、正文传输及客户端解析，同时保持普通读取、主动刷新和既有会话语义不变。 |
| [standard--frontend-visual-style](specs/standard--frontend-visual-style/spec.md) | 以需求方提供的美术参考统一员工端与 Web 管理端的视觉语言，让后续页面具有一致的色彩、字形、图标、轮廓与组件状态。 本规格统一定义两端的色彩角色、文字层级、图标系列、组件外观与尺寸档位；页面通过引用使用。本规格中的明确数值为当前实施基线，样例评审若调整它们，应更新本规格并统一应用。本规格入库不表示主题、页面或素材已实现。 参考来源：需求方于 2026-10-16 在会话中提供的移动端周视图截图。参考图当前为会话附件，未作为仓库素材保存。本文提炼其美术语言；色值与尺寸是据此制定的实施基线，不是甲方给定数值，也不是对截图像素的精确测量。 |
| [standard--pull-request-format](specs/standard--pull-request-format/spec.md) | 规定团队 PR 如何表达本次新增与修复，让模板和自动校验共享清晰边界；栏目不要求凑数，自动检查负责结构，评审继续确认描述是否符合实际变更。 |
| [standard--repo-layout](specs/standard--repo-layout/spec.md) | 仓库自身的形状：顶层产品与规格内容收敛为三个目录，另保留仓库基础设施目录、客户端工程同时承载两端、忽略规则覆盖三套工具链。 > 提交信息的格式与「不得署名」两条**已移至 `standard--code-style`**。移而不是复制：那边讲的是「人写东西时的规矩」，这边讲的是「仓库的形状」，两处都放会漂移。见 `openspec/specs/standard--code-style/spec.md`。 |
| [standard--scope-boundaries](specs/standard--scope-boundaries/spec.md) | 系统做什么、不做什么：以汇总展示既有信息为主、只服务内部人员、提供任务上级审核、不做通用流程执行与地图，排期只呈现；并定下单公司前提下预留多公司余地、权限按职位角色判定这两条边界。 |
| [standard--self-contained-build](specs/standard--self-contained-build/spec.md) | 产物必须在无外网的内网里可用：构建产物与普通请求处理不依赖外网，渲染引擎与中文字体随产物一同分发，且这些构建参数由持续集成守住。服务端允许按部署期配置调用外部大模型生成 AI 报告，以及后台更新节假日快照；两者遵循各自能力规格的失败处理要求。 |
| [standard--test-coverage](specs/standard--test-coverage/spec.md) | 定义 Java 与 Flutter 回归测试执行后的代码覆盖率记录、有效范围及基线使用方式，帮助团队发现缺少测试的代码；指标独立于测试断言和业务场景正确性，避免把报告数字当成验收完成。 |

## 任务进度与归档入口（2026-10-21）

当前需求以 `specs/` 主规格为准；change 中的 proposal、delta、任务清单及验证文件记录当时过程，不能覆盖后续主规格。归档表示记录收口，不表示新一轮运行验收、独立质量审查或市场准入已通过。

- [活动任务与归档索引](changes/README.md)：当前活动记录、历史验收限制及分批归档入口。
- [全部历史归档](changes/archive/)：历史正文与证据不删除、不追改；本次归档各带 `archive-review.md` 记录同步与替代依据。
