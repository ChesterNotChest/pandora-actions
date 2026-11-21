# Plan Review

## Review Record

- Change: align-task-department-organization-permissions
- Reviewer: Codex 主代理，核对 DSH 编写的计划与用户需求。
- Review mode: 主代理核对 DSH 交付，并将核对发现的跨文档差异修正到本变更的规划文档。
- Reviewed plan: proposal.md, specs/**/spec.md, design.md, test-plan.md, 分工建议.md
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
- 明确旧归属模型完整退役：目标 schema 删除 user_department/user_team，旧实体、接口、DTO、生成客户端及运行时消费者同步移除，不保留双读、双写、别名或回退。
- 迁移先导出审计、显式裁决冲突，再前向回填和删表；补齐空库初始化、中断后续迁及失败阻止应用开放，既有已执行迁移不可修改。
- 同组织负责人拖到普通成员栈视为原子降任；仅完整目标状态已经满足才幂等，不允许界面拆成释放槽位和分配成员两个请求。
- 分工简化为 A—E 对应的规格文件与 Task；删除本轮新增检查脚本、JSON 清单及使用方式，不引入额外工具交付。
- 合入最新 dev 的姓名校验与契约调整；人员自助与管理员管理端编辑边界分开，生日继续仅由身份证派生。
- 移除非法字段“拒绝/忽略”二选一，统一整单拒绝；负责人任命错误定位到新请求的 userId，旧 leaderId 仅用于拒绝旧载荷。
- 非负责人审核人不能通过编辑触发自审；将不可达的普通审核人编辑自审用例改为越权拒绝用例，同步测试计划。

### 校验结果

- 20 个能力、167 项新增/修改要求（107 MODIFIED、60 ADDED）及 36 项 REMOVED 要求；741 个场景与测试计划逐项对应，无重复、缺失或多余映射。
- 测试计划保留 `[ ]`，由各实现负责人补齐所辖测试并确认映射。
- 分工文档中的规格与测试计划链接均可定位，已删除工具与清单的引用已清理。
- `openspec validate align-task-department-organization-permissions --strict --json`：有效，问题清单为空；`git diff --check` 通过。

### 实施前置

- 历史多部门、多团队、多负责人槽及无唯一任务部门的数据必须显式裁决；异常清零后方可收紧约束及切流。迁移保留归档历史负责人，不以普通有效性规则误判归档任务。
- 本次交付规格、设计、测试计划和 A—E 分工建议；实施任务按分工文档中的规格文件与 Task 执行。

## Verdict

VERDICT: APPROVE
