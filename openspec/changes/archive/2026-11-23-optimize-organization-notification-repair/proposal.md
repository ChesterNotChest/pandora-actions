# Proposal

## Why
组织变动在同一事务中逐通知逐用户重复计算审核资格，导致任命等待随人数和开放请求数增长。

## What Changes
对每条开放请求先解析唯一当前审核人，再执行现有资格校验和幂等补投；去除同一事务重复扫描。前端在写入等待时显示处理状态。

## Capabilities
### New Capabilities
无。
### Modified Capabilities
无，保留通知资格、事务和失败语义，仅优化调用方式。

## Impact
组织修正、通知补投服务和组织页反馈。
