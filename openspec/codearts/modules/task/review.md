# 任务模块（task）草稿审查与远端初始化

- 模块键：`task`；业务表：任务；主规格：`backend--task`。
- 产物：`draft.json`、`remote.json`（本目录）。草稿已通过人工验收并完成真实录入（第七节）；未改共享 SPEC/README/脚本/认证，未 Git 暂存或提交。
- 覆盖统计（第 3 稿）：1 个 Epic、**8 个 Feature**、**18 个 Story**、**76 条验收**；`backend--task` 的 15 条 Requirement 仍全部被 Story 的 `sources` 精确覆盖（每条至少一次，无臆造名称）。
- 来源元数据：`specs` 已改为全部实际 `sources` spec 的去重清单，共 **7 份** —— `backend--task`、`frontend--admin-home`、`frontend--admin-task`、`frontend--field-calendar`、`frontend--field-home`、`frontend--field-task`、`frontend--field-task-detail`。
- 远端状态：模块分类「任务」`module_id=6020455`；27 个对象（1 Epic / 8 Feature / 18 Story）全部 `verified`，`problems=[]`。

## 一、backend--task Requirement → Story 覆盖

| # | Requirement（精确名） | 覆盖 Story |
|---|---|---|
| 1 | 任务以总体为单位持久化 | task.story.persist |
| 2 | 任务的三组取值集合 | task.story.enums |
| 3 | 来源不是任务的存储列 | task.story.source-derivation |
| 4 | 进度不由任务承载 | task.story.progress-pending |
| 5 | 任务的来源是相对当前用户的判定 | task.story.source-derivation |
| 6 | 任务具有优先级 | task.story.enums |
| 7 | 任务状态 | task.story.review-state |
| 8 | 创建者终止进行中的任务 | task.story.terminate |
| 9 | 完成率分子仅统计已关闭任务 | task.story.completion-rate |
| 10 | 任务具有起止时间 | task.story.persist |
| 11 | 公司成员均可创建任务 | task.story.create |
| 12 | 上级可向下级无条件派发任务 | task.story.create |
| 13 | 审核范围按职位起始层配置 | task.story.review-scope |
| 14 | 上级审核是有状态约束的独立动作 | task.story.review-state |
| 15 | 任务进度展示口径待定 | task.story.progress-pending |

各 Story 的验收条目逐条对应该 Requirement 的场景（含完成时间、来源两值、取值越界、最高层免审核、起始层调整、并发审核冲突、驳回不记完成、月格 `+n`、跨月返回、未确认不切换等）。Story 内未机械按字段拆分：持久化与起止时间合为一条；来源两条语义合为一条；状态与审核动作合为一条。

## 二、相关页面行为归属

本模块 `specs` 为全部实际 `sources` spec 的去重清单（1 份后端 + 6 份前端），前端行为经 Story `sources` 逐条关联：

| 前端主规格 | Requirement（精确名） | 归属 Story | 说明 |
|---|---|---|---|
| frontend--admin-task | 管理端提供任务的完整增删改查 | task.story.admin-crud | 管理端任务管理，来源判定与员工端一致 |
| frontend--admin-task | 管理端设置公司十大任务 | task.story.top-ten-config | 手选最多十条、指定顺序与显示方式；Q-67、Q-68 未决 |
| frontend--admin-home | 管理端有首页并展示统计信息 | task.story.admin-home-stats | 主要挂任务业务表模块，依赖 user/department/team 事实；Q-45 未决 |
| frontend--field-task | 任务页展示任务列表与详情 | task.story.field-list | 只负责列表框架与进入详情 |
| frontend--field-task | 任务面保留两类关联任务 | **分段覆盖** | 两类关联业务与关联人事实由 task-user 主导；本模块只提供列表框架与呈现位置，不重复建 Story |
| frontend--field-task-detail | 任务的可见属性 | task.story.detail | 名称、进度、详情、关联人、截止时间、紧急程度 |
| frontend--field-task-detail | 详情如实呈现状态与待定进度 | task.story.detail | 四状态如实、进度待定、审核与终止资格引用 role-permission |
| frontend--field-calendar | 默认进入月视图 | task.story.calendar-levels | 与三级视图合并，避免同一导航行为机械拆分 |
| frontend--field-calendar | 视图呈现的内容为任务 | task.story.calendar-levels | 内容是任务而非日志 |
| frontend--field-calendar | 参考实现不构成要求 | task.story.calendar-levels | 仅作风向参考，不实现参考应用特有能力 |
| frontend--field-calendar | 月周日三级视图与逐级返回 | task.story.calendar-levels | 同一页面子视图、逐级返回、跨月周返回原月 |
| frontend--field-calendar | 周视图按周一开始 | task.story.calendar-levels | 已补明确验收：周一至周日连续七天、跨月跨年不截断 |
| frontend--field-calendar | 月格最多三条并显示剩余数量 | task.story.calendar-month-cell | 最多 3 条、`+n` 不滚动 |
| frontend--field-calendar | 年月选择面板确认后生效 | task.story.calendar-month-picker | 确认生效、保留箭头与回到今天 |
| frontend--field-home | 主页四格固定标题与位置 | task.story.top-ten-config | 仅取右上「公司十大任务」标题与位置；四格框架归 common |
| frontend--field-home | 公司十大任务读取管理端设置 | task.story.top-ten-config | 与设置 Story 合一，形成设置—呈现闭环 |
| frontend--field-home | 个人关联任务展示前十条 | 不属本模块 | 归 task-user |
| frontend--field-home | 本人日志展示近十个自然日 | 不属本模块 | 归 journal |
| frontend--field-home | 主页只读，任务可就地展开 | task.story.home-readonly-expand | 就地展开具体行为由 task 负责；common 只负责四格框架 |
| frontend--field-home | 主页摘要允许详情阅读 | **分段覆盖** | 四格完整呈现由 common 与各板块分担；本模块只认领公司任务只读与展开 |

