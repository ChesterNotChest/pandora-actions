# Proposal

## 当前状态（2026-10-19）

本提案起草时的页面缺失与工具链阻塞属于历史背景；实际页面及真实 API 接入已由 `implement-frontend-specs` 实施。Q-115 搜索／日期过滤及 Q-116 内容与关联人原子更新已补齐；Q-107 公司十大任务手选配置已按用户确认退役，右上改读 dev 的 `GET /api/tasks/assigned/upcoming-home`，不再建设独立配置。接入矩阵与追加验证见已归档变更的 [api-integration.md](../archive/2026-10-20-implement-frontend-specs/api-integration.md)／[verification.md](../archive/2026-10-20-implement-frontend-specs/verification.md)。本变更仍未按完整页面清单逐项验收或归档，不能仅凭接口补齐勾选全部任务。Q-117 清空语义以根 `QUESTIONS.md` 当前记录为准，不在本变更扩展。

## Why（起草背景）

任务模块的**后端**已随变更 `2026-10-16-implement-task-module` 落地并归档，`pandora_server/openapi.json` 已含六个任务端点。但项目里**没有任何任务页面**：管理端任务页、员工端主页的公司任务区域、日历视图、任务详情页与个人十大任务列表都不存在，员工看到的仍是三张骨架页。

后端因此只有接口没有出口 —— 一条已经能正确流转的任务，没有人能在界面上创建、审核或终止它。

## What Changes

- 按 `scripts/generate-clients.sh` 的既有链路，从已提交的契约**重新生成两端客户端**（`pandora_actions/lib/core/api/generated/`）。生成物是契约的派生物，不手工修改，也不在页面里手拼 URL。
- **管理端任务页**：任务的完整增删改查，来源判定与员工端一致（`frontend--admin-task`）。
- **管理端公司十大任务配置（已撤销）**：不再提供管理员手选、排序或逐条显示开关；该配置为历史误引，已按 Q-107 退役。员工端右上改读 `backend--task-user` 的 `GET /api/tasks/assigned/upcoming-home`（本人关联、东八区今天或未来截止、最多十条）。
- **个人十大任务列表与任务详情页**：名称、进度（真实四状态）、详情、关联人、截止时间（`frontend--field-personal-top-tasks` 的列表呈现、`frontend--field-task-detail`）。关联人已由 `backend--task-user` 实现（原 Q-86 已清退）。
- **员工端日历视图**：月、周、日三级子视图（`frontend--field-calendar`）。
- **主页公司十大任务区域**：右上自动读取本人关联、今天或未来截止的最近十条，只读呈现、点击进入完整详情、四宫格定高（`frontend--field-home`）。

## Capabilities

### New Capabilities

（无。本次不引入新的 capability。）

### Modified Capabilities

（无。五个页面的 Requirement 本次不发生改变 —— 本次是把已确认的页面合同落成代码，因此 `.openspec.yaml` 标记 `skip_specs: true`。

实现中若发现页面合同本身有缺口，按 `procedure--prototype-workflow` 登记根目录 `QUESTIONS.md`，不就地改写规格。)

## Impact

- **代码**：`pandora_actions/lib/` 的两端路由与页面；`pandora_actions/openapi/openapi.json` 与 `lib/core/api/generated/` 的生成物。
- **前置条件**：Dart / Flutter 工具链当前可用；早期故障见 `design.md` 的历史风险记录。
- **未决依赖**：公司十大任务手选配置已退役，右上自动读取由 dev 的 `backend--task-user` 提供；关联人依赖已解除。完整页面验收仍按任务清单单独确认。
- **分支**：提交只落在 `feat-task`，不提交 `master`。
