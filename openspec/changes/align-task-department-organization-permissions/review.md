# Plan Review

## Review Record

- Change: align-task-department-organization-permissions
- Reviewer: Codex 主代理，核对 DSH 编写的计划与用户需求。
- Review mode: 主代理核对 DSH 交付，并将核对发现的跨文档差异修正到本变更的规划文档。
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- 无。

### 已核对与修正

- 维护主体统一为当前任务负责人：创建人仅留作历史，有效关联人只提供查看锚点；重提、申请验收、标签、删除与历史恢复不再遗留创建人专属维护规则。
- 负责人失效先顺延，再按新负责人的最近有效组织上级确定唯一审核人；同部门换团队只重算审核人，复职和新部门负责人到任不自动取回任务。实际合法操作者等于审核人才自审，人事变化本身不通过审核。
- 部门/团队负责人槽与用户单值归属建立强不变量；任命、降任、移动、移除、回池、离职、复职和组织删除均纳入事务及并发/回滚测试计划。
- 通用 hier 保持纯组织树计算；任务使用有效人员锚点与所属部门组织锚点的并集。集合范围与单项权限一致，读取不隐式写入或修复。
- 通知资格采用资源查看与事件候选交集；读取/标读和处理授权分开，日志作者及历史评论者人事变化纳入刷新。个人删除不复活，结果通知保留自审本人，读态和共享处理历史保留。
- 部门归档优先于普通顺延，允许保留失效历史负责人；仅管理员在归档区域只读，任务状态及历史不变，归档不补投全部历史通知。任务历史恢复不覆盖当前部门、创建人、负责人或生命周期事实。
- 补齐受影响的标签审核、任务历史、管理端 shell 与旧主规格完整条款，避免 delta 同步后残留旧权限合同。

### 校验结果

- 19 个能力、172 项要求（137 MODIFIED、35 ADDED）、700 个场景；700 个场景均有唯一测试计划映射。
- 1,089 条定位引用落在 80 个现有测试文件，去重后 234 个测试方法定位；全部保持 `[ ]`，新增/扩展方法按计划待实现。
- `python .cache/check_organization_proposal.py`：场景映射、要求名称及 MODIFIED 旧场景保留检查通过。
- `python .cache/audit_responsible_proposal.py`：定位文件存在性、映射重复和范围检查通过。
- `openspec validate align-task-department-organization-permissions --strict --json`：有效，问题清单为空；`git diff --check` 通过。

### 实施前置

- 历史多部门、多团队、多负责人槽及无唯一任务部门的数据必须显式裁决；异常清零后方可收紧约束及切流。迁移保留归档历史负责人，不以普通有效性规则误判归档任务。
- 本次仅修订规格与测试计划；分工和 `tasks.md` 按用户要求暂不生成。

## Verdict

VERDICT: APPROVE
