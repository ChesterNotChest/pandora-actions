# Proposal

## Why

现有业务规格把多个表、页面及权限口径混在同一 capability 内，不便按表分工和后续详细化。本次在 `spec-odyssey` 分支建立八张指定表各自的模块职责、读写约束与跨表合同，为后续业务实现提供详细设计 SPEC，并把后端按表、前端按页面的粒度规则纳入代码风格规格。

## What Changes

- 新增八份 `backend--` 表规格，迁入指定表的字段、关系、职位与职称、权限配置、组织操作及报告规则。
- 在既有 `code-style` 中增加业务规格拆分规则；非业务规格不受按表或按页面的要求影响。
- 删除完全迁出的 `access-control`、`job-title`；从 `data-model`、`personnel-management`、`ai-insight` 移除已迁入新表规格的条款，清退任务规格中已吸收的关联人规则及组织页面中的归属推导细节；仍有效的页面内容保留。
- 本次不拆分或改名前端页面，不实施业务代码和数据库变更；未受本次答复直接影响的表规则及历史归档保留。
- 修正 pre-commit 把既有 capability 的新 delta 当成新增 capability 的判据，并验证实际提交的放行与拒绝路径。
- `QUESTIONS.md` 继续作为未决问题唯一台账，已答复或前提消失的条目删除，报告 JSON 继续待定；涉及的编号在本变更设计中列出。

- 按需求方最新答复补齐团队权威矩阵，明确部门老总只能修改、系统自动生成报告及职位层级判据；取消日志 AI 处理及对应实体、晋升层级结构。原文保存独立于报告失败。
- 保留「我的」页热力图与工作量展示，统计口径另行待定；任务进度计算依据的缺口留在台账。

## Capabilities

### New Capabilities

- `backend--task-user`: 任务—用户关系表。
- `backend--user`: 用户表及其职位、职称和人员生命周期。
- `backend--role-permission`: 职位—权限实体关系表和权限配置语义。
- `backend--ai-report`: AI 分析报告表、归属、日期粒度、报告触发和完整生成合同。
- `backend--department`: 部门表及部门的创建、负责人任命。
- `backend--user-department`: 用户—部门关系表。
- `backend--team`: 团队表及负责人、推导归属、创建范围。
- `backend--user-team`: 用户—团队关系表及团队成员加入。

### Modified Capabilities

- `code-style`: 增加业务规格粒度和迁移边界规则。
- `data-model`: 迁出八张表的条款，保留任务、日志及全局数据约定，清退取消的数据结构。
- `access-control`: 全部条款迁出，删除主规格。
- `job-title`: 表规则迁到用户，界面编辑规则迁到既有人员管理规格，删除主规格。
- `personnel-management`: 迁出人员和组织写操作，保留列表、组织树和职称下拉框等页面规则。
- `ai-insight`: 迁出报告归属、粒度、触发、模型输出与失败合同；保留页面呈现，清退已取消的日志处理。
- `journal`: 保留原文及任务引用，清退取消的展示依赖，明确报告失败不回滚保存。
- `home-dashboard`: 保留展开任务详情，清退取消的展示依赖。
- `profile`: 保留热力图与工作量展示，统计口径等待答复。
- `procedure--spec-naming`: 替换失效的业务规则示例，命名约定不变。
- `task-management`: 清退已归入任务—用户关系表的多对多规则，可见属性改为引用；任务自身行为不变。

## Impact

调整 `openspec/specs/`、本变更规划文档、`QUESTIONS.md` 和此前修正的 `githooks/pre-commit`。本变更的任务完成只代表规格整理与钩子验证完成，后续业务 apply 须另列实现任务。依据为 `2026年10月9日原始需求与Q&A/原始需求与Q&A.md`、既有已确认主规格及其历史设计；不将当前实现的暂定值提升为需求。未受答复影响的表规则保持原文，权限矩阵保留仍有效的既有资源取值。
