# Plan Review

## Review Record

- Change: align-task-department-b-task-permissions
- Reviewer: 独立 DSH 全新上下文审查；未调用 GPT、Codex 或任何子代理
- Access: read-only；仅写本 `review.md`
- Baseline: `feat/task-department-core`、`origin/dev`、HEAD 同为 `7a4f3459`；已成功执行无代理 `git fetch --all --prune`，fetch 时工作区干净
- Reviewed plan: `proposal.md`、全部 7 份 `specs/**/spec.md`、`design.md`、`test-plan.md`、`分工建议.md`；主规格与相关源码仅作只读上下文；旧 `review.md` 仅作拆分前历史记录读取，未采用其结论
- Mechanical evidence reused: 前序独立审查代理的机械结论已保留：279 个当前 delta 场景均有映射，478 条定位覆盖 34 个现存测试文件，全部为 `[ ]`，无缺失、多余或重复。本次会话此前的独立只读重算得到同样的 279/478/34 结果；未把 `[ ]` 或任何 `[X]` 当作测试通过证据
- Semantic scope: 已独立核对负责人/审核人唯一性、归档判据、版本追加、纯读、旧删除字段退役及跨规格残留；本次仅作有界裁决，未重新通读或扫描全套
- Resolved boundary: A 的组织不变量明确创始人/管理员不纳入部门或团队，故“根用户有部门”不属于正常合法状态；所有根用户创建/派发仍显式选择 `departmentId`，该点不再作为 QUESTION
- Validation: `openspec validate align-task-department-b-task-permissions --strict --json` 有效；`git diff --check` 通过。未执行实现测试
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

None. 前次列出的两处旧主规格残留经父审确认属于主规格尚未同步的实施/同步清理项；目标行为已由当前 delta、design 与 B 分工确定，不构成未决语义冲突。

### Non-blocking

- **实施/同步验收项 1（必须落实，不阻塞计划批准）：清理旧“两名合法审核人”表述。** 主规格 `openspec/specs/backend--task/spec.md:750-759` 的旧场景应在主规格同步时改为同一当前审核人的并发/重复请求处理；验收依据为 `specs/backend--role-permission/spec.md:101-126` 与 `specs/backend--task/spec.md:230-235` 的唯一当前审核人合同。不得新增第二审核人，不得改变唯一审核人规则，不得要求另建 proposal 或新增业务。
- **实施/同步验收项 2（必须落实，不阻塞计划批准）：清理置顶与 data-access 背景中的 `task.disabled` 前提。** 主规格 `openspec/specs/backend--task/spec.md:837-845` 与 `openspec/specs/standard--backend-data-access/spec.md:93-99` 的旧表述应在同步时按现有任务完成/归档规则清理：任务表不保留 `disabled`，已完成任务可查看，个人偏好既有合同保持，归档任务普通 getter 不可取得。验收时只核对这两处旧前提已清除且行为与当前 delta 一致；不新增归档授权特例、不新增字段、不扩张冻结规则。

## Verdict

VERDICT: APPROVE
