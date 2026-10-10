# ai-report（AI分析报告）模块草稿审查

- 模块：`ai-report` / AI分析报告（业务表模块，Epic `ai-report.epic`）
- 阶段：第一阶段，仅本地草稿（`draft.json`）。未执行任何远端写操作；未修改共享 SPEC／README／脚本；未 Git 暂存、提交或切换分支；未改认证；未新开子代理。
- 主规格：`openspec/specs/backend--ai-report/spec.md`（全部 Requirement）、`openspec/specs/frontend--field-ai/spec.md`（全页）
- 最终结构：1 Epic、**5 Feature、11 Story**。
- 业务来源：仅使用已确认 OpenSpec；未据实现或原型猜业务。Q-43 的具体 JSON 键、Q-64 分母与窗口等未决项一律保留，不写实现暂定值。

## 一、最终结构

| Feature | Story | Story 性质 |
|---|---|---|
| 报告记录与人日唯一写入 | `record-granularity` | 记录标识/内容/持有者/日期 + 用户加日期唯一 + 经校验整体写入（合并 3 条 Requirement） |
| 系统触发与输入上下文 | `system-triggered` | 日志原文保存后系统自动触发（调用主体为系统） |
| | `saved-source-context` | 只读已保存原文 + 个人信息上下文；报告生成或报告写入失败不回滚已保存原文、原文保存失败不触发报告；持有者取自被分析用户 |
| | `generate-three-sections` | **前后端联合**：生成画像/近期建议/职业规划建议 + 页面三板块呈现 |
| 模型输出合同与失败约束 | `model-json-once` | 一次性 JSON、固定键集合、清晰简短（保留 Q-43） |
| | `external-no-fallback` | 外部大模型服务 + 不降级、禁止旁路（保留 Q-51、Q-59） |
| | `stale-result` | 过时结果不覆盖新原文对应的报告 |
| 报告读取与可见范围 | `read-permission` | airp view 矩阵判定 + 缺席/拦截/失败可区分 |
| AI 分析页面呈现 | `page-objective-data` | 客观数据（任务时间状态、日志记录；分子仅 closed，保留 Q-64） |
| | `page-reader` | 三板块摘要预览、独立展开、统一阅读层级（合并 2 条 Requirement） |
| | `page-no-fabrication` | 预览与排版不编造分析内容 |

合并说明（按能力，不按字段机械拆）：
- `record-granularity` 把「报告字段与持有者」「人日唯一粒度」「经校验后整体写入」合成同一张表的数据合同，唯一键、并发与更新保身份同属一个可验收行为。
- `generate-three-sections` 是同一前后端业务行为的联合 Story：后端生成三类分析内容、前端以三个板块呈现，sources 同时引用两份主规格，不重复建两条需求项。
- `page-reader` 合并「默认摘要并独立展开全文」与「全文统一且可完整阅读的层级」，同属阅读交互。
- 客观数据区域不重复 `task`／`journal` 的数据合同，仅引用完成率分子口径与页面呈现责任。

## 二、backend--ai-report Requirement → Story 精确覆盖

| # | Requirement（精确名） | 覆盖 Story | 场景落点（验收条） |
|---|---|---|---|
| 1 | AI 分析报告记录内容与持有者 | `ai-report.story.record-granularity` | 读取报告可识别标识、内容、被分析用户与日期 |
| 2 | AI 分析报告以用户加日期为粒度 | `ai-report.story.record-granularity` | 每人每天一份；当天首次新建；当天再次编辑已有 |
| 3 | 分析结果的可见范围由权限矩阵决定 | `ai-report.story.read-permission` | 本人可见；依矩阵放行；上级不因上下级自动可见 |
| 4 | 由日志与个人信息生成画像与建议 | `ai-report.story.generate-three-sections` | 生成画像与建议；MBTI 与年龄职位同作上下文；建议随近期数据调整 |
| 5 | 触发时机为日志变动之后 | `ai-report.story.system-triggered` | 新增日志自动触发；编辑当天日志自动重跑；调用主体为系统 |
| 6 | 报告生成读取已保存的日志原文 | `ai-report.story.saved-source-context` | 原文保存先于模型调用；模型失败保留原文；持有者来自被分析用户 |
| 7 | 模型输出为一次性 JSON，键为固定集合 | `ai-report.story.model-json-once` | 键在固定集合内；单次返回；清晰简短（Q-43 保留） |
| 8 | 分析由外部大模型服务完成 | `ai-report.story.external-no-fallback` | 分析调用外部服务产出，非本地规则模拟 |
| 9 | 不降级，禁止旁路 | `ai-report.story.external-no-fallback` | 服务不可用抛异常；不存在模拟实现 |
| 10 | 报告内容经校验后整体写入 | `ai-report.story.record-granularity` | 不合格输出不写入；当天更新保留身份；并发保持人日唯一；固定键集合内容以 Q-43 待裁决，仅核对「键取自预先固定的集合」，不以暂定键名为验收事实 |
| 11 | 报告读取显式区分缺席与失败 | `ai-report.story.read-permission` | 当天没有报告；访问被拦截；三态可区分 |
| 12 | 报告更新只采用当前已保存原文 | `ai-report.story.stale-result` | 较早分析晚到；过时结果不写为当前报告 |

