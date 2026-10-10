# goal（目标）模块草稿审查

- 模块：`goal` / 目标（业务表模块，Epic `goal.epic`）
- 代理：目标模块代理 `98f0212e-c37d-471d-aaf7-a02d9a80acad`
- 阶段：第一阶段，仅本地草稿（`draft.json`）。未执行任何远端写操作，未修改共享 SPEC／README／脚本，未 Git 暂存或提交，未改动认证，未新开子代理。
- 主规格：`openspec/specs/backend--goal/spec.md`（全部 Requirement）、`openspec/specs/frontend--field-home/spec.md`（仅目标相关 Requirement）
- 结构：1 Epic、4 Feature、5 Story。

## 一、backend--goal Requirement → Story 覆盖

| # | Requirement（精确名） | 覆盖 Story | 场景落点 |
|---|---|---|---|
| 1 | 目标记录原文创建者编辑时间和状态 | `goal.story.record-persist` | 目标内容可识别；创建者不存在 |
| 2 | 目标编辑保留身份并记录时间 | `goal.story.create-edit-identity` | 修改原文；修改失败 |
| 3 | 目标读写采用目标资源权限 | `goal.story.goal-permission` | 普通员工读取；创始人编辑；老总编辑 |
| 4 | 公司十大动向使用目标记录 | `goal.story.trends-goal-source` | 编辑大动向内容 |

覆盖结论：`backend--goal` 全部 4 条 Requirement 均进入至少一个 Story 的 `sources`，且每条 Requirement 的全部 Scenario 都在对应 Story 的 `acceptance` 中有可核验条目。Story 按业务能力（记录合同、编辑身份与时间、权限判定、动向数据来源）拆分，未按目标字段机械拆分：目标 id、原文、创建者、最近编辑时间、状态五个字段合并在记录合同与编辑合同两条 Story 内表达。

## 二、前端相关页面行为 → Story 覆盖

| 主规格 | Requirement（精确名） | 覆盖 Story | 页面行为范围 |
|---|---|---|---|
| frontend--field-home | 主页四格固定标题与位置 | `goal.story.home-goal-blank` | 仅左上「公司十大目标」大标题与位置；「目标区域暂空」场景 |
| frontend--field-home | 主页摘要允许详情阅读 | `goal.story.home-goal-blank` | 仅目标部分：目标区域仍留空、不新增目标详情页面、不自动填入目标数据 |

归属说明：

- `frontend--field-home` 为共享单页面规格，本模块只承接与目标有关的两条 Requirement 中的目标部分；该规格的其余 Requirement（公司十大任务、相关任务、最近日志、任务就地展开、日志只读全文、主页只读）分别归 `task`、`task-user`、`journal` 模块，本模块不重复建 Story，也不重复公共体验。
- 「四格标题」场景涉及全部四格标题，本模块只就左上「公司十大目标」的可核验结果负责，其余三格标题落在对应模块的 Story。
- 后台编辑公司十大动向目前只由 `backend--goal` 的 `公司十大动向使用目标记录` 承载，未找到对应的管理端前端主规格条目；本轮不虚构管理端页面行为，仅以 `goal.story.trends-goal-source` 覆盖其后端数据来源与写入约束，管理端页面呈现留待父代理确认（见第五节）。

## 三、未决问题

| 问题 | 归属处理 | 落点 |
|---|---|---|
| Q-66 公司十大目标的数据定义与接入 | 保留搁置。主页左上标题保留、内容留空；不自行补接口、数据或展示机制，不以任务或假数据填充 | 模块级 `pending_questions`；`goal.story.home-goal-blank` 的 `pending_questions` |
| 未确认的选择、排序与展示 | 目标后端合同不定义展示十条的选取、排布与状态表现；确认前不定义选择、排序与展示机制 | `goal.story.trends-goal-source` 描述与验收已限定，未擅自定值 |

未决问题在相关 Story 的描述中已区分「已确认范围」与「待确认部分」，未擅自确定业务取值或验收结论。

## 四、边界与依赖

- 模块依赖 key：`user`（创建者身份存在性）、`role-permission`（`goal` 查看与增改配置、五职位放行与拦截）、`common`（`backend--data-model-common` 逻辑删除与多公司预留、`backend--data-access` 字段与仓储拆分）。
- 明确不做：套用任务审核状态或新增目标状态枚举；为公司十大动向另建公告实体表；把十大动向内容保存为任务或改写任务—用户关系；恢复职称、晋升通道、AI 日志拆解或衍生表；定义主页目标接入的数据、接口与展示机制。
- 权限：不改认证机制；目标读写判定引用 `role-permission`，创建者身份不带来额外写权限。
- 远端初始化默认：统一使用新建状态与中优先级作为管理默认值，不代表产品业务枚举或最终排期；不自动分配人员、迭代、截止时间。

## 五、遗留缺口（待父代理审查后派发）

1. 远端录入：Epic／Feature／Story 的 CodeArts 创建与 ID 回填（`remote.json`）。
2. `backend--goal` 末尾 `## CodeArts 关联` 区的真实详情链接写入。
3. `frontend--field-home` 的关联条目由共享页面关联区串行整合任务写入，本模块仅提供目标相关条目，避免与 task、journal 模块同时修改同一页面文件。
4. 管理端编辑十大动向的前端承载规格（页面行为归属）尚未在现有前端主规格中找到对应条目，需父代理确认是归入既有管理端规格还是标为未录入；本轮不虚构。
5. Q-66 解除前，主页目标区域保持空区，不安排任何目标数据接入的前端 Story。