# team（团队）模块草稿审查

- 模块键：`team`｜模块名：团队｜责任人（DSH 代理）：`9de95e8a-1f92-429e-a7fe-791099f4506c`
- 阶段：第一阶段，仅本地草稿（`draft.json`）。未执行任何远端写操作，未修改共享 SPEC／README／脚本，未 Git 暂存、提交或切换分支，未改动认证，未新开子代理。
- 主规格：`openspec/specs/backend--team/spec.md`
- 相关前端规格：`openspec/specs/frontend--admin-organization/spec.md`（仅组织树中的团队节点与归属推导行为）
- 业务合同来源：现有已确认 OpenSpec 主规格与 `QUESTIONS.md`，不以实现或原型反推业务。
- 产物：`openspec/codearts/modules/team/draft.json`、`openspec/codearts/modules/team/review.md`
- 规模：1 个 Epic、3 个 Feature、5 个 Story。

## 一、backend--team Requirement → Story 覆盖

| # | Requirement（精确名） | 覆盖 Story | 场景落点（是否被验收涵盖） |
|---|---|---|---|
| 1 | 团队记录标识名称与负责人 | `team.story.record-fields` | 团队有负责人（记录含 id／名称／负责人）；负责人引用有效用户（不存在即拒绝、原记录不变）——均涵盖 |
| 2 | 团队与部门之间没有硬关联 | `team.story.no-department-field` | 团队不持部门字段；团队归属由负责人推导（经 `user-department` 读负责人部门关系）——均涵盖 |
| 3 | 部门负责人创建团队并任命负责人 | `team.story.scoped-create-appoint` | 部门负责人创建团队（本级内创建并任命后团队存在）——涵盖；团队查看／增改引用 `role-permission` 的 `team` 配置亦写入该 Story 验收 |
| 4 | 组织架构的上下级越权 | `team.story.scoped-create-appoint` | 不得操作其它部门（跨出本级创建被拦截，不产生团队记录）——涵盖 |
| 5 | 团队模块提供组织关系推导事实 | `team.story.derivation-facts` | 团队归属由负责人决定；负责人多部门归属保持原事实（全部部门关系原样提供、不挑选、不写入部门字段）——均涵盖；「不用负责人字段替代成员关系」在验收中以成员事实来源核验 |

覆盖结论：backend--team 全部 5 条 Requirement 均进入至少一个 Story 的 `sources`，Requirement 的 8 个 Scenario 全部在对应 Story 的 `acceptance` 中有可核验条目，无错名、无漏项。Story 按业务能力（实体与归属、本级创建任命、组织树呈现）拆分，未按字段机械拆分；Requirement 2 与 5 的推导事实分别落在「记录层无硬关联」与「对外事实完整提供」两个不同能力上，不重复建 Story。

## 二、相关前端页面行为 → Story 覆盖

| 主规格 | Requirement（精确名） | 覆盖 Story | 页面行为范围 |
|---|---|---|---|
| frontend--admin-organization | 组织架构以树形结构呈现 | `team.story.org-tree-team-node` | 仅团队节点及其部门归属呈现：团队出现在树中，归属使用 team 模块推导结果，不构造部门硬包含团队；人员／部门／成员关系节点分别归 user、department、user-team |

页面归属说明：

- 组织架构是共享页面，本模块只承接其中团队节点与负责人推导结果的使用，不重复其他模块的节点数据 Story，也不重复树的公共布局与导航（归 `common`）。
- 「员工不能增改团队」等矩阵判定场景归 `role-permission` 模块；本模块只在 `team.story.scoped-create-appoint` 验收中要求「放行结果引用团队配置」，不自建权限矩阵或资源后缀 Story。
- 管理端首页「团队数」统计口径归 `frontend--admin-home`／Q-45 范围，本模块只提供团队事实，不承接该展示。

## 三、未决问题（原样保留，未擅自定值）

