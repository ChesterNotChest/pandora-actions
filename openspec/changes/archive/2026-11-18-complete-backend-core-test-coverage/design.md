# Design

## Context

初始基线为 dev `09394af1`。后续已并入 B1–B4 补测、隔离 MySQL 回归及三项生产修复。当前逐方法证据：B1 50 verified / 1 out_of_scope、B2 65 verified / 10 internal excluded、B3 68 verified / 2 internal excluded、B4 25 verified + 4 verified_nb / 2 out_of_scope；合计 208 verified + 4 verified_nb + 12 internal excluded = 224 included，另有 3 out_of_scope = 227。2026-11-18 在最后触达后端源的 9d296b71 上完成全量 `clean verify`（33b302c0 与 3a42284f 的 pandora_server/src 与之相同）：1688 tests / 0 failure / 0 error / 1 skipped、exit 0，隔离 MySQL `pandora_test_final_1118`；真实模型专用测试因 `AI_REAL_MODEL_TEST` 未设置而跳过，本次无真实付费模型调用。该 1688 结果是**节假日来源自动抓取改造之前**的历史全量结果；改造后尚未重跑全量，当前只确认 `*Holiday*Test,BusinessTimePartitionTest` 定向 165 项通过（含节假日 113 项）。0f6577e3 的 1682 run（2 次真实模型成功）与 09394af1 的 1383/1 发布均为历史；1383/1 的 CSV/JUnit/JaCoCo/图/exit code/manifest 已移入 `evidence/historical/`。此前 integrated full 的 2 失败/9 错误/1 跳过（1647）与 1603/0/0/268 保留为历史；迁移/大小写测试按 `pr75-migration-retry.log` 单独重跑 9 项成功。详细证据在 `evidence/`，唯一用例报告为 `evidence/后端核心业务测试用例报告.md`（已按本轮 DateTimeException 越界证据与 165 定向运行更新）。

## Goals / Non-Goals

Goals：对所有纳入签名获得正常、边界、异常输入的至少 3 条可识别用例；复用经过输入/断言核实的既有用例；新测真实业务逻辑，检查副作用和异常合同；报告实测/静态/未验证区别。

Non-Goals：保证生产实现一定正确、用 NPE 凑数、把真实付费模型作为常规门禁、修改上一轮已完成变更、以未执行用例凑数、归档。D-001、目标创建者校验、节假日来源自动抓取属于实际生产修复，不是为让测试变绿而改代码。

## Decisions

1. 保留 227 原始签名。完整范围登记含纳入/排除理由；仅负责装配、纯类型转换或无法定义三类输入的方法按用户授权移出三类统计，性质/调用链测试继续保留。发现缺陷不能成为排除理由。
2. 证据行包含方法签名、case 名称、类别、具体输入/前置状态、预期、真实断言和源码定位、Mock 范围、当批运行结果。三个语义用例可以来自参数化或同一 `@Test` 的明确独立输入，不把循环次数加入 JUnit 总数。任何类别或断言未核实即 pending。
3. `complete_core_audit.py` 是历史本地辅助，不作为新增强制归档门禁；其缺失或旧输出不等同于方法失败。归档依据是逐方法用例、真实断言与真实回归。运行次数/结果只写 `evidence/current-run-results.json` 与 tasks，不写 test-plan；唯一报告仅在明确授权更新时修改。
4. D-001 修复 `AuthService.refresh` 的事务边界：`executeRefresh` 用 `TransactionTemplate` 开启事务，`refreshInTransaction` 在停用分支执行 `revokeAllOf` 后返回拒绝决策并正常提交，事务外再抛 401。保留回归测试，不弱化断言。
5. 目标创建者校验：`GoalService` 生产装配把用户事实作为创建者存在性校验的必需依赖，创建时校验创建者事实存在；单元 32、隔离 MySQL 9 通过。不得以缺失依赖的 NPE 充作业务异常。
6. 节假日来源自动抓取：holiday-cn 与 holiday-calendar 各自独立解析年度 JSON；年度文件允许包含上一年 12 月日期，同一日期由较新年度文件覆盖旧值；两个来源分别用次年文件探测覆盖边界，404 时安全截止。服务启动使用本地基线，后台定期刷新；失败保留上一份成功快照并按日期主备降级。旧离线 tools 已删除；节假日定向 113 项通过，与 BusinessTimePartitionTest 合并的最新定向 165 项通过。
7. 本地 MySQL 用独立 schema，事务/并发通过 Spring 代理。常规测试用受控 HTTP/模型替身；改造前 1688 全量未记录真实付费模型调用，专用 real-model 验收仍由环境变量显式启用，未配置时跳过；历史 0f6577e3 的 1682 run 曾记录 2 次真实模型成功调用，不能移作当前结果。JVM 版本在报告明示；JDK17 实际运行、真实外部身份/部署未验证不冒充验证。
8. 每批先定向测试和证据检查，最后全套 `clean verify` 及 JaCoCo；历史 1383/1 XML/CSV/图/中期报告 DOCX/manifest 归档到 `historical/`，改造前 1688 结果不与旧 XML 拼接；改造后尚未重跑全量，当前确认节假日与时间定向 165 项（含节假日 113 项）。B2 10 个内部 helper、B3 2 个内部/兼容接缝记 internal excluded，B4 4 项仅 N/B 记 verified_nb（5 项已补 DateTimeException 越界证据）；均不再以 pending 计。
9. 新增/改名的测试定位必须回写 test-plan 并重新独立审阅；当前 review 仅覆盖初始计划，不能用于归档。
10. 证据归属：本变更拥有共享 227 方法台账、覆盖率摘要、改造前历史全量运行记录和唯一报告；`strengthen-backend-core-test-evidence` 只拥有其四个测试类/85 个定位。

## Risks / Trade-offs

- 直接调用候选不证明目标方法断言，HTTP/fixture 间接路径需逐条确认；结构检查不能替代人工核验。
- 纯内部方法异常域不一定存在；排除必须有具体合同解释，保留风险与替代验证。
- 真实模型调用不作为常规门禁；本地仍需验证模型失败、归因/结构错误和事务行为，单次成功调用不替代这些验证。
- D-001 修复改变了 `AuthService.refresh` 的事务开启方式；目标创建者校验增加了装配依赖；节假日冲突改变了来源加载/快照合并路径。三者均需合并评审确认调用方兼容性。
- 独立 plan review 仍只覆盖初始计划；`strengthen-backend-core-test-evidence` 更新后也需新的独立审阅。官方 `openspec-verify-change` 未完成。不伪称已审阅或已 verify，不归档；真实 JUnit/MySQL 与 CLI validate 另行执行。
