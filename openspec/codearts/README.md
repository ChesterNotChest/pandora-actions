# CodeArts 需求初始化

项目：爱与正义的火箭队（`63a38a7675b34b5a8dfec42659837fe6`）。

目标：基于当前已确认的主规格建立业务表模块及 Epic → Feature → Story，Task 暂缓。每张业务表由独立 DSH 代理负责；主代理负责协调、审查、验收和 Git 提交。关联规范见 [standard--codearts-traceability](../specs/standard--codearts-traceability/spec.md)。

## 仓库里有什么、缓存里有什么

仓库**只提交**可读的轻量资料，避免把过程稿和一次性证据变成版本库内容：

- [`manifest.json`](manifest.json)：12 模块 / 205 工作项的永久映射（source key、真实 ID、tracker、父级、模块、名称）与来源 SPEC Requirement，schema_version=1。
- [`inventory.md`](inventory.md)：交付状态、真实模块 ID 表、范围与未决事项、验收证据。
- [`modules/README.md`](modules/README.md)：各模块审查结论与未决范围的精简说明。
- [`audit/`](audit/)：只读核验与关联区工具及其测试。
- [`planning/`](planning/)：四周整组走向的轻量排期与规划工具。

完整 `draft.json` / `remote.json` checkpoint / API 响应 / 审计计划 / 实时验证与审查日志镜像在仓库根 `.cache/codearts/`（同构目录 + `CACHE-MANIFEST.json` 逐文件 SHA256，已 gitignore；位置可用 `CODEARTS_CACHE_DIR` 覆盖）。缓存是离线记录：缺失时工具只报告「未实时核验」，不声称完成。业务合同的唯一来源仍是 `openspec/specs/` 下的主 SPEC。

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
| common | 公共能力（非业务表） | 其余主规格 | 公共后端、跨页面前端、标准与流程，按实际职责组织；不虚构业务表 |

## 执行约束

- 每个业务表模块一个独立 DSH 代理；复杂模块可增加一个协作代理，明确各自文件所有权。
- 第一阶段仅生成模块草稿，审查通过后由同一模块代理负责远端录入及模块后端 SPEC 链接维护。
- 共享前端 SPEC 的链接由单独的整合任务串行写入；各模块提供关联条目，不同时修改同一个页面文件。
- 共享 CLI 支持由独立支持代理负责，所有录入使用相同的查重、结果记录和失败恢复机制。
- 既有已确认 SPEC 为业务合同来源，QUESTIONS.md 中未决/搁置项仍保留；不得恢复职称、晋升通道、AI 日志拆解或衍生表。
- CodeArts 初始化统一使用新建状态与中优先级作为管理默认值，不代表产品业务枚举或最终排期；请求不显式指定受派人、迭代或截止时间。平台实测默认将受派人设为当前创建者，该默认值不表示团队分工。
- 不创建 Task，不删除已有远端对象；同名或同一来源需求须核对后复用，遇写入返回不明确先查询而非盲重试。
- CodeArts 描述须包含来源 SPEC、Requirement 与验收条件；跨模块依赖与未决事项单独记录。
- 反向引用链接固定到共同基线的提交（见支持脚本 `DEFAULT_REPO_URL`），不用会移动的分支名。

## 产物约定

模块草稿（`draft.json`）与真实 checkpoint（`remote.json`）按模块写入 `.cache/codearts/modules/<模块键>/`；仓库只从它们派生 `manifest.json`。草稿结构为 `schema_version` / `module_key` / `module_name` / `specs` / `dependencies` / `pending_questions` / `epic`；`epic.features[].stories[]` 的每个 Story 带 `key` / `name` / `description` / `acceptance` / `sources[{spec, requirements}]` / `dependencies` / `pending_questions`（完整实例见缓存镜像）。

每条主规格 Requirement 至少由一个 Story 的 sources 覆盖，Story 验收应涵盖相关场景；一个行为可覆盖多个 Requirement。前端按具体行为归属，公共呈现交给 common；不为每个字段机械建 Story。未决事项写入相关 Story 的 pending_questions，并在描述明确已确认范围与待确认部分，不擅自定值。

派生与校验：

```powershell
python -B openspec/codearts/scripts/manifest_store.py build --source-revision <40 位提交>   # 从缓存重建清单
python -B openspec/codearts/scripts/manifest_store.py check                                # 结构 + SPEC 覆盖
python -B openspec/codearts/audit/verify.py --require-remote --strict                      # 严格验收（读缓存）
```

## 验收要求

核对全部主规格的要求覆盖、模块归属、父子类型、远端模块分类和重复项；回读每个录入对象核对描述与来源。SPEC 使用真实详情链接，并核对 CodeArts 的反向规格引用。最终交付模块清单、需求链接、未决事项和验收结果。