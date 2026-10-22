## Decisions
截止日期使用项目现有 calendar 图标，任务详情使用 journal 图标；图标与内容同行顶对齐，正文可换行。以 Tooltip 和 Semantics 保留字段含义，避免图标替换后丧失无障碍信息。创建人不再在卡片中展示，其他任务页面及服务端创建者事实不受影响。

## Verification
既有页面测试更新后共 5 项通过，覆盖图标提示、创建人移除、分页与刷新以及窄屏放大字号。由真实 Flutter 页面渲染三个任务至 `.ci-artifacts/task-overview-multiple.png`，使用项目字体人工检查长文本、不同状态与多卡片间距；示例数据仅在测试内。
