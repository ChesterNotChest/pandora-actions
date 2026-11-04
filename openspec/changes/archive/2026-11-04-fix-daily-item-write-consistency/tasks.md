# Tasks

## 1. 写入一致性与账号隔离

- [x] 1.1 按事项阻止在途的移动、编辑和删除重叠，保留不同事项并行及会话隔离；运行 `daily_plans_write_exclusion_test.dart`、`daily_plans_drag_test.dart` 和 `daily_plans_editor_test.dart`，覆盖 `frontend--field-daily-plans / 同一事项的写入互斥`。
- [x] 1.2 旧读取失败不得覆盖新写入状态并触发重读；运行 `daily_plans_controller_test.dart`，覆盖 `frontend--field-daily-plans / 同一事项的写入互斥 / 旧读取失败晚于写入成功`。

## 2. 表单、浮窗与首页恢复

- [x] 2.1 实现 200 UTF-16 内容上限校验并保持输入；运行 `daily_plans_editor_test.dart`，覆盖 `frontend--field-daily-plans / 表单长度与隐藏事项实时一致 / 表单内容超限`。
- [x] 2.2 隐藏项变化时关闭浮窗，拖动期间保持源组件；运行 `daily_plans_calendar_test.dart` 与 `daily_plans_drag_test.dart`，覆盖 `frontend--field-daily-plans / 表单长度与隐藏事项实时一致` 的浮窗场景。
- [x] 2.3 摘要在首次读取中断或失败后重新可见时恢复读取，保留已有成功结果；运行 `home_controller_test.dart`，覆盖 `frontend--field-home / 中断的首页摘要读取可恢复`。
- [x] 2.4 统一首页主规格 Purpose/Scope 与关闭审核 delta 的摘要标题表述，修正 QUESTIONS 索引表空行；运行 `openspec validate --all --strict`。

## Workflow follow-up

- 验证实现后同步主规格与对应 Anvil 映射，再归档本变更。
