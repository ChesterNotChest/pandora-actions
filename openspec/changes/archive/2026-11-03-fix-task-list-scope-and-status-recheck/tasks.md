# Tasks

## 1. 普通列表范围收口

- [X] 1.1 `TaskOverviewPage` 增加 `allowScopeChange`（默认 false），普通入口不渲染范围菜单，`_scope` 固定「我的任务」。
- [X] 1.2 `FieldApp` 仅在 `scope=visible` 的审核入口启用范围切换，普通入口始终传 `mineOnly=true`。
- [X] 1.3 重置恢复当前入口初始范围，而不是固定回写我的任务。
- [X] 1.4 页面与生产装配测试覆盖：普通入口无范围菜单、请求始终 `mineOnly=true`；审核入口有范围菜单并可切回我的任务。

## 2. 详情状态复核

- [X] 2.1 `TaskOverviewApiRepository` 以详情最终状态复核所选状态，不匹配时不返回该条。
- [X] 2.2 页面追加结果前按当前 `_selected` 再复核一次，空态与分页按复核后结果判断。
- [X] 2.3 新增适配层回归：摘要待审核、详情进行中时不放回待审核结果；未选状态时不丢弃。
- [X] 2.4 新增页面回归：仓储返回与所选状态不符的记录时不显示，并显示真实空态。

## 3. 验证与交付记录

- [X] 3.1 `dart format` 与 `flutter analyze --no-pub` 通过。
- [X] 3.2 任务列表、首页审核入口与任务列表 API 定向测试通过。
- [X] 3.3 重新生成 `17-task-overview-light.png`、`18-pending-reviews-light.png` 及宽屏/表格截图并人工查看。
- [X] 3.4 更新根 `QUESTIONS.md`：修正 `feat-task-list-apperence-4`，新增 `-9`、`-10`。
- [X] 3.5 `openspec validate fix-task-list-scope-and-status-recheck --strict` 通过。
- [X] 3.6 2026-11-03 用户要求归档本变更；完成官方 archive 同步主规格、`frontend--field-task-overview` 测试台账更新与归档。

## Workflow follow-up

- 本轮按用户 2026-11-03 的归档指令收口；归档后由 `anvil-test-plan` 维护主规格测试台账。
- 上一轮已归档变更的验证记录不追改。
