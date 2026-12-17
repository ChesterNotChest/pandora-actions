# Proposal

## Why

现有单接口和专项负载结果需要补充完整业务操作链的耗时与正确性证据，覆盖日常读写以及跨角色任务流转。

## What Changes

- 增加查任务、写任务、浏览任务日历、写日志、查客户、任务审核与验收六个独立可运行的 JMeter 场景。
- 按员工端实际操作录制月、周、日的日历浏览链。每条场景独立校准和分档测试，并产出可复核的分步骤结果。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。测试工具与证据采用 `skip_specs: true`。

## Impact

后续交付限于本地隔离测试环境及 `performance/` 测试资产。复用现有业务接口及账号权限。测试数据采用合成夹具。
