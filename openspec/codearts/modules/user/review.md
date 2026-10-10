# 用户模块（user）草稿审查说明

- 模块键：`user`｜模块名：用户｜责任人（DSH 代理）：`0e83f552-82cb-4abc-a225-fca0f0140f4c`
- 主规格：`openspec/specs/backend--user/spec.md`
- 关联前端规格：`frontend--admin-personnel`（全页业务）、`frontend--field-profile`（资料 / 退出 / 活跃度工作量待定展示）、`frontend--admin-organization`（仅组织树的人员身份与字段事实分段）
- 覆盖声明（`draft.json` 的 `specs`）：`backend--user`、`frontend--admin-personnel`、`frontend--field-profile`、`frontend--admin-organization`——即全部被 `sources` 实际引用的 SPEC；未引用的 `frontend--admin-shell` 不列入
- 阶段：第一阶段草稿（仅 `draft.json` 与本文），未执行任何远端写操作
- 产物：`openspec/codearts/modules/user/draft.json`、`openspec/codearts/modules/user/review.md`
- 规模：1 个 Epic、3 个 Feature、10 个 Story

本次修订（第 2 版，对应父代理 4 点审查意见）：

1. 原 `user.story.session-logout` 与 `user.story.logout-cleanup` 合并为 `user.story.logout-session`（同一需求的前后端两面不再各建一条），`sources` 联合保留 `backend--user`「退出登录使当前会话失效」与 `frontend--field-profile` 三条退出要求，并纳入业务数据保留场景。
2. `user.story.roster-read` 补充「非管理员修改他人资料被拒绝且目标资料不变」验收（后端场景「非管理员修改他人资料」）。
3. `user.story.roster-read` 补充「同一用户多个部门与多个团队均由关系表保留、不被覆盖为单值」验收（后端场景「归属通过关系表表达」），不再只以「个人修改不覆盖关系」代替。
4. `user.story.password-self` 的 `sources` 仅保留 `backend--user`「用户可修改自己的密码」，删除 `frontend--field-profile`「修改个人信息」（不再暗示页面已要求改密入口）；管理端准入前端行为从 `user.story.login-authorization` 移出，该 Story 更名并只保留 `backend--user`「首次登录与后续登录使用同一权限来源」，`frontend--admin-shell`「管理端登录须具备职位准入资格」整体移交 role-permission 的专门准入 Story。

本次修订（第 3 版，对应父代理全量审查的元数据与组织树补充）：

5. `specs` 数组补齐为被 `sources` 实际引用的全部 SPEC（增加 `frontend--admin-personnel`、`frontend--field-profile`、`frontend--admin-organization`），作为覆盖声明；未引用的 `frontend--admin-shell` 保持不列入。
6. `user.story.roster-read` 增加 `frontend--admin-organization`「组织架构以树形结构呈现」的 `sources` 条目与一条验收（树中人员展示引用用户记录身份与字段事实、部门团队归属读取关系表、不构造职称晋升层级），不新开 Story；部门与团队关系分段由 department、team、user-department、user-team 负责，本模块不声称覆盖整页。

## 一、Requirement 到 Story 覆盖

### backend--user（全部 Requirement 至少覆盖一次）

