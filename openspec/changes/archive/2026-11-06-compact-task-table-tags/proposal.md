## Why

任务详细列表的空标签占位和标签尺寸挤占任务名称空间。

## What Changes

- 无标签时不显示占位；缩小表格内标签字号及占位。
- 保留负责人空值、详情失败提示以及其他页面标签样式。

## Capabilities

### Modified Capabilities

- `frontend--field-task-overview`: 更新任务表格标签展示。
- `standard--frontend-visual-style`: 记录任务详细列表标签的局部紧凑例外。

## Impact

仅影响员工端任务详细列表及其测试，不改变数据或接口。
