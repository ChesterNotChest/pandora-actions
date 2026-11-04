# Plan Review

## Review Record

- Change: add-home-personal-plans-calendar
- Reviewer: 独立 fresh-context 审查者（对 20:04Z 后的增量做有界复核；未参与编写；本轮未运行测试）
- Access: read-only; this file is the only write
- Reviewed plan: 当前 proposal.md、specs/**/spec.md、design.md、test-plan.md；只读核对本轮新增 8 个测试及 3 个 legacy 断言的实际内容。既有 20:04Z 认可结论保留，未重审全部代码。
- Mapping check: 当前 63 个 Scenario，173 个 locator，全部 `[X]`，无 `[ ]`。新增测试均真实存在且断言与计划一致：
  - `初始为业务当前月并真实手势上下滚动跨月`
  - `五条同刻显示+3且不出现任务状态或负责人`
  - `点击浮窗隐藏条目打开编辑并保留正文`
  - `系统返回只关闭浮窗不离开首页`
  - `滚动月历关闭浮窗`
  - `释放在日历外不发PATCH并保留原位`
  - `跨业务日午夜定时同步today且滚到他月新建使用业务当天`
  - `恢复前台同步业务当天标识`

  3 个 legacy 断言也已核对：`home_expansion_test` 的 compact 预览条中心点击先进入 expanded 而非 detail；`home_api_test` 严格只请求 `/api/goals/home` 与 `/api/tasks/assigned/upcoming-home` 且完整 query 为空；`home_expanded_navigation_test` 实际断言首页在 branch Navigator、展开页/详情在 root Navigator。相应过期 Coverage note 已移除或收窄。
- Prior finding resolution: 上一轮唯一的 Non-blocking（`test-plan.md:15` 把“无 owner/任务状态/标签/共享控件”写成直接断言）已由 `五条同刻显示+3且不出现任务状态或负责人` 直接覆盖，且 Assertion scope 已收窄为无任务状态/负责人/共享新建；该 finding 关闭。
- Remaining Coverage notes: 403 UI、返回/滚动关闭未断言 update/delete 为零、首载同帧、刷新挂起旧 bar、页面 malformed、goal-fail 与 daily 共存、page-level refresh、共享任务 spy、客户端排序、后端权限排除、标题数据组合、展开页两板块同时铺开等，均与当前测试实际覆盖一致，属于诚实 partial，不是捏造。
- Invalidation scope: any semantic change to a requirement, scenario, design decision, scenario mapping, test/check locator, Assertion scope, or Coverage note. Recomputing a checkbox after checking unchanged assertions, or external run/log changes alone, does not invalidate this review.
- Scope limit: planning only. Implementation, task completion, test execution, and archive readiness are out of scope.

## Findings

### Blocking

- None.

### Non-blocking

- None.

## Verdict

VERDICT: APPROVE