| # | Requirement（精确名） | 覆盖 Story | 场景是否被验收涵盖 |
|---|---|---|---|
| 1 | 用户记录职位联系信息与个人信息 | user.story.roster-write、user.story.roster-read | 是（字段集合；「归属通过关系表表达」由读 Story 的「多部门/多团队由关系表保留、不被覆盖为单值」验收承接） |
| 2 | 职位集合与分层 | user.story.position-facts | 是（三个场景：取值、层级比较、两取值不合并） |
| 3 | 人员增删仅限管理员 | user.story.roster-write | 是（管理员执行、非管理员拦截） |
| 4 | 完整的人员生命周期 | user.story.roster-write（后端与页面入口）、user.story.roster-list（列表呈现） | 是（覆盖录入变更离职、离职标 `DISABLED` 保留） |
| 5 | 用户读写采用用户资源权限 | user.story.roster-read、user.story.profile-view-edit | 是（非管理员改他人被拒且资料不变、查看他人放行、个人信息变更不覆盖归属） |
| 6 | 电话号码属于用户基础信息 | user.story.phone-text | 是（文本保存读取、不改写登录凭据、遵守用户资源权限） |
| 7 | 用户可修改自己的密码 | user.story.password-self | 是（本人成功改密、指定他人账号被拒、失败不改有效密码） |
| 8 | 退出登录使当前会话失效 | user.story.logout-session | 是（退出后复用凭据被拒、重复退出不复活；并入前端业务数据保留验收） |
| 9 | 首次登录与后续登录使用同一权限来源 | user.story.login-authorization | 是（员工首次登录被拦截、伪造客户端职位无效、前后登录权限来源一致） |

### frontend--admin-personnel

| Requirement | 覆盖 Story |
|---|---|
| 人员增删仅限管理员 | user.story.roster-write（与 backend--user 同名条目并列引用，`spec` 字段区分） |
| 完整的人员生命周期 | user.story.roster-list（列表上的录入变更离职入口与离职状态） |
| 人员管理以列表形式呈现 | user.story.roster-list |

### frontend--field-profile

| Requirement | 覆盖 Story |
|---|---|
| 陈列个人信息 | user.story.profile-view-edit |
| 修改个人信息 | user.story.profile-view-edit（仅此一处；本模块未把它当作改密入口的依据） |
| 页面底部提供红色退出登录按钮 | user.story.logout-session |
| 退出前确认 | user.story.logout-session |
| 退出后不能恢复原登录状态 | user.story.logout-session |
| 展示活跃度与工作量 | user.story.activity-workload-pending |
| 统计随数据变化 | user.story.activity-workload-pending |

### frontend--admin-organization（仅人员事实分段）

| Requirement | 覆盖 Story | 覆盖范围与不覆盖部分 |
|---|---|---|
| 组织架构以树形结构呈现 | user.story.roster-read | 仅覆盖该 Requirement 中「树所用的人员事实引用 backend--user」的**人员身份与字段事实分段**：树中人员展示引用用户记录身份、部门团队归属读取关系表、不构造职称或晋升层级。**不覆盖**「上下级关系树形呈现」的整页行为，也不覆盖部门、团队事实与两张归属关系表、团队部门归属推导——这些由 department、team、user-department、user-team 模块分别覆盖，本模块不声称整页由 user 覆盖 |

### frontend--admin-shell

| Requirement | 归属 | 说明 |
|---|---|---|
| 管理端登录须具备职位准入资格 | role-permission（专门准入 Story） | 自本模块 `user.story.login-authorization` 移出。本模块只承载 `backend--user` 的「首次登录授权事实」；准入名单判定、凭据校验与授权配置、管理端登录页的拒绝提示均由 role-permission 立项，本模块不重复建 Story、不重复计入覆盖率 |
| 管理端采用左侧导航加右侧工作区 | common | 跨页面公共布局 |
| 导航按业务闭环组织 | common | 跨页面公共导航 |

因此本模块 Story 级不再引用 `frontend--admin-shell`；该规格的关联条目由 role-permission 模块与 common 模块分别维护。

## 二、相关页面行为归属

