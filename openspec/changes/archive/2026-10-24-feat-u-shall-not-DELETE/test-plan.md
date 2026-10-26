# Test Plan

| Requirement | Scenario | 计划测试位置 | 断言要点 |
|---|---|---|---|
| backend--task 删除受任务状态约束 | 待审核任务不能被删除 | `pandora_server/src/com/pandora/server/tests/TaskDeletionTest.java` | `STATE_CONFLICT`；`findByIdAndDisabledFalse` 仍可读；状态与完成时间不变；关联未被停用 |
| backend--task 删除受任务状态约束 | 已驳回任务不能被删除 | 同上 | `STATE_CONFLICT`；状态仍为 `REJECTED`；记录可读 |
| backend--task 删除受任务状态约束 | 进行中 / 已关闭仍可删除 | 同上（既有两条用例） | 删除后详情 404、集合不含、状态与完成时间不变 |
| backend--task 删除受任务状态约束 | 无权者先被权限拒绝 | 同上（`employeeCannotDeleteAnotherCreatorsTask`） | `FORBIDDEN`，且记录未被删除 |
| frontend--field-task-detail 删除入口按任务状态给出 | 待审核 / 已驳回详情没有删除入口 | `pandora_actions/test/field/task_detail/task_detail_models_test.dart`、`task_detail_page_test.dart` | 动作集合不含 `delete`；页面上 `find.widgetWithText(PaperButton, '删除任务')` 为空 |
| frontend--field-task-detail 删除入口按任务状态给出 | 进行中 / 已关闭仍可删除 | 同上 | 动作集合含 `delete`；确认弹窗与失败提示文案不变 |
| frontend--field-calendar 月视图上下滑动翻阅相邻月份 | 上滑进下月、下滑进上月 | `pandora_actions/test/field/calendar/calendar_period_swipe_test.dart` | 纵向拖动后页眉月份前进/后退一个月，查询范围同步 |
| frontend--field-calendar 月视图上下滑动翻阅相邻月份 | 连续多月没有上限 | 同上 + `calendar_controller` 纯控制器用例 | 连续 12 次前进跨年后年月正确，无钳制 |
| frontend--field-calendar 月视图上下滑动翻阅相邻月份 | 未达阈值回弹 / 左右不再翻月 | 同上 | 短纵向拖动回弹；横向拖动月份不变 |
| frontend--field-calendar 翻阅使用与手势方向一致的滑移动效 | 月视图纵向中间帧 | `calendar_period_animation_test.dart` | 中间帧 `getTopLeft().dy` 旧页向上、新页自下；`dx` 不变 |
| frontend--field-calendar 翻阅使用与手势方向一致的滑移动效 | 周与日横向中间帧、跟手、减少动画 | 同上 + `calendar_period_release_continuity_test.dart` | 保持改动前的横向断言 |
| frontend--design-language 月视图的纵向手势用于翻阅月份 | 月视图纵向起手翻月 | `calendar_period_swipe_test.dart` | 6 周溢出月的格内滚动仍可用；普通月纵向起手翻月 |
