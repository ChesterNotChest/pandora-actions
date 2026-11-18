# Tasks

## 1. 范围与证据机制

- [x] 1.1 复核原 227 签名及排除依据，建立 method-scope、逐方法证据与批次运行记录，保留源/测试指纹与实测限制。
- [x] 1.2 明确 `complete_core_audit.py` 为历史本地辅助，不作为新增强制归档门禁；归档以逐方法用例/断言与真实回归为准，运行结果只写 `evidence/current-run-results.json` 与本任务清单，不写 test-plan；唯一报告仅在明确授权更新时修改。证据归属：本变更拥有共享 227 方法台账、覆盖率摘要、当前全量运行记录和唯一报告；`strengthen-backend-core-test-evidence` 只拥有其四个测试类/85 个定位。09394af1 的 1383/1 CSV/JUnit/JaCoCo/图/exit code/manifest 已移入 `evidence/historical/`，不得作为 current。

## 2. 分批测试

- [x] 2.1 实现 test-plan 中的 SessionBoundaryContractTest 与 PermissionBoundaryContractTest 共 25 个定位，定向 JUnit 已通过并逐项核对断言。
- [x] 2.2 B1 逐方法核验/补齐：B1 50 个纳入方法均已核实，1 个无输入方法排除；D-001 已实际修复并在全量回归中通过；B1 定向 172 通过。
- [x] 2.3 B2 逐方法核验/补齐：65 verified + 10 internal excluded，0 pending。10 个原 pending（`lockAssignees`、`listAssigneeIds(long)`、`relatedTaskIdsOfUser`、`canCreate`、`requiresReview` 2/3 参、`isExemptActor`、`encode`、`token` 两个重载）已按控制器调用链逐项核对：均无直接控制器门户入口，且无 SPEC 业务异常域；N/B 直接用例保留，E 不伪造，逐项证据见 `evidence/B2-pr75-method-evidence.json` 的 `exclusions`。同时补齐 B2 相关主规格 Scenario 的 test-plan 映射（Requirement/Scenario 分组校验 0 mismatch，234 个 locator 均存在）。最终单次合并定向复跑 220 个本地 JUnit 全通过（0 failure / 0 error / 0 skipped，exit 0）。
- [x] 2.4 B3 逐方法核验/补齐：B3 70 方法完成。原 5 pending 已复核：`CommentService.page/create`、`PersonCalendar.overview` 属门户且直接 N/B/E 已覆盖；`JournalWriter.rewrite`、`JournalService.save` 4 参为内部/兼容接缝，直接 N/B/E 保留但不计门户 pending。0f6577e3 并入的 9 个定位已逐项核对，对应 8 个门户方法与 1 个 `TeamRepository.findSummaries` 名称筛选支撑；门户方法均已有直接 N/B/E locator 与断言，无新增缺口。聚焦 `DepartmentServiceTest,TeamServiceTest,TagServiceTest,JournalReaderBoundaryTest,OrganizationReadVisibilitySqliteTest` 113/113 通过。B3 方法级为 68 verified + 2 internal excluded。
- [x] 2.5 B4 逐方法核验/补齐：B4 187/187 通过，20 verified + 9 verified_nb，2 项无外部输入方法排除。真实外部身份/部署联调按授权排除；`verified_nb` 不冒充异常用例通过。
- [x] 2.6 目标创建者校验：`GoalService` 生产装配使用用户事实做创建者存在性校验；单元 32 项、隔离 MySQL 9 项通过，无跳过。
- [x] 2.7 节假日冲突修复：冲突证据保留、冲突日期 UNKNOWN、旧完整快照不被覆盖；定向 96 项、离线导入 59 项断言通过。

## 3. 回归与报告

- [x] 3.1 最终门禁：当前后端源（最后触达 `pandora_server/src` 的 9d296b71；33b302c0 与 3a42284f 的后端树相同）完成全量 `clean verify`，1688 tests / 0 failure / 0 error / 1 skipped，exit 0；隔离 MySQL `pandora_test_final_1118`，真实模型专用测试因 `AI_REAL_MODEL_TEST` 未设置而跳过（另有两条模型 HTTP 200 日志，是否实际访问外部提供商未独立核实）；日志 `.cache/pr75-current-full-configured-1118.log`，Surefire 199 个 XML、JaCoCo 337 classes。运行记录与哈希见 `evidence/current-run-results.json`。
- [x] 3.2 唯一用例报告已按主规格归属、文件和方法展示用例表；对照方法台账补齐遗漏签名并修正参数写法。报告中可识别的测试定位已与本地 Surefire 结果交叉核对；匹配不替代断言语义审核，详见 `evidence/current-run-results.json`。
- [x] 3.3 已记录并回归的生产修复：D-001 事务边界、目标创建者校验、节假日冲突处理；三者均需合并评审。
- [x] 3.4 依据 `pr75-migration-retry.log` 单独重跑 9 个隔离 MySQL 迁移/大小写测试并成功：FeatTaskMigrationMysqlTest 1、TaskEffectiveEndTimeMigrationMysqlTest 1、TaskUserForeignKeyMigrationMysqlTest 3、UsernameCaseMigrationMysqlTest 1、UsernameCaseSensitivityMysqlTest 3。此前 integrated full 的 2 失败/9 错误/1 跳过仍是失败记录，不因此改写成全量成功。
- [x] 3.5 认证定向回归：补入一次性口令和认证指标边界测试后的代码上 82 tests / 0 failure / 0 error / 0 skipped，exit 0；仅 `AuthMetricsQueryTest` 与 `UserServiceTest` 两个类执行；日志 `.cache/pr75-auth-final-1118.log`。
- [ ] 3.6 更新后的 test-plan/proposal/design 重新独立审阅；当前 `review.md` 仅覆盖初始计划，不能作为归档批准。`strengthen-backend-core-test-evidence` 更新后同样需要新的 fresh-context independent review，旧批准不得复用。
- [ ] 3.7 官方 `openspec-verify-change` 工作流；未完成，不伪称已 verify。
- [x] 3.8 历史证据标定与台账统一：09394af1 基线的 1383/1 CSV、JUnit XML、JaCoCo、覆盖率图、中期报告 DOCX、退出码、publication/execution manifest 及 audit-B1..B4 移入 `evidence/historical/` 并保留哈希；`current-run-results.json` 记录当前 1688 run、Surefire/JaCoCo 摘要和历史 artifacts；`method-scope.csv` 统一 227 方法状态，0 pending/0 failed。

## Workflow follow-up

- 已提交到 `test-final-test` 并创建面向 `dev` 的 PR；未合并、未归档。本轮在隔离工作树本地提交，未推送。
- 官方 `openspec-verify-change` 未完成，不声称运行；归档前需补齐或明确记录不可用。
- test-plan 已收敛为 mapping-only；更新后的 test-plan/proposal/design 仍需新的独立审阅。
- B2 已结清（65 verified + 10 internal excluded）；B3 已结清（68 verified + 2 internal excluded）；当前 1688 全量已记录。3.6、3.7 在独立审阅/verify 完成前仍不勾选。