公司十大任务「管理端设置 → 主页呈现」现由 `task.story.top-ten-config` 一个 Story 联合 `frontend--admin-task` 与 `frontend--field-home` 的 sources 承载，合并时完整保留两条原 Story 的全部验收（四条 + 四条），未因合并删场景；不虚构设置持久表、不新增任务字段。

## 三、跨模块边界与不重复公共体验

- 个人关联任务与关联人事实：`frontend--field-home`「个人关联任务展示前十条」、`frontend--field-task`／`field-task-detail` 中的关联人记录与多对多约束均归 `task-user`（backend--task-user）。本模块 `task.story.field-list` 只保留列表框架与进入详情，`task.story.detail` 只引用 task-user 的记录，不新建重复 Story；两处 Requirement 的分段覆盖见上表。「当前用户同时有关联公司任务与个人任务时两类都在任务面可查看、不在日志面混合展示」场景随「任务面保留两类关联任务」交 task-user 承载，属分段覆盖而非删除。
- 管理端首页统计：主要挂任务业务表模块（`task.story.admin-home-stats`），任务计数用 backend--task 四状态措辞；在岗人员、部门、团队事实依赖 `user`/`department`/`team`，本模块不定义其字段与口径。
- 主页四宫格框架（旧标题替换、目标区留空、新四格保持、公共呈现约束）归 `common`；**主页任务就地展开的具体行为归 task**（`task.story.home-readonly-expand`，dependencies 已移除 common），common 不重复承载该任务的展开交互。日志全文只读阅读归 `journal`。
- 公司十大任务**设置权限**（Q-67）交 `role-permission`；显示机制与存储（Q-68）保持未决，不虚构设置持久表。
- 就地展开为公共呈现的边界：`frontend--design-language` 的单行拖动、多行截断等公共约束由 `common` 承载，本模块不自行推导新规则（见 Q-58）。
- 职位与创建者身份事实依赖 `backend--user`；来源判定只引用其事实，不在本模块新建人员字段。日志内容与日志面翻转导航归 `journal`／`common`，任务模块不新增日志替代进度算法。

## 四、未决问题（保留，不擅自定值）

| 问题 | 涉及 Story | 保留方式 |
|---|---|---|
| Q-45 管理端首页展示哪些统计未规定 | task.story.admin-home-stats | 只保留「首页展示统计信息」，暂定六项不固化口径，不按原型六指标定验收 |
| Q-56 按钮全覆盖测试暴露的若干处「规格没写、实现自定」（第 5 项：日视图进不去任务详情） | task.story.calendar-levels | 保留已确认场景，不就此推导「日视图可直接进入任务详情」的新要求 |
| Q-58 逐条规格审计暴露的四类「规格说不清或自相矛盾」（第 1 项日历任务条省略号截断；第 2 项多行截断；第 4 项主页展开「不阻断其余界面」的读法） | task.story.calendar-levels、task.story.calendar-month-cell、task.story.home-readonly-expand | 保留已确认的截断与展开表述，不据此新增拖动、行数或模态规则；公共呈现约束交 common |
| Q-61 任务进度的计算口径 | task.story.progress-pending、task.story.detail | 保留进度展示位置，标明「统计口径待定」，不输出零值或替代公式 |
| Q-62 任务审核后的变更与再次提交 | task.story.review-state、task.story.detail | 保留四状态合同，不增加从已驳回的重新提交或多级审批转换 |
| Q-64 任务完成率的统计分母与日期窗口 | task.story.completion-rate、task.story.admin-home-stats | 只固定分子为已关闭，不选分母与日期窗口；管理端任务计数不套用该公式 |
| Q-67 公司十大任务设置权限 | task.story.top-ten-config | 不从增删改查权限推断，交 role-permission 后续确认 |
| Q-68 公司十大任务的具体显示设置机制 | task.story.top-ten-config | 不规定状态自动隐藏、补位或存储字段，不新增任务字段，不虚构设置持久表 |
| Q-69 周视图时间轴的细节 | task.story.calendar-levels | 不加任务时刻、小时槽、全天区或跨天布局，不删既有起止与完成时间 |

