# 提案：调整员工端导航与首页名称

## Why

统一首页与公司入口的用户称谓，使用更简洁的名称表达首页两个公司摘要。

## What Changes

- 底部「主页」和「视图」分别显示为「首页」和「公司」。
- 首页左侧目标摘要显示为「事件纪」，右侧任务摘要显示为「任务看板」，展开页沿用对应名称。
- 核实任务执行人的可见范围；本次仅调查，保留既有过滤和权限规则。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-navigation`：调整底部导航显示名称。
- `frontend--field-home`：调整公司摘要显示名称。

## Impact

影响员工端导航、首页摘要及对应测试；不修改接口、数据和路由。
