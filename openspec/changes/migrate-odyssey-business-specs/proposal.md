# Proposal

## Why

现有业务规格把多个表、页面及权限口径混在同一 capability 内，不便按表分工和后续详细化。本次在 `spec-odyssey` 分支建立八张指定表各自的模块职责、读写约束与跨表合同，为后续业务实现提供详细设计 SPEC，并把后端按表、前端按页面的粒度规则纳入代码风格规格。

## What Changes

- 新增八份 `backend--` 表规格，迁入指定表的字段、关系、职位与职称、权限配置、组织操作及报告规则。
- 在既有 `code-style` 中增加业务规格拆分规则；非业务规格不受按表或按页面的要求影响。
- 删除完全迁出的 `access-control`、`job-title`；从 `data-model`、`personnel-management`、`ai-insight` 移除已迁入新表规格的条款，清退任务规格中已吸收的关联人规则及组织页面中的归属推导细节；未吸收的日志处理与页面内容保留。
- 本次不拆分或改名前端页面，不实施业务代码和数据库变更；未纳入的表规则及历史归档保留。
- 修正 pre-commit 把既有 capability 的新 delta 当成新增 capability 的判据，并验证实际提交的放行与拒绝路径。
- `QUESTIONS.md` 继续作为未决问题唯一台账，迁移不代替需求方裁决；涉及的编号在本变更设计中列出。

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
- `data-model`: 迁出八张表的条款，保留任务、日志、日志条及全局数据约定。
- `access-control`: 全部条款迁出，删除主规格。
- `job-title`: 表规则迁到用户，界面编辑规则迁到既有人员管理规格，删除主规格。
- `personnel-management`: 迁出人员和组织写操作，保留列表、组织树和职称下拉框等页面规则。
- `ai-insight`: 迁出报告归属、粒度、触发、模型输出与失败合同；保留页面呈现和未迁移的日志处理，通过引用复用报告合同。
- `task-management`: 清退已归入任务—用户关系表的多对多规则，可见属性改为引用；任务自身行为不变。

## Impact

调整 `openspec/specs/`、本变更的规划文档和 `githooks/pre-commit`。本变更的任务完成只代表规格整理与钩子验证完成，后续业务 apply 须另列实现任务。依据为 `2026年10月9日原始需求与Q&A/原始需求与Q&A.md`、既有已确认主规格及其历史设计；不将当前实现的暂定值提升为需求。未吸收的表规则保持原文，权限矩阵中的其它资源列保持现值。