模块级 `pending_questions`：Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69。

## 五、待写回答案与特殊判定

- **来源非存储列的措辞冲突**：需求材料把「来源」列为任务表字段；`backend--task` 已确认其为相对当前用户的判定且不设该列。`task.story.source-derivation` 与 `task.story.persist` 按专门 Requirement 处理为**不存储**，持久化字段清单不含来源列。
- **状态严格四种**：待审核、已驳回、进行中、已关闭；驳回不得记作已关闭/完成，已驳回与已关闭不可再审核或终止。所有 Story 的验收不引入第五种状态。
- **公司十大设置与任务表字段的矛盾**：`frontend--admin-task` 已确认手选名单、顺序与显示方式，但未确认设置权限、存储字段与接口；与 `backend--task` 不新增任务列的边界存在张力。本模块不自行解决，列为 Q-68（权限部分 Q-67 交 role-permission），draft 任务字段清单保持 `backend--task` 原样，不虚构设置持久表。
- **已知缺口（非本次阻塞）**：`backend--task` 的 `Related Specifications` 指向 `backend--data-model-common`、`backend--task-user`、`backend--role-permission`；本模块 `dependencies` 含 `user`、`department`、`team`、`task-user`、`role-permission`、`common`。`backend--data-model-common` 非业务表模块、无对应模块 key，列级实现以其为准，未计入 dependencies 也不重复定义。
- **远端与链接**：远端初始化已执行（见第七节）。`backend--task` 的 CodeArts 关联区仍待串行整合写入；详情 URL 尚无真实样本，暂不填链接，仅登记 issue ID。

## 六、自检结果

- `draft.json` JSON 可解析，字段符合 README 约定：`schema_version`/`module_key`/`module_name`/`specs`/`dependencies`/`pending_questions`/`epic.features.stories`；每个 Story 含 `key`/`name`/`description`/`acceptance`/`sources`/`dependencies`/`pending_questions`。
- `sources` 中 Requirement 名称全部为实际存在的精确名（backend--task 15 条与本模块相关的前端 Requirement 已逐条比对）。
- `specs` 与 Story `sources` 中出现的 spec 集合完全一致（7 份去重），无遗漏声明、无未引用声明。
- 合并/删除 Story（top-ten-config 与 home-top-ten、calendar-levels 与 calendar-default）均完整保留原验收场景，未凭 Story 数量削减场景。
- 未恢复职称、晋升通道、AI 日志拆解或衍生表；未创建 Task，未创建 Bug、迭代或期限字段。

## 七、远端初始化结果（真实录入）

执行命令（用户已授权的 active goal）：

```
python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/task/draft.json --apply
python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/task/remote.json
```

- 项目：`63a38a7675b34b5a8dfec42659837fe6`（爱与正义的火箭队）；模块分类：**任务**（`module_id=6020455`）。
- 层级计数：**Epic 1（tracker 5）、Feature 8（tracker 6）、Story 18（tracker 7）**，共 **27** 个对象，全部 `state=verified`、`problems=[]`、verify `verified=true`。
- 未创建 Task/Bug/迭代/期限；`iteration=null`、`begin_time`/`end_time` 为空。
- 受派人：未显式分配，API 默认 `assigned_user = ChesterNotChest`（id 1667266，当前创建者）；`creator` 同为该账号。此项为平台默认，非需求排期或人员指派。
- 描述均含来源标识、来源规格链接（`spec-codearts-init` 分支）、覆盖 Requirement、验收条件、跨模块依赖与未定值问题；Epic/Feature/Story 父子关系与 `parent_issue` 一致。
- 详情 URL：`remote.json` 未记录 CodeArts 需求详情页链接，仓库内亦无既有真实样本可比对；按 traceability 规格不得使用猜测 URL，故本文件不填任何链接，只登记 `issue_id`。待拿到一个真实详情 URL 样本后，再按样本格式补 `backend--task` 等主规格关联区的稳定链接。
- 待办：`backend--task` 等主规格的 CodeArts 关联区写入由共享页面关联区任务串行整合，不在本模块直接改 SPEC。

