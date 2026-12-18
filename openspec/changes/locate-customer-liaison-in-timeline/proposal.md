# Proposal

## Why
从通知打开一条旧对接记录时，独立卡片被插到最新记录上方，员工难以判断前后发生了什么。深分页目标还缺少直接浏览相邻记录的入口。

## What Changes
- 按当前用户可见顺序返回目标页码，直接打开该页，双向浏览相邻页。
- 目标在原位展开、居中并短暂高亮，日期节点对齐当日首条。普通入口仍从最新页开始。

## Capabilities
### New Capabilities
无。

### Modified Capabilities
- `backend--customer-liaison`：单条读取可选返回可见位置。
- `frontend--field-notification`：从审核请求与结果通知定位目标页。
- `frontend--field-customer-detail`：原位定位、分页和日期节点。

## Impact
涉及 Spring 查询、OpenAPI 与 Flutter 客户详情、通知路径和测试。保留现有 URL、审核、授权和存储结构。
