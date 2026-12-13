# Proposal

## Why

数据库执行耗时与连接等待可能同时影响接口延迟，需要按同一负载窗口区分。

## What Changes

设施 A · 提供 MySQL 与 HikariCP 只读采集步骤、分档结果表和定位记录。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。