| 页面行为 | 归属 | 理由 |
|---|---|---|
| 管理端人员管理页（列表、录入、变更、离职入口） | 本模块（user.story.roster-list / roster-write） | 页面即用户表的生命周期操作面，行为与表合同同源 |
| 「我的」页个人信息陈列与修改入口 | 本模块（user.story.profile-view-edit） | 展示与修改的对象是用户表已确认字段 |
| 「我的」页底部退出按钮、确认提示、退出清理、返回登录，以及会话失效 | 本模块（user.story.logout-session） | 合并为同一需求的一条 Story，前后端两面由同一工作项承载 |
| 「我的」页活跃度热力图与工作量展示区域（口径待定） | 本模块（user.story.activity-workload-pending） | 属个人页面业务行为，保留区域与待定说明可独立验收 |
| 本人改密能力（服务端） | 本模块（user.story.password-self），无页面入口条目 | 前端规格未要求改密入口，不凭后端能力反推页面要求 |
| 组织架构树中的人员身份与字段展示 | 本模块（user.story.roster-read 的人员事实分段） | 树上人员节点引用用户记录身份，归属读关系表；树形上下级呈现与部门、团队分段不归本模块 |
| 组织架构树中的部门 / 团队节点、成员关系与团队部门归属推导 | department、team、user-department、user-team | 组织树是跨模块共享页面，各表按事实来源分段覆盖，本模块不声称整页 |
| 管理端登录表单的职位准入、拒绝提示与凭据校验配置 | role-permission（专门准入 Story） | 准入授权与判定归 role-permission，避免与本模块 `login-authorization` 重复 |
| 管理端左侧导航与右侧工作区布局、导航分组 | common | 跨页面公共体验，不随登录 Story 重复归属 |
| 员工端底部导航容器、登录页容器样式 | common | 公共呈现，不重复 |
| 职位—权限矩阵、资源 `view` / `edit` 判定实现 | role-permission | 本模块仅引用其判定结果，不另建录入 Story |
| 部门 / 团队归属、组织页成员关系 | department、team、user-department、user-team | 用户表以关系表表达归属，本模块只声明「多归属保留」与「个人信息变更不覆盖归属」 |

## 三、依赖（跨表协作，按模块 key 引用）

| 依赖模块 | 依赖点 |
|---|---|
| role-permission | 用户资源 `view` / `edit` 准则；职位层级用于下级判定；管理端准入判定与授权配置（含其准入 Story）；首次登录权限事实来源 |
| user-department | 多对多部门归属由关系表表达并保留，个人资料变更不得覆盖 |
| user-team | 多对多团队归属由关系表表达并保留，个人资料变更不得覆盖 |
| department | 部门事实与负责人（`crt` 判据），本模块不持有 |
| team | 团队事实与负责人（`crt` 判据），本模块不持有 |

说明：`user.story.roster-write`、`user.story.roster-list`、`user.story.activity-workload-pending` 的 Story 级依赖为空，因其行为不依赖其他模块事实；其余 Story 的依赖见 `draft.json`。

## 四、未决问题（原样保留，未擅自定值）

| 问题 | 保留位置 | 草稿中明确未定的内容 |
|---|---|---|
| Q-42 登录与凭据形式未规定 | 模块级 `pending_questions`；user.story.password-self、user.story.logout-session、user.story.login-authorization | 凭据形式、验证方式、令牌机制、改密后的会话处理与初始管理员引导方式均未写入验收，仅落实「核验本人身份」「退出后原凭据不可用」等已确认行为 |
| Q-63 电话以外的用户基础信息范围 | 模块级；user.story.roster-write、user.story.roster-read、user.story.profile-view-edit | 除姓名、年龄、职位、MBTI、电话外不追加任何字段，验收不含必填、格式、唯一性要求 |
| Q-60 活跃度与工作量的统计口径 | 模块级；user.story.activity-workload-pending | 不选用任务完成率、日志数量或任何替代公式；口径未确认时展示「统计口径待定」，不生成虚构热力图或零值指标 |

未采纳的相关问题（归属其他模块，仅记录边界）：
- Q-45「管理端首页展示哪些统计」中的在岗人员数口径——展示归 frontend--admin-home，本模块只提供用户的 `DISABLED` 事实。
- Q-67 / Q-68「公司十大任务设置权限」——归 role-permission 与任务/首页范围，本模块不引入准入之外的管理端权限。

## 五、边界（明确不做）

