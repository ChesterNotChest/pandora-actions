# Proposal

## Why

需要区分 HTTP 请求排队、登录计算开销和 JVM 暂停对响应时间的影响。

## What Changes

设施 B · 提供 HTTP 线程、JVM 和主机资源采集步骤，形成与各接口时间对齐的观测表。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。
