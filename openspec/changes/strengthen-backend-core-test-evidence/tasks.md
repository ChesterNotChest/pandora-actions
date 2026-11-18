# Tasks

## 1. 独立输入分区测试

- [x] 1.1 实现 test-plan Mechanical checks 中 CoreInputPartitionTest，核对分页/口令准确输入和错误字段，运行该测试类验证。
- [x] 1.2 实现 test-plan 中 BusinessTimePartitionTest，核对时间偏移、精度及跨日/月的固定期望，运行该测试类验证。
- [x] 1.3 实现 test-plan 中 TaskReviewPolicyPartitionTest，核对职位临界及负身份短路，运行该测试类验证。
- [x] 1.4 实现 test-plan 中 JournalFacadePartitionTest，核对真实门面的转发、保存/投递顺序与失败副作用，运行该测试类验证。

## 2. 重新验证与证据报告

- [x] 2.1 复核 85 个命名测试的签名、输入、断言与定位；85 个定位均存在于当前源码并含直接断言，随共享全量运行 85/85 通过；不把共享 227 方法台账算作本变更产出。
- [x] 2.2 引用共享全量 clean verify（当前后端源 1688 tests / 0 failure / 0 error / 1 skipped，exit 0；隔离 MySQL `pandora_test_final_1118`）；本变更四个类 85/85 通过，类级 Surefire 与同次 JaCoCo 记录见共享 `current-run-results.json`；未用 1383/1 历史结果替代。
- [x] 2.3 更新共享证据中的当前结果与历史标记；比较 1383/1 历史基线（1 失败/1 跳过）与 1688/0/0/1 当前结果；不修改唯一用例报告、不修改生产代码；核对 tracked 修改仅含 tests/OpenSpec/evidence。
- [x] 2.4 将 09394af1 的 1383/1 CSV/JUnit/JaCoCo/覆盖率图/中期报告 DOCX/退出码/两份 manifest/audit-B1..B4 移入 `complete-backend-core-test-coverage/evidence/historical/`，保留原始文件与哈希；统一 `method-scope.csv` 台账为 203 verified + 9 verified_nb + 15 excluded（12 internal excluded + 3 out_of_scope），0 pending/0 failed。

## 3. 独立 review

- [ ] 3.1 由新的 fresh-context independent reviewer 审阅更新后的 proposal/design/test-plan/tasks，覆盖 85 个 locator、证据归属和历史/当前边界；旧 `review.md` 不得作为归档批准。

## Workflow follow-up

- 原计划不提交/推送；当前用户已授权在隔离工作树本地提交，不推送、不归档、不操作远端。
- 官方 `openspec-verify-change` 未执行，不声称已 verify；真实 JUnit/MySQL、JaCoCo 和 `openspec validate --strict` 另行记录，CLI 验证不能替代官方实现核验。归档前需补齐。
- 本变更只拥有四个测试类和 85 个定位；共享全量/覆盖率/227 方法台账/唯一报告归 `complete-backend-core-test-coverage`。
- 独立 review 未完成；更新后的计划必须先由新的 fresh-context reviewer 审阅，旧 review 不得作为批准。
