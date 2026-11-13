# Verification

## 最终集成补验（2026-10-30）

- Q3 已修复 `_bestColumnSelection` 的异常输入，日视图完整导航截图已重新生成，不再使用含待审核或已驳回的旧图。
- 用户追加允许待关闭后，共享 `CalendarApiRepository` 请求状态为 `IN_PROGRESS`、`TO_BE_CLOSED`、`CLOSED`，本人及人员详情共用；关联条件不变，不改关闭审批或 AI 完成率口径。
- 本轮 `flutter test --no-pub test/api_field/calendar_api_test.dart test/field/calendar/calendar_visual_fixture_contract_test.dart test/field/calendar/calendar_visual_test.dart --name '待关闭|calendar|日历视觉夹具|390×844 浅色：状态|targetTasks|服务端日期|本人创建'` 退出码 0，16 项通过，包括本人/目标各自 1/7/31 天读取与实际日视图「待关闭」状态展示。
- 父代理查看了 Q3 主周、周浮窗、人员紧凑周真实截图，确认长任务同宽连续、第三列聚合、浮窗整行标签底色。
- 用户后续已明确授权按功能分类 commit；未授权也未执行 push。

以下保留分项交付时的历史验证记录，其截图校验和与状态范围以本节最新结论为准。

## 基线

- `git fetch --all --prune` 成功。
- 检查基线：`6b7562c`（`origin/dev`），本地分支 `fix-task-tags`。
- 未提交、推送或修改远端环境。

## 定向测试

从 `pandora_actions/` 集中运行一次：

```text
flutter test test/field/task_tags/task_tag_surfaces_test.dart test/field/calendar/calendar_visual_test.dart test/field/person_calendar/big_brother_person_detail_screenshot_test.dart test/field/person_calendar/big_brother_field_screenshot_test.dart test/field/personal_top_tasks/personal_top_tasks_visual_test.dart
```

结果：退出码 `0`；`+34: All tests passed!`。

定向测试直接断言最外层 `PaperCard.color` / `ListTile.tileColor`，覆盖有标签与无标签回退。既有截图测试也检查日卡、紧凑日卡和候选行的最外层背景；仅有窄色条或标签 chip 无法满足这些断言。

## 截图证据

用户指出旧日视图截图出现不允许展示的待审核、已驳回状态。下列截图属于此前着色验证，不代表状态示例已修正。共享月、周、日视觉夹具已改为仅使用 `IN_PROGRESS` / `CLOSED`，并新增 `calendar_visual_fixture_contract_test.dart`；该状态集合检查通过。重新渲染日视图时，导航经过正在修改的 Q3 周布局触发 `_bestColumnSelection` 的 `Bad state: No element`，已交由 Q3 修复并重渲染，当前不宣称新截图已通过。

所有图片均由真实生产组件以设备像素比 2 渲染；父代理已查看完整日视图与人员详情溢出列表，确认任务整条背景着色。

- Full day view: `.cache/ui-audit/implementation-v3/calendar/day-390x844-light.png` (127974 bytes, SHA-256 `484fdb25c68b9722bb970832b27bf70b8485712866656fb71c66757bddea112b`)
- Compact person day view: `.cache/big-brother-person-detail-fidelity-actual/person-detail-day-390x844.png` (153968 bytes, SHA-256 `e525fe388ee7a3316cf2fd0a66e7270e76876790b3045a23263f0b352249add4`)
- Personal top candidates: `.cache/ui-audit/implementation-v3/personal-top/personal_top_candidates_390x844_light.png` (175545 bytes, SHA-256 `819b52307abab37b410a1f808fa2c258c0f172e56aae0dbefa85d0a30b161e27`)
- Person month `+n` list: `.cache/big-brother-field-screenshots/employee-month-plus-n-light-390x844.png` (78043 bytes, SHA-256 `1917356ce9cd8c3db9f07a602bc8cde0d32dcc308849f24d626584b6aa900b45`)

## 范围核对

- 生产修改仅 3 个文件：`calendar_day_view.dart`、`field_person_calendar_page.dart`、`personal_top_tasks_picker_view.dart`。
- 未改动 Q3 周重叠弹窗、Q2 创建标签入口、Q4 头像槽、周布局、后端/OpenAPI 或日志引用任务。
- `field_person_calendar_page.dart` 仅增加 `ListTile.tileColor`，未覆盖并行头像工作。
- OpenSpec 校验：`openspec validate fix-task-tag-surfaces --strict` 通过。
- 日志引用任务行保持原样，不属于本次明确指定的四处修复范围。
