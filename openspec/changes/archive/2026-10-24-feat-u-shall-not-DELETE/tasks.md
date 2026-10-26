# Tasks

## 1. 删除受任务状态约束（后端）

- [x] 1.1 先写确认测试：`TaskDeletionTest` 增加「待审核不可删」「已驳回不可删」，断言 `STATE_CONFLICT`、记录仍可读、状态与完成时间不变；保留既有进行中与已关闭可删用例
- [x] 1.2 实现：`TaskService.disable` 在 `canEdit` 之后、写 `disabled` 之前按状态拦截待审核与已驳回
- [x] 1.3 回归：删除权限用例（无写权限 403、任务不存在 404）错误族不变

## 2. 删除入口按状态给出（前端）

- [x] 2.1 先写确认测试：动作矩阵用例断言待审核=`{edit}`、已驳回=`{editAndResubmit}`、进行中与已关闭仍含 `delete`；详情页用例断言待审核与已驳回不出现「删除任务」
- [x] 2.2 实现：`TaskDetailView.availableActions` 移除待审核与已驳回分支里的 `delete`，渲染分支不动
- [x] 2.3 回归：服务端冲突提示不清空详情、不误判为已删除

## 3. 月视图纵向卡扣翻月（前端）

- [x] 3.1 先写确认测试：月视图上滑进下月、下滑进上月、未达阈值回弹；周与日仍按左右滑动，纵向滑动不翻周/日
- [x] 3.2 实现：`CalendarPeriodSlideDeck` 支持 `axis`，`field_calendar_page.dart` 月视图走纵向手势与纵向上限位移，周/日保持横向
- [x] 3.3 实现：月视图语义改为上/下翻阅，页眉仍固定不随正文位移；翻月动效改为纵向滑移
- [x] 3.4 回归：快速连续、跟手续接、减少动画、中途返回层级、加载/失败状态随页滑入

## 4. 收尾

- [x] 4.1 把决策性歧义写入 `QUESTIONS.md`，编号 `feat-u-shall-not-DELETE-1..4`
- [x] 4.2 更新三个能力的 `test-plan.md` 台账
- [x] 4.3 `openspec validate --all --strict`、`flutter analyze`、相关测试全绿
- [x] 4.4 归档变更并提交
