# Proposal

## Why

月历任务较密集时，短任务容易切断跨天任务；员工工作日历也需要连续浏览日期，并保留人员详情布局。

## What Changes

- 月历优先显示跨度大的任务，未显示数量按实际结果计算。
- 员工工作日历使用连续纵向月历，移除滑动提示，保留日志、任务与人员详情交互。
- 主视图页眉以月、周、日切换替代前后箭头。

## Capabilities

### New Capabilities

### Modified Capabilities

- `frontend--field-calendar`：月历任务优先级及主视图切换。
- `frontend--field-person-calendar`：员工工作日历连续浏览。

## Impact

影响 Flutter 日历布局、员工详情、视图页眉及对应测试；无需新增服务端接口。