| 问题 | 归属处理 | 落点 |
|---|---|---|
| Q-47 团队负责人的任命前提（被任命负责人是否必须先是本部门成员） | 保留未决。模块级与 Story 级 `pending_questions` 均记录；描述中明确「本部门内」经人员关系表达，不把实现／原型「先加入部门再任命」当已确认规则，也不据此定验收取值；已确认部分仅为部门负责人只能在本级范围内创建与任命、跨本级被拦截 | 模块级 `pending_questions`；`team.story.scoped-create-appoint` |
| 负责人多部门时的具体展示方式（`backend--team` 与 `backend--user-department` 边界写明「留待后续详细化」，未列入 QUESTIONS.md，无 Q 编号） | 保留待详细化。本模块只要求向调用方提供全部部门关系、不挑选；树与接口的具体展示方式不自行确定，也不写死为单值 | `team.story.derivation-facts` 描述；模块级边界说明 |

未采纳的相关问题（归属其他模块，仅记录边界，不在本模块登记）：

- Q-42（登录与凭据形式）、Q-60／Q-63（用户统计口径与字段范围）、Q-61／Q-62／Q-64（任务口径）、Q-66—Q-69（目标与任务设置）、Q-52（客户端信任）、Q-48／Q-49（本机工具链与设备）——均不在团队表范围。
- Q-45 管理端首页统计中的「团队数」——指标展示归 `frontend--admin-home`，本模块只提供团队事实。
- Q-56／Q-58／Q-59 逐条清单——均为员工端页面、日历、公共设计语言与构建参数问题，与团队表行为无关。

未决问题在相关 Story 的描述中已明确「已确认范围」与「待确认部分」，未擅自定值。

## 四、边界与依赖

- 模块依赖 key：`user`（负责人必须是已存在用户）、`user-department`（团队部门归属与「本部门」范围、负责人多部门事实）、`department`（部门负责人身份与部门事实）、`user-team`（团队成员关系）、`role-permission`（`team` 查看／增改配置与放行判定）、`common`（`backend--data-model-common` 逻辑删除与多公司预留、组织树公共呈现）。
- 跨表协作一律以模块 key 表达，不在本模块重复创建其他模块的需求项：团队成员交 `user-team`；部门成员交 `user-department`；权限矩阵与准入判定交 `role-permission`。
- 团队无 `department_id` 硬关联：归属只经负责人及其用户—部门关系推导，负责人多部门时保留全部事实，不擅选一个。
- 明确不做：恢复职称字段或晋升通道结构；AI 日志拆解与任何衍生表；任务（Task）创建；为团队新增创建者列或部门列。
- 权限与流程：不改认证机制；CodeArts 远端初始化统一使用新建状态与中优先级的管理默认值，不代表业务枚举；不自动分配人员、迭代、截止时间；不删除已有远端对象。

## 五、校验结果

- JSON 解析：通过（`Get-Content -Raw | ConvertFrom-Json`）。
- 结构合规：`schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic.features.stories` 齐备；每 Story 含 `key` / `name` / `description` / `acceptance` / `sources` / `dependencies` / `pending_questions`。
- backend--team 精确覆盖：5 / 5 个 Requirement 名称均出现在某 Story 的 `sources[].requirements` 中，无错名、无漏项；8 个 Scenario 均有对应验收条目。
- frontend--admin-organization 覆盖：1 / 1 个 Requirement（组织架构以树形结构呈现）已覆盖，且仅承接团队相关行为。
- `sources` 中的 spec 与 Requirement 精确名均取自现存主规格文件，未使用模板占位或猜测 ID；未决事项 Q-47 原样保留。

## 六、遗留缺口（待父代理审查后派发）

1. 远端录入：Epic／Feature／Story 的 CodeArts 创建与 ID 回填（`remote.json`）。
2. `backend--team` 末尾 `## CodeArts 关联` 区的真实详情链接写入（本轮未修改共享 SPEC）。
3. `frontend--admin-organization` 为共享页面，其关联条目由共享页面关联区串行整合任务写入；本模块仅提供团队节点相关条目，不与其他模块同时修改同一页面文件。
4. Q-47 待需求方答复后，需复核 `team.story.scoped-create-appoint` 的越权判定与验收前提是否随之更新；答复前不改写为确定规则。