覆盖结论：backend--ai-report 全部 **12/12** 条 Requirement 进入 `sources`，`uncovered=[]`、`phantom=[]`；每条 Requirement 的全部 Scenario 均有对应验收条，无场景减少。

## 三、前端相关页面行为 → Story 覆盖

| 主规格 | Requirement（精确名） | 覆盖 Story | 覆盖范围 |
|---|---|---|---|
| frontend--field-ai | 呈现客观数据 | `ai-report.story.page-objective-data` | 卡片/图表呈现任务时间状态与日志记录；数据来自既有记录 |
| frontend--field-ai | 分析结果分为三个独立板块 | `ai-report.story.generate-three-sections` | 三板块标题与各自内容，与后端生成行为联合 |
| frontend--field-ai | 默认摘要并独立展开全文 | `ai-report.story.page-reader` | 初始摘要；多板块同时展开；独立收起 |
| frontend--field-ai | 全文采用统一且可完整阅读的层级 | `ai-report.story.page-reader` | 已有层级呈现；纯文本与长内容可滚动读完 |
| frontend--field-ai | 预览与排版不编造分析内容 | `ai-report.story.page-no-fabrication` | 摘要来自原文片段；输出结构不足先说明不新增字段 |

覆盖结论：frontend--field-ai 全部 **5/5** 条 Requirement 进入 `sources`，`uncovered=[]`、`phantom=[]`；本页全页归本模块，不重复公共体验。

## 四、未决问题

| 问题 | 处理 | 落点 |
|---|---|---|
| Q-43 AI 输出的固定键集合未列举（历史暂定 `portrait` / `recentAdvice` / `careerAdvice`） | 保留未决，不写成已确认合同，不采用实现暂定键名；`record-granularity` 只确认「键取自预先固定的集合、集合外的键不写入」，不把暂定键名当验收事实 | 模块级；`ai-report.story.record-granularity`、`ai-report.story.model-json-once` |
| Q-51 AI 凭据未注入部署目标 | 保留未决；规格「不降级」行为正确，部署目标可能「看得到旧报告、生成不出新报告」，不引入本地兜底 | 模块级；`ai-report.story.external-no-fallback` |
| Q-59 第 6 项「服务端不外联」vs「外部分析服务」 | 保留未决，不据此改变「不降级、禁止旁路」已确认约束 | 模块级；`ai-report.story.external-no-fallback` |
| Q-64 任务完成率的统计分母与日期窗口 | 保留未决；分子仅取 `backend--task` 已关闭状态合同，不自行选定分母或日期过滤公式；来源旧注释的「已关闭占比」不构成完整公式 | 模块级；`ai-report.story.page-objective-data` |

未决问题在 Story 描述中已区分「已确认范围」与「待确认部分」，未擅自定值；其余 Q-44／Q-56／Q-60／Q-61／Q-62／Q-63／Q-66 等分属 task／journal／user／profile／goal 等模块，不在本模块。

## 五、边界与依赖

- 模块依赖 key：`journal`（已保存原文输入与原文保存事务边界）、`user`（被分析用户身份与年龄/职位/MBTI 个人上下文）、`role-permission`（airp 的 view／edit 矩阵与系统调用主体约束）、`task`（客观数据中任务时间、状态与完成率分子合同）、`common`（全局逻辑删除约定）。
- 跨表协作以模块 key 表达，不复制其他模块的 Story，不为同一需求项重复创建需求。
- 明确不做：恢复职称、晋升通道；AI 日志拆解或衍生表；为「职业规划建议」板块改名为已废除的晋升通道，或因废除晋升通道而删除该报告板块。
- 报告板块保留：个人画像、近期建议、职业规划建议三板块清晰简短，内容来自模型真实产出，前端不编造、不新增后端字段或额外摘要调用。
- 不改认证机制；CodeArts 远端初始化统一使用新建状态与中优先级管理默认值，不代表业务枚举；不自动分配人员、迭代、截止时间。

## 六、远端初始化结果（第一阶段录入）

执行：`python -B openspec/codearts/scripts/codearts_req.py ensure --draft .../draft.json --apply`，随后 `verify --checkpoint .../remote.json`。

