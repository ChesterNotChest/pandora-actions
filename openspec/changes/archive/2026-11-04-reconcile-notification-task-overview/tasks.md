# Tasks

## 1. 合并通知与总表接线

- [X] 1.1 保留日志全文的通知来源校验及普通来源返回，解决 dev 合并冲突；以 `field_return_to_source_test.dart`、`notification_deep_link_test.dart` 和 `home_review_entry_test.dart` 核对。
- [X] 1.2 补足 `frontend--field-task-overview` 三项 Requirement 的十个 Scenario 映射与断言，运行 `home_review_entry_test.dart`、`task_overview_page_test.dart`、`field_page_slots_api_injection_test.dart` 与 `task_overview_api_test.dart`；包括审核返回空态、普通入口范围、筛选重置和返回日期。

## 2. 补全既有通知关联映射

- [X] 2.1 逐项核对 `backend--task` 原未勾映射，替换总套件占位与失效方法名，补充任务生命周期、字段校验、表结构和变更原子性测试；在隔离 MySQL 库运行新增测试，确认定位和断言一致。
- [X] 2.2 补全 `backend--notification`、`frontend--field-notification`、`frontend--field-home`、`frontend--field-navigation`、`frontend--field-task-detail` 本轮未勾映射，运行新增通知/标签/详情场景测试并复核具名定位；不将历史已确认条目的既有 Coverage note 改写成全覆盖。

## 3. 同步规范与复核

- [X] 3.1 同步 `frontend--field-task-overview` 三项 Requirement 和 Purpose，保留其余场景；按 anvil-test-plan 更新侧文件，运行 `openspec validate --all --strict --no-interactive` 并确认六份关联映射无本轮未勾项。

## Workflow follow-up

- 正式核对实现、任务、测试映射后归档；合并提交推送到原功能分支，并在 PR #55 记录审查结论。
