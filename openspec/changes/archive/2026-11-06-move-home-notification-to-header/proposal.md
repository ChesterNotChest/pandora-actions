## Why

通知入口放在首页问候页眉，便于查找。

## What Changes

- 将通知铃铛移到问候页眉右侧，保留未读数和通知列表入口。
- 窄屏和大字号下为铃铛预留触控空间。
- 去除每日事项空结果时覆盖日历的提示文字，保留新建入口与失败提示。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-home`: 调整首页通知入口位置。
- `frontend--field-daily-plans`: 空结果直接显示空日历。

## Impact

仅涉及员工端首页布局及相关测试，不变更通知数据接口。
