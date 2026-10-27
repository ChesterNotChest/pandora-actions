# Proposal

## Why

PR #44 技术审查复现了两个实现缺陷：人员详情刷新期间同月选日会丢弃当前授权拒绝或新资料；按日志 id 更新时，首次查找失败没有记录失败审计。两者均违反已有行为合同。

## What Changes

- 按实际请求范围标识人员日历窗口，同月选日不使有效刷新失效；保留目标、会话和跨窗口迟到响应隔离。
- 将按 id 更新日志的初始查找纳入 UPDATE 失败审计，保留原异常并避免重复记录。
- 增加异步时序及真实事务回归；同步 dev 的任务删除状态约束并保留现有审计。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。`frontend--field-person-calendar` 已要求授权拒绝清空及当前窗口刷新；`backend--admin-audit-log` 已要求已认证失败写入恰好一条安全审计。本变更声明 `skip_specs: true`，修正实现，不改变业务规则。

## Impact

人员详情窗口识别、日志写入服务及其测试；无 API、表结构、依赖或部署变更，历史归档保持不变。
