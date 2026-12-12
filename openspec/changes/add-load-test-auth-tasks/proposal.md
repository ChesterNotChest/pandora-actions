# Proposal

## Why

集中登录与不同角色的任务查询需要独立基线，混合负载还需要复用真实会话。

## What Changes

模块 A · 提供公共参数、合成账号模板、登录和任务查询 JMeter 脚本，交付给模块 B。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。仅规划测试工具和证据，采用 skip_specs。

## Impact

范围限于独立性能测试环境和 performance/ 下的测试资产。使用合成数据，报告仅保存脱敏统计。
