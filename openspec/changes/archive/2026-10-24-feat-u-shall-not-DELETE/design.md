## Context

任务删除由 `TaskService.disable` 承担：`canEdit` 判权后直接写 `disabled=true`，同一事务内失效 `task_user` 关联；没有任何状态判定（`backend--task` 只写了「已关闭仍可删」）。前端删除入口来自 `TaskDetailView.availableActions`，当前待审核、已驳回都把 `delete` 放进集合。

月视图的翻页是自研横向轨道：`field_calendar_page.dart` 的 `onHorizontalDrag*` 收位移，`_deckAnimation` 驱动 `position`，`CalendarPeriodSlideDeck` 用 `Transform.translate(dx, 0)` 横移整页；阈值与卡扣在 `CalendarPeriodMotion`。周视图与日视图共用同一轨道。

## Goals / Non-Goals

- Goals：删除状态门槛落在服务层（控制器不判业务）；月视图上下滑动带卡扣且无月份上限；周/日视图行为不变；页眉在任何方向下都不随正文位移。
- Non-Goals：不做删除审批流（不新增状态、表或列）；不改权限矩阵；不改月格内部布局与 `+n` 口径；不改周/日翻页方向。

## Decisions

1. **删除门槛放在 `canEdit` 之后、写 `disabled` 之前。** 先判权后判状态，避免无权用户借状态错误码探测任务存在性；状态命中「待审核/已驳回」抛 `ApiException.stateConflict`，沿用既有错误族映射 409，不新增错误码或迁移。删除仍走行锁读取，关联失效保持同事务。
2. **前端只改动作矩阵，不改渲染分支。** `_confirmDelete` 早已按 `actions.contains(TaskDetailAction.delete)` 渲染，把 `delete` 从待审核与已驳回集合移除即可；同时保留控制器的 `delete()` 守卫文案，服务端 409 由既有失败映射落到提示，不把失败当成功离开详情。
3. **纵向翻页复用现有轨道，仅把轴向参数化。** `CalendarPeriodSlideDeck` 增加 `axis`，位移在竖直方向按视口高度计算；月视图走 `onVerticalDrag*` 与同一组阈值/曲线，周、日保持 `onHorizontalDrag*`。这样「卡扣」语义、跟手续接、减少动画、快速连续与中断收束全部沿用既有实现，不引入第二套动画状态机。
4. **月视图无月份上限。** `CalendarDateMath.addMonths` 本就按零基月索引进位、无钳制，纵向继续调用 `showAdjacentPeriod`，因此不需要额外边界；向上向下都按 ±1 个月逐次落位。
5. **语义层与手势同向。** 月视图用 `onScrollUp/onScrollDown`，周、日仍是 `onScrollLeft/onScrollRight`；避免读屏动作与实际手势相反。
6. **取舍记录。** 「删除是否需要审批流」「月视图纵向手势与下拉刷新/格内滚动谁先响应」「是否只改月视图」等分歧写入 `QUESTIONS.md`（`feat-u-shall-not-DELETE-1..4`），实现按本文件的默认取值继续，不停工。

## Risks / Trade-offs

- 月格在窄屏 + 大字号下仍可能在格内纵向滚动（6 周月），此时纵向起手会先被格内滚动消费，翻月要等格内到顶/到底；已登记为待确认项，未在本变更内做手势仲裁。
- 月视图接管纵向手势后，页面的下拉刷新在该视图内不再由同一手势触发（`QUESTION -2`），刷新仍可从其它视图或状态条触达。
- 前端删除入口仍只给创建者，后端对老总/管理员更宽（既有不一致保持原样，`QUESTION -4`）。
