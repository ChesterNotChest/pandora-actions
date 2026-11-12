# Plan Review

## Review Record

- Change: fix-home-refresh-and-task-assignee
- Reviewer: fresh-context read-only subagent（独立于作者，未参与实现）
- Access: read-only；唯一写入为本次评审记录
- Reviewed plan: `proposal.md`、`specs/**/spec.md`（4 份 delta）、`design.md`、`test-plan.md`、`tasks.md`
- Invalidation scope: 任何对 requirement、scenario、设计决策、场景映射、测试定位符、断言范围或 Coverage note 的语义改动。仅重算未变断言的勾选、或外部运行记录变化，不使本评审失效。
- Scope limit: 仅评审规划。实现、任务完成、测试执行与归档就绪度不在范围内。

## 轮次记录

| 轮次 | 结论 | 主要问题 | 处理 |
|---|---|---|---|
| 1 | REVISE | design/proposal 仍写「控制器边界校验、不改契约快照」，与代码事实（DTO 注解 + 快照已改）矛盾；4 份 delta 未覆盖契约变更；test-plan 的未接线映射与断言范围不符 | 改写 proposal/design 为 DTO 注解方案并标记 BREAKING；backend delta 增加契约表达要求与场景；test-plan 收敛断言范围 |
| 2 | REVISE | `tasks.md` 3.2 仍写「不改契约快照」，且缺少契约同步与 `TaskOpenApiContractTest` 任务 | 改写 3.2，新增 3.4，4.1 补测试名 |
| 3 | APPROVE | 无 Blocking | 补齐未接线端口与多挂载点用例，修正 test-plan 重复段 |
| 4 | APPROVE | PR 二审两条 P2：分页读取不可取消、后台首帧先读后作废 | 新增 `LoadCoordinator.isCancelled`、`_readRange` 逐页自检、取消范围扩到可见月份；`_frameVisible` 可空并在首帧同步取真实状态；补 3 条回归用例 |

## Findings

### Blocking

None。第 4 轮逐条核对：

- `LoadCoordinator.isCancelled` 只在 `cancel`/`reset` 后为 true，新一轮 `_run` 会复位，不会误判正常读取。
- `_readRange` 的 `key` 已改为必填，三个调用点（月刷新、连续预取、周/日范围）全部传入；「发页前 + 每页返回后」自检，取消即抛 `LoadCancelled`，由协调器判为 `stale`，不会呈现为失败。
- `setVisible(false)` 与 `_cancelContinuousLoads` 的取消范围覆盖「预取窗口 ∪ 可见月份」，与 `_refreshContinuousMonths` 实际读取的 key 一致。
- 页面首帧在 `didChangeDependencies` 同步读取 `lifecycleState` 与 `TickerMode.valuesOf`，后台首帧 `ensureLoaded` 不执行、计时器不启动；恢复前台后正常读取。
- 新 spec 场景与 `test-plan.md` 的三条测试映射真实存在且断言非空转（切周的周查询与月查询 start/end 不同，不会误计入）。

### Non-blocking

1. `isCancelled` 是 key 级而非轮次级：`cancel` 后同 key 立即重读会复位，旧轮下一次自检可能继续发完剩余页（结果仍被 epoch 丢弃，只浪费请求）。更严格可用 run token。
2. `reset(key)` 删除条目后 `isCancelled` 返回 false，被回收的远月若仍在分页会继续到末页；同类「浪费请求、不写回」。
3. 取消集合取「取消时刻」的可见月，若两次之间滚动改变可见月，个别被轮询读取的月份可能落在集合外；可扩展为 `_continuousAttemptedMonths ∪ active ∪ visible`。
4. 「分页读取途中离开月视图」场景列了切周/退后台/被详情遮挡三种触发，测试只覆盖前两种；被遮挡与退后台共用同一代码路径。该场景的「不回写旧结果」由协调器 epoch 语义保证，未在新用例中单独断言。
5. 本 change 不创建 anvil 之外的 `verify.md`（anvil schema 明确不增加 verify 工件）；执行证据保留在 CI 与测试日志。

## Verdict

VERDICT: APPROVE
