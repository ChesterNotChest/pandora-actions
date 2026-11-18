# Proposal

## Why

中期报告的测试调用候选不足以确认每个核心方法的正常、边界、异常用例。用户要求再次测试并尽量补齐真实缺口，不能用总数或命名标签宣称全面达标。旧 1383/1 基线（1 个真实失败、1 个真实模型跳过）和 0f6577e3 的 1682 运行都是历史；1688 tests / 0 failure / 0 error / 1 skipped、exit 0（真实模型测试跳过）是**节假日来源自动抓取改造之前**的共享全量结果。改造后尚未重跑全量，当前只确认 `*Holiday*Test,BusinessTimePartitionTest` 定向 165 项通过（含节假日 113 项），不能声称全量通过。

## What Changes

- 复核现有测试断言，补充基础规则、时间处理、任务审核以及日志门面的独立 JUnit 用例。
- 补测真实生产方法，只替换其依赖，明确无参数方法没有输入异常等不适用情况。
- 引用 `complete-backend-core-test-coverage` 拥有的共享全量证据 `openspec/changes/complete-backend-core-test-coverage/evidence/current-run-results.json` 中的四个类级结果；该共享记录由 `complete-backend-core-test-coverage` 拥有并写入，本变更只引用、不写入；不修改唯一用例报告。
- `complete-backend-core-test-coverage` 已将 09394af1 基线的 1383/1 CSV、JUnit XML、JaCoCo、覆盖率图、中期报告 DOCX、退出码和 manifest 移入 `evidence/historical/`，保留原始文件与哈希，不得标为 current。
- 本变更只拥有四个测试类及 85 个测试定位；共享全量记录、227 方法台账、覆盖率摘要、唯一报告归 `complete-backend-core-test-coverage`。
- 不修改业务代码；仅在隔离工作树本地提交，不推送。

## Capabilities

### New Capabilities

无。测试与证据改进，设置 skip_specs: true。

### Modified Capabilities

无。验证现有规则，不改变任何对外业务要求。

## Impact

仅后端 tests、本 OpenSpec 变更记录及共享 evidence 的当前/历史标记。无新增依赖、迁移、接口或生产代码修改；已消失的本地统计脚本不再引用。
