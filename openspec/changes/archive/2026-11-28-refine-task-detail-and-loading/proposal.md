# Proposal

## Why

共享日历状态条仍叠加加载浮层；详情页的身份信息与操作、标签分散。按本轮确认的预览整理页面，保留真实权限与业务行为。

## What Changes

- 月视图、首页每日事项及复用组件静默加载，保留网格、旧内容和失败重试。
- 创建人与负责人以低高度双卡并排放在关联人上方。
- 标签与动作合为一卡，移除“操作”标题，提供两种员工主题共用的紧凑卡通动作按钮。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-task-detail`：身份双卡、标签与动作布局。
- `standard--frontend-visual-style`：可复用的紧凑卡通动作按钮。
- `frontend--field-calendar`：加载与刷新不叠加状态浮层，网格和失败重试保持。
- `frontend--field-daily-plans`：首次读取与刷新静默保留内容，错误仍可辨认。

## Impact

仅修改 Flutter 共享状态条、详情展示及动作按钮和相关测试。接口、任务状态机、授权、评论和标签写入合同保持。