1. 不恢复职称字段、职称枚举、职业序列或晋升通道结构；人员相关验收均要求不出现职称取值。
2. 不新增 AI 日志拆解或任何衍生表；人员管理与「我的」页不做日志拆解入口。
3. 不以单值部门 id 或团队 id 表达归属；归属一律经 user-department / user-team 关系表，本模块声明「多部门/多团队保留、不被覆盖为单值」与「个人信息变更不改变归属」。
4. 管理端准入名单的判定、前端准入行为与拒绝提示不在本模块立项，归 role-permission；本模块只提供「首次登录授权事实」，且不把准入名单当作全系统权限矩阵。
5. 不建立本模块独立的权限矩阵或资源后缀 Story，权限配置与准入判定全部引用 role-permission。
6. 不从后端改密能力反推前端改密入口；`frontend--field-profile` 未要求该入口，本模块不新增页面要求。
7. 管理端布局、导航分组、按钮与列表的公共视觉规范不在本模块立项，归 common。
8. 不声称覆盖管理端组织架构整页：本模块只承担 `frontend--admin-organization`「组织架构以树形结构呈现」中的人员身份与字段事实分段，树形上下级呈现、部门与团队节点、成员关系及团队部门归属推导由 department、team、user-department、user-team 负责。
9. 不创建 Task；草稿阶段不执行任何远端写操作，不修改共享 SPEC / README / 脚本，不 Git 暂存、提交或切换分支。（远端录入已于第 3 阶段经独立授权执行，见第七节。）

## 六、校验结果

- JSON 解析：通过（UTF-8 读取后 `ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；每 Story 含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`，无重复 Story key。
- `specs` 覆盖声明：4 项（`backend--user`、`frontend--admin-personnel`、`frontend--field-profile`、`frontend--admin-organization`）与全部 `sources[].spec` 实际取值集合完全一致，无多列、无漏列。
- backend--user 精确覆盖：9 / 9 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项、无多余引用。
- 其余被引用规格覆盖：`frontend--admin-personnel` 3 / 3、`frontend--field-profile` 7 / 7、`frontend--admin-organization` 1 / 1（仅 `user.story.roster-read` 的人员事实分段，已在 review 声明不覆盖整页）；`frontend--admin-shell` 本模块 Story 级 0 引用（按第 4 点移交 role-permission）。
- `user.story.roster-read` 验收条目 6 条，覆盖用户字段事实、查看放行、非管理员改他人被拒、多部门多团队保留、个人信息变更不覆盖归属、组织树人员分段不构造职称层级。
- `sources` 中的 spec 与 Requirement 精确名均取自现存主规格文件，未使用模板占位或猜测 ID。
- 待父代理审查：Story 粒度、Feature 划分、跨模块依赖，以及「管理端准入移交 role-permission」「组织树部门团队分段由四张关系/组织表模块承担」是否需在对应模块草稿中登记反向条目。

## 七、真实远端录入结果（第 3 阶段，已授权）

执行命令（父代理授权，逐字使用）：
`python -B openspec/codearts/scripts/codearts_req.py ensure --draft openspec/codearts/modules/user/draft.json --apply`
回读命令：`python -B openspec/codearts/scripts/codearts_req.py verify --checkpoint openspec/codearts/modules/user/remote.json`
checkpoint：`openspec/codearts/modules/user/remote.json`（`schema_version=2`，`module_key=user`，`project_id=63a38a7675b34b5a8dfec42659837fe6`，`updated_at=2026-10-10T10:21:47+00:00`）

### 7.1 分类模块（真实 ID）

| 项 | 值 |
|---|---|
| 模块中文名（官方规则归一后） | 用户 |
| `display_name` | 用户 |
| 分类 `module_id` | **6020448** |
| 模块 state | `verified`（`verified_at=2026-10-10T10:21:18+00:00`，`problems` 为空） |
| 远端 description | `用户 / backend--user, frontend--admin-personnel, frontend--field-profile, frontend--admin-organization` |
| 父模块 | `parent_module_id=null`（顶层分类） |

### 7.2 各层真实 ID 与计数