- 项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`），仅本模块。
- 远端分类（module）：**AI分析报告**，`module_id=6020456`，`state=verified`。
- 层级计数：Epic **1**、Feature **5**、Story **11**，共 **17** 个需求项；无 Task／Bug；无迭代、无期限。
- Epic：`ai-report.epic` → **71163458**（tracker 5 = Epic）。
- Feature（tracker 6 = Feature，均直属 Epic 71163458）：
  - `ai-report.feature.record` → **71163463**
  - `ai-report.feature.generation` → **71163471**
  - `ai-report.feature.model-contract` → **71163486**
  - `ai-report.feature.read` → **71163503**
  - `ai-report.feature.page` → **71163507**
- Story（tracker 7 = Story，均直属各 Feature）：
  - `ai-report.story.record-granularity` → **71163467**（← feature.record）
  - `ai-report.story.system-triggered` → **71163476**（← feature.generation）
  - `ai-report.story.saved-source-context` → **71163480**（← feature.generation）
  - `ai-report.story.generate-three-sections` → **71163482**（← feature.generation）
  - `ai-report.story.model-json-once` → **71163492**（← feature.model-contract）
  - `ai-report.story.external-no-fallback` → **71163495**（← feature.model-contract）
  - `ai-report.story.stale-result` → **71163500**（← feature.model-contract）
  - `ai-report.story.read-permission` → **71163505**（← feature.read）
  - `ai-report.story.page-objective-data` → **71163509**（← feature.page）
  - `ai-report.story.page-reader` → **71163511**（← feature.page）
  - `ai-report.story.page-no-fabrication` → **71163513**（← feature.page）
- 核验结果：`verify` 回读 **17/17** 全部 `state=verified`、`problems=[]`；无 `unknown_outcome`、无 conflict、无未 verified 项、无 API 失败；未发生盲重试。
- 受派人：未显式指定；API 默认将 `assigned_user` 记为当前创建者 `ChesterNotChest`，此为平台默认而非业务指派，需在验收中如实区分；未设置迭代与截止时间。
- 描述核对：远端描述包含来源标识、来源规格链接、覆盖 Requirement、验收条件、跨模块依赖与待确认事项；三个报告板块、Q-43／Q-51／Q-59／Q-64 均已写入对应 Story。

## 八、追踪链接与后端 SPEC 关联（本阶段完成）

本阶段仅本地追踪与关联，未调用 `ensure --apply`，未新建／更新任何 CodeArts 远端对象，未读凭据、未改配置、未 Git 提交、未新开子代理。

**详情链接（`remote.json`）**
- 详情路由样本（用户提供）：`.../projectman/scrum/<project_id>/task/detail/71163314`；脚本模板已配置为该真实路由。
- 通过 `importlib` 加载 `codearts_req.py`（`sys.modules["codearts_req"]` 正确注册）→ `Checkpoint` → `derive_detail_url(project_id, issue_id)` → `Checkpoint.record_detail_url(source_key, url)` 落盘，未手写绕过校验。
- **URL 项数量：17/17**（全部 `verified` 条目），每项 `detail_url`、`detail_url_issue_id`、`detail_url_checked_at` 由工具写入；逐条 `validate_detail_url(project_id, issue_id)` 通过，无失败。
- 逐值保留核对：`business_content_unchanged=True`（除新增 detail_url 三字段与顶层 `updated_at` 外，真实响应／描述／ID／状态／父子关系完全一致）、`ids_and_states_unchanged=True`；`remote.json` 更新时间 `2026-10-10T11:09:18+00:00`。

**后端 SPEC 关联区（`backend--ai-report`）**
- 命令：`python -B openspec/codearts/audit/assoc_footer.py apply --spec backend--ai-report --owner ai-report --write`（未运行 `plan`，避免共享快照抢写）。
- 结果：`appended`，归属 `ai-report`，**关联行数量 13**（Epic 1 + Feature 4 + Story 8；仅含映射到 backend--ai-report 的来源，页面 Feature／Story 4 项只映射 frontend--field-ai，不在本表关联区，由 audit 的共享前端关联负责）。
- 全部链接为真实 `/task/detail/<issue_id>` 路由，ID 与 `remote.json` 完全一致；未擅自改覆盖归属、未新增 Story。

**幂等与正文保护**
- `check`：`state=identical`、`rows=13`、`blockers=[]`、`failures=0`。
- 二次 `apply`：`identical`，无重复行、无追加；两次落盘 SHA256 相同（`5918C816…0F4FB`）。
- 原正文完全不变：`body_preserved_prefix=True`（追加前内容为落盘后内容前缀）、Requirement 仍 **12** 条、代码围栏数追加前后均为 **0**，未改历史阶段记录。

**本阶段修改文件清单**
- `openspec/codearts/modules/ai-report/remote.json`（补 17 项 `detail_url` 及核对时间）
- `openspec/specs/backend--ai-report/spec.md`（末尾新增 `## CodeArts 关联` 区，13 行）
- `openspec/codearts/modules/ai-report/review.md`（本记录）

**未决业务问题仍保留**：Q-43（JSON 固定键集合）、Q-51（部署目标 AI 凭据）、Q-59 第 6 项（服务端不外联 vs 外部分析服务）、Q-64（任务完成率分母与日期窗口）；三个报告板块与「不降级、禁止旁路」约束均未改动。

## 九、遗留缺口（待后续派发）

1. ~~远端录入与 ID 回填~~ 已完成：`remote.json` 已写入真实 `module_id`／`issue_id` 并回读核验。
2. ~~`backend--ai-report` 末尾 `## CodeArts 关联` 区~~ 已完成：13 行真实详情链接与覆盖范围，`check`／二次 `apply` 均 `identical`。
3. `frontend--field-ai` 关联条目由共享页面关联区串行整合任务写入，本模块不碰共享前端 SPEC。
4. Q-43 固定键集合裁决后，需回填 `model-json-once` 的确认键名并同步远端描述与关联覆盖。