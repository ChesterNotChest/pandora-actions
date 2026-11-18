# Tasks

## 1. 范围与证据机制

- [x] 1.1 复核原 227 签名及排除依据，建立 method-scope、逐方法证据与批次运行记录，保留源/测试指纹与实测限制。
- [x] 1.2 明确 `complete_core_audit.py` 为历史本地辅助，不作为新增强制归档门禁；归档以逐方法用例/断言与真实回归为准，运行结果只写 `evidence/current-run-results.json` 与本任务清单，不写 test-plan；唯一报告仅在明确授权更新时修改。证据归属：本变更拥有共享 227 方法台账、覆盖率摘要、当前全量运行记录和唯一报告；`strengthen-backend-core-test-evidence` 只拥有其四个测试类/85 个定位。09394af1 的 1383/1 CSV/JUnit/JaCoCo/图/exit code/manifest 已移入 `evidence/historical/`，不得作为 current。

## 2. 分批测试

- [x] 2.1 实现 test-plan 中的 SessionBoundaryContractTest 与 PermissionBoundaryContractTest 共 25 个定位，定向 JUnit 已通过并逐项核对断言。
- [x] 2.2 B1 逐方法核验/补齐：B1 50 个纳入方法均已核实，1 个无输入方法排除；D-001 已实际修复并在全量回归中通过；B1 定向 172 通过。
- [x] 2.3 B2 逐方法核验/补齐：65 verified + 10 internal excluded，0 pending。10 个原 pending（`lockAssignees`、`listAssigneeIds(long)`、`relatedTaskIdsOfUser`、`canCreate`、`requiresReview` 2/3 参、`isExemptActor`、`encode`、`token` 两个重载）已按控制器调用链逐项核对：均无直接控制器门户入口，且无 SPEC 业务异常域；N/B 直接用例保留，E 不伪造，逐项证据见 `evidence/B2-pr75-method-evidence.json` 的 `exclusions`。同时补齐 B2 相关主规格 Scenario 的 test-plan 映射（Requirement/Scenario 分组校验 0 mismatch，234 个 locator 均存在）。最终单次合并定向复跑 220 个本地 JUnit 全通过（0 failure / 0 error / 0 skipped，exit 0）。
- [x] 2.4 B3 逐方法核验/补齐：B3 70 方法完成。原 5 pending 已复核：`CommentService.page/create`、`PersonCalendar.overview` 属门户且直接 N/B/E 已覆盖；`JournalWriter.rewrite`、`JournalService.save` 4 参为内部/兼容接缝，直接 N/B/E 保留但不计门户 pending。0f6577e3 并入的 9 个定位已逐项核对，对应 8 个门户方法与 1 个 `TeamRepository.findSummaries` 名称筛选支撑；门户方法均已有直接 N/B/E locator 与断言，无新增缺口。聚焦 `DepartmentServiceTest,TeamServiceTest,TagServiceTest,JournalReaderBoundaryTest,OrganizationReadVisibilitySqliteTest` 113/113 通过。B3 方法级为 68 verified + 2 internal excluded。
- [x] 2.5 B4 逐方法核验/补齐：当前 `*Holiday*Test,BusinessTimePartitionTest` 定向 165/165 通过；B4 为 25 verified + 4 verified_nb，2 项无外部输入方法排除。`dateOf`、`withTimeOfDayFrom`、`effectiveEnd`、`startOfNextMonth`、`formatInstant` 已由 BusinessTimePartitionTest 的 DateTimeException 越界用例补 E；其余 4 项确无异常域，保留 verified_nb 说明。真实外部身份/部署联调按授权排除；`verified_nb` 不冒充异常用例通过。
- [x] 2.6 目标创建者校验：`GoalService` 生产装配使用用户事实做创建者存在性校验；单元 32 项、隔离 MySQL 9 项通过，无跳过。
- [x] 2.7 节假日来源后端自动抓取调整：holiday-cn 与 holiday-calendar 各自独立适配，后台每次按“来源最早记录年份..业务当前年份”刷新且跨年动态重算；holiday-calendar 最早年份为 2000（含 2000/2001），运行时跟随 `@latest` 并保持严格校验；holiday-cn 使用较新年度文件且次年文件按公布情况处理；启动本地基线、失败保留和主备降级保留；移除人为 50 年上限。旧 `tools/holiday-import` 实现删除，fixtures/license 迁至 `src/test/resources/holiday-source`；holiday-calendar 允许上一年 12 月真实跨年日期并由较新年度覆盖；节假日定向 113 项通过，与 BusinessTimePartitionTest 合并的最新定向 165 项通过。