| 层级 | tracker | 数量 | 真实 ID |
|---|---|---|---|
| Epic | 5 | 1 | `user.epic` = **71163316**「用户业务表模块」 |
| Feature | 6 | 3 | `user.feature.identity` = **71163319**；`user.feature.profile` = **71163337**；`user.feature.session` = **71163349** |
| Story | 7 | 10 | `roster-write`=**71163322**、`roster-list`=**71163325**、`roster-read`=**71163328**、`phone-text`=**71163331**、`position-facts`=**71163334**、`profile-view-edit`=**71163339**、`activity-workload-pending`=**71163342**、`password-self`=**71163345**、`logout-session`=**71163352**、`login-authorization`=**71163354** |

合计 **14** 个工作项（1 Epic + 3 Feature + 10 Story），与 `verify` 返回的 14 项一一对应。

层级严格性：每个 Feature 的 `parent_issue.id` 均为 Epic 71163316；每个 Story 的 `parent_issue.id` 为其所属 Feature（identity→71163319，profile→71163337，session→71163349）。未创建 Task（tracker 2）或 Bug（tracker 3）；未设置 assignee、迭代（`iteration=null`）或期限（`begin_time`/`end_time` 为空）。

### 7.3 各层验证结果

- `verify --checkpoint` 退出码 **0**。
- 逐项结果：Epic 1/1、Feature 3/3、Story 10/10，共 **14/14 `verified`**，`problems` 全为空数组，无 `created_unverified`、无 `unknown_outcome`、无 `conflict`、无重复 source key。
- 回读比对项：`tracker.id`、`parent_issue.id`、`module.id=6020448`、`name`、完整 `description` 均与草稿期望一致；描述中 `来源标识` 与 `覆盖 Requirement`（`spec :: Requirement`）渲染正确，规格链接为可点击 `<a href>` 且未被二次转义。
- 未出现既有项冲突，未发生盲重建，未修改共享脚本，未触碰其他项目。

### 7.4 本阶段未做与保留事项

- **未写任何 SPEC**：`backend--user` / 各 `frontend--` 主规格的 `## CodeArts 关联` 关联区本轮不写入，真实详情 URL 等待用户提供样本确认路由后统一处理（工具 `DETAIL_ROUTE_TEMPLATE=None`，拒绝构造推测链接；CHECKPOINT 中 `url` 字段为空）。
- 共享前端 SPEC 的关联条目交由后续唯一整合代理串行写入。
- 未决事项原样保留：**Q-42**（随 `password-self` / `logout-session` / `login-authorization`）、**Q-63**（随 `roster-write` / `roster-read` / `profile-view-edit`）、**Q-60**（随 `activity-workload-pending`），远端描述中已写入「待确认事项（未定值）」，未擅自定值。
- 跨模块依赖以模块 key 写入远端描述（如 `role-permission`、`user-department`、`user-team`），未在远端创建其他模块的对象。

## 八、详情链接与 `backend--user` 关联区（第 4 阶段，本地追踪）

本阶段只做本地追踪链接与 SPEC 关联，**未调用 `ensure --apply`、未新建或更新任何 CodeArts 远端对象、未读凭据、未改配置、未 Git 提交、未新开子代理**。第七节记录的当时状态（URL 未确证、SPEC 未写）是上一阶段的真实历史，本阶段对其推进。

### 8.1 详情链接录入（真实 ID 逐值保留）

- 真实路由样本：用户提供的 Story `71163314` 详情 URL 为
  `https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163314`，
  据此 CLI 支持与 audit 已配置 `/task/detail/` 模板（`DETAIL_ROUTE_TEMPLATE = "projectman/scrum/{project_id}/task/detail/{issue_id}"`）。
- 录入方式：以 `importlib` 正确注册 `sys.modules` 加载 `openspec/codearts/scripts/codearts_req.py`，使用 `Checkpoint` 与
  `derive_detail_url(project_id, item.issue_id)` 逐条构造，再经 `Checkpoint.record_detail_url(source_key, url)` 落盘；
  **未手写 URL、未绕过校验**（工具按 URL 中的详情 ID 与该条真实 `issue_id` 精确一致校验）。
