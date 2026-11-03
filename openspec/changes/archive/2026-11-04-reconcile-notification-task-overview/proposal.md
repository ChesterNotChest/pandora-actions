# Proposal

## Why

通知分支合入最新任务列表时，旧总表规格仍把首页铃铛作为审核列表入口，与已交付通知中心冲突。历史场景映射也存在总套件占位和失效定位，需要在本轮审查前逐项核对。

## What Changes

- 首页铃铛继续进入通知中心；总表的状态及可见范围预选仅保留为旧审核上下文的兼容能力，主规格 Purpose 同步消除旧铃铛入口表述。
- 保留普通列表的我的任务范围、搜索筛选、空态与返回语义，合并日志全文的通知校验和来源返回处理。
- 补全本次六项通知关联能力的未确认测试映射，缺失断言以业务场景测试补齐。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-task-overview`：解除旧铃铛入口表述，保留兼容审核上下文与普通入口的边界。

## Impact

员工端路由、任务列表与通知集成测试。补全 `backend--task`、`backend--notification`、`frontend--field-task-detail`、`frontend--field-home`、`frontend--field-navigation`、`frontend--field-notification` 的主规格测试侧文件；这些能力的既有业务合同不因此放宽。
