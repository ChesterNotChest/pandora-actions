# Proposal

## Why

dev 已用 EMAS 替代员工端通知轮询。原有前台、后台及恢复轮询场景已失去业务基线。通知负载改为业务触发、事务提交后调度和用户打开通知页面。

## What Changes

模块 B 延续现有 office 日志脚本与证据，补充通知生成、推送调度、列表与未读数、详情及标读和混合办公。以本机隔离应用、MySQL、JMeter 和推送替身组成完整负载测试环境。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。测试计划采用 skip_specs，业务规格保持原有约定。

## Impact

使用合成账号和数据。交付本机可复测的脚本和脱敏证据。实际 EMAS 云端受理、真实设备送达和客户端点击跳转均不纳入本轮指标。
