# Proposal

## Why

用户已批准全量补测方案并要求开始执行。初始只有 17 个方法有完整三类语义证据；截至 2026-11-18，B1、B2、B3、B4 已执行多批定向与 MySQL 回归。当前逐方法证据：B1 50 verified / 1 out_of_scope、B2 65 verified / 10 internal excluded、B3 68 verified / 2 internal excluded、B4 20 verified + 9 verified_nb / 2 out_of_scope；合计 203 verified + 9 verified_nb + 12 internal excluded = 224 included，另有 3 out_of_scope = 227。当前后端源（最后触达 `pandora_server/src` 的 9d296b71；33b302c0 与 3a42284f 的后端树相同）全量 `clean verify` 为 1688 tests / 0 failure / 0 error / 1 skipped、exit 0，真实模型测试跳过；仍不能以全套通过或覆盖率替代逐方法证据。

## What Changes

- 按原 227 签名清单追溯，排除 3 个无输入方法，224 个纳入；按合同逐项审定不适用项并记录，不因失败排除。
- B1 认证/人员/权限审计、B2 目标任务历史通知、B3 组织日志事项标签、B4 时间 AI 日历四批核实现有断言，缺失时增加真实 JUnit 用例；B3 的 9 项门户读取/权限/过滤定位已按 2.4 逐项核对，不再作为 pending。
- D-001 已由真实测试复现并实际修复生产 `AuthService.refresh` 事务边界：事务内返回拒绝决策、提交防御性撤销，事务外抛 401；MySQL 3/3 通过。
- 目标创建者校验已落地：`GoalService` 生产装配要求用户事实依赖用于创建者存在性校验；单元 32 项、隔离 MySQL 9 项通过，无跳过。
- 节假日冲突修复已落地：同一年/两条记录的冲突证据保留，冲突日期查询为 UNKNOWN，不覆盖旧完整快照；定向 96 项、离线导入 59 项断言通过。
- 建立完整方法—用例证据及可执行检查，记录真实运行和排除；B2 的 10 个内部 helper 与 B3 的 2 个内部/兼容接缝按合同记为 internal excluded（N/B 保留，E 不伪造），B4 的 9 项仅 N/B 记 verified_nb，均不再以 pending 计。
- 暴露缺陷/规格矛盾写独立 MD；D-001 记录保留为已修复历史，其他真实外部联调按授权排除，本地 MySQL 事务/并发保留。

## Capabilities

### New Capabilities

无，测试与验证证据改进，skip_specs=true。

### Modified Capabilities

无，不改变现有业务要求。

## Impact

- 生产代码：
  - `pandora_server/src/com/pandora/server/services/AuthService.java`（D-001 事务边界修复）；
  - `pandora_server/src/com/pandora/server/services/GoalService.java` 及装配（创建者存在性校验）；
  - 节假日冲突相关 `HolidayCalendarConflict/HolidayCalendarService/来源加载`（冲突证据不覆盖旧快照，冲突日 UNKNOWN）。
- 测试与证据：`pandora_server` tests、`openspec/changes/complete-backend-core-test-coverage/evidence` 及唯一报告。唯一报告本轮未改；当前结果写入 `current-run-results.json`，09394af1 的 1383/1 产物移入 `evidence/historical/`。
- 证据归属：本变更拥有共享 227 方法台账、覆盖率摘要、当前全量运行记录和唯一报告；`strengthen-backend-core-test-evidence` 只拥有其四个测试类/85 个定位。
- 流程：已提交到 `test-final-test` 并创建面向 `dev` 的 PR；未合并、未归档。
- 无接口、迁移、生产配置或依赖修改。
