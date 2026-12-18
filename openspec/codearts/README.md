# CodeArts 需求追踪（维护说明）

项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`）。

2026-10-16 规格归并后，彼时本地来源覆盖 48 份主规格、318 条 Requirement；业务分工见 [规格索引](../README.md)，旧来源到现行条款的兼容映射见 [spec-migrations.json](spec-migrations.json)。该批次只迁移本地规格与 `manifest.json` 的来源，未改远端对象或固定提交上的反链。下述 49 份 / 319 条及实时回读结论属于先前同步快照，不代表后续规格已验收。

需求初始化与 **43ab430c 同步**已完成：12 个分类模块 / 217 个工作项（12 Epic + 59 Feature + 146 Story）已真实录入，49 份主规格的 319 条 Requirement 全部映射，双向关联（主 SPEC 关联区 ↔ 工作项描述反链）已建立。相对初始化批次（12 Epic + 56 Feature + 137 Story / 44 份 SPEC / 243 条 Requirement），本轮只增不删：新建 12 项、改写 205 项、迁移 1 项。**这些是快照，不是永久上限**：工具默认只校验与规模无关的结构与覆盖契约，规模要按快照核对时显式传期望或冻结基线（见下）。本目录保留**日常维护**需要的轻量清单、说明和共享工具；初始化批次的一次性过程记录与一次性迁移工具已移出跟踪，只留在本地忽略缓存。关联规范见 [standard--codearts-traceability](../specs/standard--codearts-traceability/spec.md)。

## 仓库里有什么、缓存里有什么

仓库**只提交**可读的轻量资料与可复用的共享工具：

- [`manifest.json`](manifest.json)：工作项永久映射（source key、真实 ID、tracker、父级、模块、名称）与来源 SPEC Requirement，schema_version=1；最新规模以清单和实时回读为准。**不要把 ID 映射当草稿手工改写**。
- [`spec-migrations.json`](spec-migrations.json)：明确登记旧规格、旧条款到当前落点；兼容读取历史证据，不覆盖旧缓存或将离线结果视为实时回读。
- [`inventory.md`](inventory.md)：交付状态、真实模块 ID 表、范围与未决事项、验收证据入口。
- [`modules/README.md`](modules/README.md)：各模块审查结论与未决范围的精简说明。
- [`audit/`](audit/)：只读核验（`verify.py`）与主 SPEC 关联区维护工具（`assoc_footer.py`）及其离线测试。
- [`planning/`](planning/)：轻量排期（`schedule/schedule-draft.json`）与规划工具（`plan_tool.py`）、规划只读验收（`verify_live.py`）。
- [`scripts/`](scripts/)：共享 CLI（录入/回读 `codearts_req.py`）与永久映射维护（`manifest_store.py`）。

完整 `draft.json` / `remote.json` checkpoint / API 响应 / 审计计划 / 实时验证与审查日志镜像在仓库根 `.cache/codearts/`（同构目录 + `CACHE-MANIFEST.json` 逐文件 SHA256，已 gitignore；位置可用 `CODEARTS_CACHE_DIR` 覆盖）。缓存是离线记录：缺失时工具只报告「未实时核验」，不声称完成。业务合同的唯一来源仍是 `openspec/specs/` 下的主 SPEC。

## 日常维护入口

以下命令均为离线或只读；写远端只在明确需要时手工执行。

```powershell
python -B openspec/codearts/scripts/manifest_store.py check             # 清单结构 + 当前 SPEC 覆盖（最常用，离线）
python -B openspec/codearts/scripts/manifest_store.py check --lenient   # 同上，另跳过模块登记表一致性
python -B openspec/codearts/scripts/manifest_store.py check --expect-profile initialization-items  # 额外按历史快照核对规模
python -B openspec/codearts/scripts/manifest_store.py freeze --out .cache/codearts/baseline-<日期>.json  # 冻结本次基线
python -B openspec/codearts/scripts/manifest_store.py check --baseline .cache/codearts/baseline-<日期>.json  # 与冻结基线逐项比对
python -B openspec/codearts/audit/verify.py --no-cache                  # 只读仓库：缺证据只报「未实时核验」
python -B openspec/codearts/audit/verify.py --no-cache --manifest-baseline .cache/codearts/baseline-<日期>.json
python -B openspec/codearts/audit/verify.py --require-remote --strict   # 严格验收（读缓存 checkpoint）
python -B openspec/codearts/audit/assoc_footer.py check                 # 主 SPEC 关联区与工作项链接比对
python -B openspec/codearts/planning/api/plan_tool.py status            # 只读：规划列表与期望树规模
python -B openspec/codearts/planning/verify_live.py                     # 只读：两个规划、12 个 Epic 日期与非日期字段