## 3. 回归与报告

- [x] 3.1 当前全量门禁（2026-11-18T15:58:41+08:00）：运行时代码树 HEAD 65315df2；命令 `mvnw.cmd -B -ntp -Dspring.datasource.password= clean verify`；设置 `PANDORA_MYSQL_TEST=true`、`DB_HOST=127.0.0.1`、`DB_PORT=3306`、`DB_USER=root`、空密码、`DB_NAME`/`TEST_DB_NAME=pandora_test_final_1118`、`TEST_MIGRATION_DB_NAME=pandora_test_final_migration_1118`；1715 tests / 0 failure / 0 error / 1 skipped（唯一跳过 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`，因 `AI_REAL_MODEL_TEST` 未设置），exit 0；日志 `.cache/pr75-full-current-mysql-1118.log`；归档报告文档变动未提交。改造前 1688 结果保留为历史，不作为当前全量结果。
- [x] 3.2 唯一用例报告已按主规格归属、文件和方法展示用例表；对照方法台账补齐遗漏签名并修正参数写法。报告中可识别的测试定位已与本地 Surefire 结果交叉核对；匹配不替代断言语义审核，详见 `evidence/current-run-results.json`。
- [x] 3.3 已记录并回归的生产修复：D-001 事务边界、目标创建者校验、节假日来源自动抓取；三者均需合并评审。
- [x] 3.4 依据 `pr75-migration-retry.log` 单独重跑 9 个隔离 MySQL 迁移/大小写测试并成功：FeatTaskMigrationMysqlTest 1、TaskEffectiveEndTimeMigrationMysqlTest 1、TaskUserForeignKeyMigrationMysqlTest 3、UsernameCaseMigrationMysqlTest 1、UsernameCaseSensitivityMysqlTest 3。此前 integrated full 的 2 失败/9 错误/1 跳过仍是失败记录，不因此改写成全量成功。
- [x] 3.5 认证定向回归：补入一次性口令和认证指标边界测试后的代码上 82 tests / 0 failure / 0 error / 0 skipped，exit 0；仅 `AuthMetricsQueryTest` 与 `UserServiceTest` 两个类执行；日志 `.cache/pr75-auth-final-1118.log`。
- [ ] 3.7 官方 `openspec-verify-change` 工作流；未完成，不伪称已 verify。
- [x] 3.8 历史证据标定与台账统一：09394af1 基线的 1383/1 CSV、JUnit XML、JaCoCo、覆盖率图、中期报告 DOCX、退出码、publication/execution manifest 及 audit-B1..B4 移入 `evidence/historical/` 并保留哈希；`current-run-results.json` 中 1688 run 标为 `previous_full_run_1688` 历史结果；当前全量为 1715 tests / 0 failure / 0 error / 1 skipped，exit 0；另保留节假日与时间定向 165 项。`method-scope.csv` 统一 227 方法状态，0 pending/0 failed。

## Workflow follow-up

- 已提交到 `test-final-test` 并创建面向 `dev` 的 PR；未合并、未归档。本轮在隔离工作树本地提交，未推送。
- 官方 `openspec-verify-change` 未完成，不声称运行；归档前需补齐或明确记录不可用。
