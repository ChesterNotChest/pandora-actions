# Plan Review

## Review Record

- Change: fix-home-refresh-and-task-assignee
- Reviewer: fresh-context read-only subagent（独立于作者，未参与实现）
- Access: read-only；唯一写入为 design/proposal/specs/test-plan/tasks 之外的本次评审记录
- Reviewed plan: `proposal.md`、`specs/**/spec.md`（4 份 delta）、`design.md`、`test-plan.md`、`tasks.md`
- Invalidation scope: 任何对 requirement、scenario、设计决策、场景映射、测试定位符、断言范围或 Coverage note 的语义改动。仅重算未变断言的勾选、或外部运行记录变化，不使本评审失效。
- Scope limit: 仅评审规划。实现、任务完成、测试执行与归档就绪度不在范围内。

## 轮次记录

| 轮次 | 结论 | 主要问题 | 处理 |
|---|---|---|---|
| 1 | REVISE | design/proposal 仍写「控制器边界校验、不改契约快照」，与代码事实（DTO 注解 + 快照已改）矛盾；4 份 delta 未覆盖契约变更；test-plan 的未接线映射与断言范围不符 | 改写 proposal/design 为 DTO 注解方案并标记 BREAKING；backend delta 增加契约表达要求与场景；test-plan 收敛断言范围 |
| 2 | REVISE | `tasks.md` 3.2 仍写「不改契约快照」，且缺少契约同步与 `TaskOpenApiContractTest` 任务 | 改写 3.2，新增 3.4，4.1 补测试名 |
| 3 | APPROVE | 无 Blocking | 额外补齐两条用例（未接线端口、多挂载点同步）并修正 test-plan 重复段 |

## Findings

### Blocking

None。第 3 轮逐条核对：

- `tasks.md` 与 proposal/design/代码一致（`TaskCreateRequest.java:59-63` 的 `@NotNull + @Size(min=1)`、`TaskController.java:80` 仅 `@Valid`、两份 `openapi.json` 的 `required` + `minItems: 1`、`openapi.swagger.dart:13089` 已必填）。
- `test-plan.md` 的 19 条定位符全部真实存在，无重复 Scenario；4 份 delta 共 16 个 Scenario 全部有映射。
- `FieldPageFrame` 的 `_appForeground`/`_routeVisible` 拆分、`AvatarRepository.updates`、创建页 `requireAssignees` 与 design 描述一致。

### Non-blocking

1. backend 的「缺省关联人」「空关联人数组」共用一个测试方法 `missingAssigneesIsRejected`（该方法内部发两次请求并都断言），后续可拆分命名以免一对多误读。
2. calendar 的「刷新失败不打断阅读」借道分页失败用例，轮询 tick 失败只由 coverage note 说明，属已披露的弱断言。
3. task-detail 的「编辑已有任务」映射到草稿模型用例，编辑/重提提交路径只以文字说明，未列具体测试名。
4. 本 change 不创建 anvil 之外的 `verify.md`（anvil schema 明确不增加 verify 工件）；执行证据保留在 CI 与测试日志。
5. proposal 中 `invalidate` 的措辞已对齐为「命中缓存时才广播」，属措辞校正，不改变任何 requirement 或 scenario。

## Verdict

VERDICT: APPROVE