# 离线测试（不触网、不写远端、不改本机 KooCLI 缓存）
python -B openspec/codearts/scripts/tests/test_codearts_req.py
python -B openspec/codearts/scripts/tests/test_manifest_store.py
python -B openspec/codearts/audit/test_remote_stage.py
python -B openspec/codearts/audit/test_assoc_footer.py
python -B openspec/codearts/planning/api/tests/test_plan_tool.py
```

**计数不是永久契约**：`check` 默认只校验 ID 唯一、层级闭合、模块↔Epic、每级齐全与
**当前 SPEC inventory 完整覆盖**（有新增 SPEC 未录入会 FAIL，不会因为"条数随便"而通过）；
`12/205/44/243` 只在 `--expect-profile` 或 `--baseline` 显式给出时才比对（当前 217 项按初始化快照核对必须失败）。
规划侧同理：`plan_tool` 默认只校验层级完整性，规模要按 `INITIALIZATION_COUNTS` 之类的冻结快照显式核对。
`freeze` 产出的基线是"每次冻结"的完整性凭据，放在 `.cache/`（已 gitignore，不进版本库）；43ab430c 同步后的冻结基线是 `.cache/codearts/baseline-history/after-43ab430c.json`。

需要有意重建永久映射时（例如 SPEC 覆盖确实变化后）：

```powershell
python -B openspec/codearts/scripts/manifest_store.py build --source-revision <40 位提交>   # 从缓存重建 manifest.json：会重写映射，先确认变更意图
```

## 历史/一次性操作（原件只在本地缓存）

下列内容属于已经结束的初始化批次，仓库不再跟踪其一次性工具；原件**按原相对路径**保留在 `.cache/codearts/tool-retirement/`（已 gitignore：未提交、不随克隆分发，团队默认不可见），逐文件 SHA256、恢复方法与可复现运行方式见该目录的 `README.md` 与 `RECOVERY-MANIFEST.json`：

| 历史操作 | 迁出内容 | 现状 |
|---|---|---|
| 旧分支反链 → 固定提交迁移（205 项） | `scripts/stabilize_links.py` + `scripts/tests/test_stabilize_links.py` | 已完成并只读核验（205/205）；**不要重跑写路径**，只读子命令可从缓存运行 |
| 初始化批次责任登记与阶段长叙述 | 原 `agents.md` | 已完成；事实结论已并入 `manifest.json`、`inventory.md`、`modules/README.md` |

## 模块与责任

| 模块键 | 业务表 | 主规格 | 代理职责 |
|---|---|---|---|
| user | 用户 | backend--user | 身份、职位、人员生命周期、个人资料、登录与退出；人员页面与个人页面的相关行为 |
| task | 任务 | backend--task | 任务字段、来源、审核状态机、起始层配置、终止、任务列表详情和日历呈现 |
| journal | 日志 | backend--journal | 逐日原文、当天重写、历史只读、查询、原文保存与报告调用隔离、日志页面 |
| goal | 目标 | backend--goal | 目标数据与读写合同、公司目标区域；接入未决内容明确保留 |
| task-user | 任务—用户关系 | backend--task-user | 关联记录、关联人权限事实、个人关联任务及关联人的页面交互 |
| department | 部门 | backend--department | 部门及负责人管理，组织页面的部门行为 |
| user-department | 用户—部门关系 | backend--user-department | 多对多归属，组织页面的部门成员关系 |
| team | 团队 | backend--team | 团队及负责人管理，组织页面的团队行为 |
| user-team | 用户—团队关系 | backend--user-team | 多对多团队成员关系，组织页面的团队成员行为 |
| role-permission | 职位—权限实体关系 | backend--role-permission | 权限实体、权威矩阵、跨表授权配置、管理端准入；不重复创建各业务模块的具体操作 Story |
| ai-report | AI 分析报告 | backend--ai-report | 报告生成、读取、失败行为，AI 页面及未决报告 JSON |
| audit-log | 操作审计 | backend--admin-audit-log | 业务写入审计、查询与统计，以及管理端系统日志页面 |
| comment | 评论 | backend--comment | 评论记录、目标继承授权、分页与任务和日志评论交互 |
| daily-item | 每日事项 | backend--daily-item | 本人事项的读写、时间处理和首页月历交互 |
| notification | 通知 | backend--notification | 事件投递、个人收件关系、权限和通知中心交互 |
| tag | 标签 | backend--tag | 共享标签定义、创始人管理及变更传播 |
| tag-target | 标签目标关系 | backend--tag-target | 任务和日志的有序标记、编辑资格与页面交互 |
| task-history | 任务历史 | backend--task-history | 任务版本记录、管理员访问和历史恢复 |
| customer | 客户 | backend--customer | 客户基础资料、权限裁剪及 App 客户列表与详情；会员和关联能力另行同步 |
| membership | 会员定义 | backend--membership | 会员名称与权益定义、创始人目录管理 |
| customer-membership | 客户会员关系 | backend--customer-membership | 客户会员合同、历史分页及授权投影 |
| customer-task | 客户任务关系 | backend--customer-task | 任务客户绑定、双重资格和授权候选读取 |
| customer-user | 客户用户授权 | backend--customer-user | 创始人维护客户人员授权和五项字段范围 |
| employee-contract | 劳动合同 | backend--employee-contract | 合同事实、受控附件、默认合同与到期提醒 |
| common | 公共能力（非业务表） | 其余主规格 | 公共后端、跨页面前端、标准与流程，按实际职责组织；不虚构业务表 |

## 维护约束

- 既有已确认 SPEC 为业务合同来源，`QUESTIONS.md` 中未决/搁置项仍保留；不得恢复职称、晋升通道、AI 日志拆解或衍生表。
- 新增需求沿用既有录入机制：同一 `codearts_req.py` 的查重、结果记录与失败恢复；不创建 Task，不删除已有远端对象；同名或同一来源需求须核对后复用；写入返回不明确时先查询，不盲重试。
- CodeArts 描述须包含来源 SPEC、Requirement 与验收条件；跨模块依赖与未决事项单独记录。
- 管理默认值（新建状态、中优先级、不显式指定受派人/迭代/截止时间）不代表产品业务枚举或团队分工；平台实测默认将受派人设为当前创建者。
- 反向引用链接固定到**不可移动的提交**，不用会移动的分支名：`codearts_req.py` 不再硬编码提交，`current_repo_url()` 默认从 `manifest.json` 的 `source_revision` 读取（当前为 `43ab430caab7581a6404d875cc646d751836ee6d`）；传入 `--repo-url` 可显式覆盖，manifest 缺失或 `source_revision` 非法时直接报错，不猜默认值。
- 跨模块横切覆盖与迁移 key 是**显式登记**而不是放宽校验：公共能力对业务表的横切聚合登记在 `audit/verify.py` 的 `CROSS_MODULE_AGGREGATES`（表所有权与全量覆盖仍属原模块），迁移后保留的历史 source key 登记在 `LEGACY_NODE_KEYS`；未登记的同名情形仍报 REVIEW。
- 初始化期的一次性派发约束（每业务表一个独立代理、共享前端 SPEC 串行写入、共享 CLI 支持代理）已随批次结束，过程记录在缓存。

## 产物约定

模块草稿（`draft.json`）与真实 checkpoint（`remote.json`）按模块写入 `.cache/codearts/modules/<模块键>/`；仓库只从它们派生 `manifest.json`。草稿结构为 `schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic`；`epic.features[].stories[]` 的每个 Story 带 `key` / `name` / `description` / `acceptance` / `sources[{spec, requirements}]` / `dependencies` / `pending_questions`（完整实例见缓存镜像）。

每条主规格 Requirement 至少由一个 Story 的 sources 覆盖，Story 验收应涵盖相关场景；一个行为可覆盖多个 Requirement。前端按具体行为归属，公共呈现交给 common；不为每个字段机械建 Story。未决事项写入相关 Story 的 pending_questions，并在描述明确已确认范围与待确认部分，不擅自定值。

历史 Story `task.story.source-derivation`（`71163464`）对应的旧来源分类已清退；清单以 `retired: true` 保留其 ID，关联说明明确退役，不计入当前 Requirement 覆盖。严格审计仅对这条已登记且带退役说明的历史项接受空验收和空 Requirement，仍核对其模块、父级、真实链接及远端回读；不得将该规则用于其他工作项。

## 验收要求

核对全部主规格的要求覆盖、模块归属、父子类型、远端模块分类和重复项；回读每个录入对象核对描述与来源。SPEC 使用真实详情链接，并核对 CodeArts 的反向规格引用。模块清单、需求链接、未决事项和验收结果见 [`inventory.md`](inventory.md) 与缓存报告。

2026-12-01 起按模块增量同步：`manifest.json` 的 `source_revision` 仍是历史同步批次的默认反链基线，不代表所有工作项当前反链均指向同一提交。已完成部分及其固定提交见 [同步记录](../changes/sync-codearts-current-specs/sync-log.md)；其余旧关联不自动代表现行需求已同步。
