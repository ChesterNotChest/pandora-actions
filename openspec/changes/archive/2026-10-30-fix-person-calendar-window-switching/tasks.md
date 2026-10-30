# Tasks

## 1. 窗口切换与读取

- [X] 1.1 实现稳定的人员资料外壳和窗口局部加载，代码见 `field_person_calendar_page.dart`。
- [X] 1.2 实现读取失败、权限变化与迟到响应处理，代码见 `field_person_calendar_page.dart`。
- [X] 1.3 通过 `person_calendar_window_loading_test.dart` 和映射中的既有测试验证 `frontend--field-person-calendar` 的窗口稳定、读取失败与权限边界场景。

## 2. 日历翻阅

- [X] 2.1 实现人员日历月、周、日横向翻阅，代码见 `field_person_calendar_page.dart`。
- [X] 2.2 通过 `person_calendar_horizontal_swipe_test.dart` 验证“人员详情日历按当前模式左右滑动翻阅”各场景及既有交互。
- [X] 2.3 使用 `person_calendar_window_loading_screenshot_test.dart` 生成加载状态截图并检查视觉效果。

## 3. 验证

- [X] 3.1 按 test-plan 的映射运行相关测试并处理回归；执行格式、静态分析与 `openspec validate fix-person-calendar-window-switching --strict`。

本机验证：人员日历目录 107 项通过；补充断言后两个定向文件 16 项通过；相关日历与 API 回归 115 项通过；Dart 格式、Flutter 静态分析和 OpenSpec 严格校验通过。部分断言覆盖范围仍按 test-plan 中的 Coverage note 记录。GitHub Actions 结果以对应运行记录为准。

## Workflow follow-up

- 完成验证后按官方流程归档；同步主规格成功后维护对应 Anvil test-plan sidecar。
