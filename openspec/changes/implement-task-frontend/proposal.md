# Proposal

## Why

任务模块的**后端**已随变更 `2026-10-16-implement-task-module` 落地并归档，`pandora_server/openapi.json` 已含六个任务端点。但项目里**没有任何任务页面**：管理端任务页、员工端主页的公司任务区域、日历视图、任务详情页与个人十大任务列表都不存在，员工看到的仍是三张骨架页。

后端因此只有接口没有出口 —— 一条已经能正确流转的任务，没有人能在界面上创建、审核或终止它。

## What Changes

- 按 `scripts/generate-clients.sh` 的既有链路，从已提交的契约**重新生成两端客户端**（`pandora_actions/lib/core/api/generated/`）。生成物是契约的派生物，不手工修改，也不在页面里手拼 URL。
- **管理端任务页**：任务的完整增删改查，来源判定与员工端一致（`frontend--admin-task`）。
- **管理端公司十大任务配置**：最多十条、可指定展示顺序、可逐条设置显示；独立保存而不写任务表（`frontend--admin-task`）。**该片段在 `QUESTIONS.md` Q-83 答复前无法正确实现** —— 后端没有承接这份有序配置的规格。
- **个人十大任务列表与任务详情页**：名称、进度（真实四状态）、详情、关联人、截止时间（`frontend--field-personal-top-tasks` 的列表呈现、`frontend--field-task-detail`）。**关联人一项依赖 Q-86 的答复** —— 关联表属尚未实现的 `backend--task-user`。
- **员工端日历视图**：月、周、日三级子视图（`frontend--field-calendar`）。
- **主页公司任务区域**：只读呈现、点击进入完整详情、四宫格定高（`frontend--field-home`）。

## Capabilities

### New Capabilities

（无。本次不引入新的 capability。）

### Modified Capabilities

（无。五个页面的 Requirement 本次不发生改变 —— 本次是把已确认的页面合同落成代码，因此 `.openspec.yaml` 标记 `skip_specs: true`。

实现中若发现页面合同本身有缺口，按 `procedure--prototype-workflow` 登记根目录 `QUESTIONS.md`，不就地改写规格。)

## Impact

- **代码**：`pandora_actions/lib/` 的两端路由与页面；`pandora_actions/openapi/openapi.json` 与 `lib/core/api/generated/` 的生成物。
- **前置条件**：Dart / Flutter 工具链必须可用 —— 本机实测不可用，见 `design.md` 的风险一节。
- **未决依赖**：公司十大任务配置的后端规格（`QUESTIONS.md` Q-83）、任务详情页的关联人（Q-86）。
- **分支**：提交只落在 `feat-task`，不提交 `master`。
