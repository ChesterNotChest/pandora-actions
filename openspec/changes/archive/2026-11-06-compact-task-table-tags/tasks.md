## 实现与验证

- [x] 1.1 空标签不显示未设置或额外标签间距，表格标签紧凑展示。
  - 场景：`frontend--field-task-overview / 飞书字段数据表 / 补充信息失败与空值`；`frontend--field-task-overview / 飞书字段数据表 / 标签紧凑展示`；`standard--frontend-visual-style / 圆角与间距使用有限的统一档位 / 任务表格标签使用有界紧凑尺寸`。
  - 证据：`task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧` 断言空标签名称单元格没有 `TagLabels`/「未设置」，名称顶部只保留 `cellPaddingV`；标签区 `compact=true`、字号 12、行高 1.3、内边距 6/1、标签区高度小于 24。`tag_labels_test.dart::默认标签保持原字号、内边距和间距` 断言其他页面默认标签档位未变。实现核对 `tag_labels.dart` 的紧凑间距 4/2 与圆角 `AppRadius.chipBorder` 已落位；测试未单独断言这两项，缺口保留在 test-plan 的 Coverage note。
- [x] 1.2 验证有标签、空标签、负责人空值和详情读取失败。
  - 场景：`frontend--field-task-overview / 飞书字段数据表 / 补充信息失败与空值`。
  - 证据：`task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示` 断言失败提示、全局两次「读取未完成」、「产品」标签、未填写与未设置；`task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧` 断言空标签无占位、负责人空值与详情失败提示。全局计数不声称进度备注/负责人列归属；该缺口保留在 test-plan 的 Coverage note。

## 运行证据

- 命令：`cd pandora_actions && flutter test test/field/task_overview/task_table_test.dart test/field/task_overview/task_overview_page_test.dart test/field/annotations/tag_labels_test.dart`
- 结果：`All tests passed!`，共 21 项，0 失败（本次真实运行）。