- 结果：**14 / 14** 个 `verified` 条目全部补上 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at`；
  `checkpoint.updated_at = 2026-10-10T11:05:37+00:00`。
- 逐值保留核对（脚本内比对）：顶层键集合、`modules` 整块、`items` 键集合均未变；每条既有字段（真实响应、`name`、`description`、`expected_description`、`tracker_id`、`parent_source_key`、`module_remote_name`、`issue_id`、`state`、`problems` 等）逐值相等；仅新增上述三键。结论 `problems: 无`，脚本退出码 0。
- URL 形态：`https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/<issue_id>`，与用户提供的真实样本同路由同项目。

### 8.2 `backend--user` 关联区（只写自己的后端 SPEC）

- 执行：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--user --owner user --write`
  → `[backend--user] appended（行 12，归属 user）`，`failures=0`（**未运行 `plan`**，避免共享快照抢写）。
- 关联行 **12 行**（1 Epic + 3 Feature + 8 Story）：
  - Epic `71163316`；Feature `71163319` / `71163337` / `71163349`；
  - Story `71163322` / `71163328` / `71163331` / `71163334` / `71163339` / `71163345` / `71163352` / `71163354`。
- 行只按已映射来源生成：未引用 `backend--user` 的 `user.story.roster-list`、`user.story.activity-workload-pending` 两条**未出现在关联区**（它们只来自前端规格），未擅自改覆盖归属、未新增 Story。
- Epic 行覆盖 `backend--user` 全部 9 个 Requirement，与第一节的 9 / 9 覆盖一致。

### 8.3 幂等与正文不变验证

| 检查 | 命令 / 方式 | 结果 |
|---|---|---|
| 首次写入 | `apply --spec backend--user --owner user --write` | `appended`，failures=0 |
| 幂等检查 | `check --spec backend--user` | `identical`，failures=0，退出码 0 |
| 二次写入 | `apply --spec backend--user --owner user --write` | `identical`，failures=0，退出码 0 |
| 正文逐字节不变 | 写入前备份原文件，与新文件做原始字节比对 | 原 7372 字节**是新文件的严格前缀**（`new[:7372] == orig`），差异起点恰为原文件末尾 `\r\n` 之后；CRLF 未被改写（137 = 118 + 新增行的 CRLF） |
| 代码围栏不变 | `code_fence_spans` 原文片段比对 | 前后均为 **0** 个围栏，片段列表相等 |
| 关联区唯一 | `real_footer_matches` | 命中 1 处，无重复追加 |
| 正文语义未动 | 改动仅在 `## CodeArts 关联` 之后 | 全部 Requirement / 场景 / 边界与依赖段落保持原样 |

### 8.4 本阶段文件清单与保留事项

- 修改文件（仅本模块与独占 SPEC）：`openspec/codearts/modules/user/remote.json`（补 14 条 `detail_url`）、
  `openspec/specs/backend--user/spec.md`（末尾追加 `## CodeArts 关联`）、`openspec/codearts/modules/user/review.md`（本节）。
- `openspec/codearts/modules/user/draft.json` **未改动**；已验收的草稿层级与远端 14 项层级/ID/状态**未改**。
- 临时脚本（录入用）用后即删，不留存。
- 共享前端 SPEC（`frontend--admin-personnel` / `frontend--field-profile` / `frontend--admin-organization` / `frontend--admin-shell`）的关联区由 audit 整合代理负责，**本模块未触碰**。
- 未决业务问题仍保留并可直接核对：**Q-42**（`password-self` / `logout-session` / `login-authorization`）、**Q-63**（`roster-write` / `roster-read` / `profile-view-edit`）、**Q-60**（`activity-workload-pending`）——远端描述中的「待确认事项（未定值）」与 `QUESTIONS.md` 正文均未改动。