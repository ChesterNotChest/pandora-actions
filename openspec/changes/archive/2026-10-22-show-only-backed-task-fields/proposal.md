## Why
用户明确要求总表删除后端没有的展示字段，旧版紧急程度占位和参考表格别名会造成误解。

## What Changes
- 删除紧急程度占位。
- 将完成情况、负责人、进度备注明确还原为任务状态、关联人、任务详情。
- 保留真实任务名称、截止日期及创建人，并重新渲染手机效果图。

## Capabilities
### Modified Capabilities
- `frontend--field-task-overview`: 仅展示后端真实字段。

## Impact
仅影响总表展示与规格，不修改接口和数据库。