| 层级 | 对象 | issue_id |
|---|---|---|
| Epic | 任务业务表模块 | 71163452 |
| Feature | 任务记录与受限取值 | 71163454 |
| Story | 任务完整记录与起止时间 | 71163456 |
| Story | 任务三组受限取值 | 71163460 |
| Story | 来源由创建者与当前用户判定 | 71163464 |
| Feature | 创建与审核状态机 | 71163468 |
| Story | 公司成员创建与向下级派发任务 | 71163473 |
| Story | 审核起始层集中配置 | 71163477 |
| Story | 任务状态与上级审核独立动作 | 71163481 |
| Feature | 终止与完成率 | 71163485 |
| Story | 创建者终止进行中的任务 | 71163489 |
| Story | 完成率分子仅计已关闭任务 | 71163493 |
| Feature | 进度不落列与口径待定 | 71163497 |
| Story | 任务不持久化进度且展示口径待定 | 71163501 |
| Feature | 管理端任务管理、公司十大任务与首页统计 | 71163504 |
| Story | 管理端任务完整增删改查 | 71163506 |
| Story | 公司十大任务设置与主页呈现闭环 | 71163508 |
| Story | 管理端首页展示统计信息 | 71163510 |
| Feature | 员工端任务列表与详情 | 71163512 |
| Story | 员工端任务列表框架与进入详情 | 71163514 |
| Story | 任务详情可见属性与真实状态 | 71163515 |
| Feature | 员工端日历视图 | 71163516 |
| Story | 默认月视图与月周日三级视图导航 | 71163517 |
| Story | 月格最多三条并显示剩余数量 | 71163518 |
| Story | 年月选择面板确认后生效 | 71163519 |
| Feature | 主页公司任务区域 | 71163520 |
| Story | 主页公司任务只读与就地展开 | 71163521 |

全部待决问题（Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69）与跨模块分段覆盖（task-user 关联业务、common 四格框架与公共呈现）在远端描述中如实保留，未擅自定值。

## 八、追踪链接与本模块 SPEC 关联区（第三阶段，仅本地）

本阶段未调用 `ensure --apply`，未新建或更新任何 CodeArts 远端对象，未读取凭据或改配置，未 Git 提交，未新开子代理。以上第一至七节为历史记录，保持原样不追改；第五节末「详情 URL 尚无真实样本」一句已由本节取代。

**真实详情 URL 样本（用户提供）**：Story `71163314` 的
`https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314`。
CLI 支持已按该样本配置 `/task/detail/` 路由并做严格项目与 ID 校验。

1. **remote.json 补 detail_url**：以 `importlib` 加载 `openspec/codearts/scripts/codearts_req.py` 并注册 `sys.modules`，实例化 `Checkpoint(modules/task/remote.json, module_key="task", project_id=63a38a…)`；对全部 **27** 条 `verified` 条目用 `derive_detail_url(project_id, item.issue_id)` 生成链接，再经 `Checkpoint.record_detail_url(source_key, url)` 落盘（工具内校验路径、项目 ID 与完整 issue_id，未手写绕过）。
   - 结果：`recorded=27`、URL 不一致 **0**、保留字段被改写 **0**（`response`/`expected_description`/`intent`/`issue_id`/`state`/`verified_at` 等逐值不变），仅新增 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at` 并更新 `updated_at`（`2026-10-10T11:07:45+00:00`）。
   - 样本核对：Epic 71163452 → `…/task/detail/71163452`，`detail_url_issue_id=71163452`，`state=verified`，描述长度与远端响应一致（1676 字符）。

2. **backend--task SPEC 关联区**：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--task --owner task --write`，只按已映射来源生成，未改覆盖归属、未新增 Story，未运行 `plan`。
   - 追加 **14 行**（1 Epic + 4 Feature + 9 Story），均带真实 `/task/detail/` 链接；未覆盖 backend--task 的纯前端 Story 不写入，共享前端关联区由 audit 负责，本模块不碰。
   - 幂等：首次 `appended`，`check` 为 `identical`；二次 `apply` 仍为 `identical`（failures=0）。
   - 正文保护：原 11621 字节内容为写入后内容的前缀（`StartsWith=True`），代码围栏数 0→0，正文与业务条款一字未改；文件 11621→15886 字节、194→215 行，净增仅为关联区。

3. **修改文件清单**：`openspec/codearts/modules/task/remote.json`（补 27 条追踪链接）、`openspec/specs/backend--task/spec.md`（末尾关联区）、`openspec/codearts/modules/task/review.md`（本节）。草稿 `draft.json`、远端层级与各对象业务正文/描述未改。

4. **未决业务问题仍保留**：Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 原样保留，未因补链接而收敛或定值；跨模块分段覆盖（task-user 关联业务、common 四格框架与公共呈现、role-permission 设置权限）不变。