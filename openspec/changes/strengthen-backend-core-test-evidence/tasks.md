# Tasks

## 1. 独立输入分区测试

- [x] 1.1 实现 test-plan Mechanical checks 中 CoreInputPartitionTest，核对分页/口令准确输入和错误字段，运行该测试类验证。
- [x] 1.2 实现 test-plan 中 BusinessTimePartitionTest，核对时间偏移、精度及跨日/月的固定期望，运行该测试类验证。
- [x] 1.3 实现 test-plan 中 TaskReviewPolicyPartitionTest，核对职位临界及负身份短路，运行该测试类验证。
- [x] 1.4 实现 test-plan 中 JournalFacadePartitionTest，核对真实门面的转发、保存/投递顺序与失败副作用，运行该测试类验证。

## 2. 重新验证与证据报告

- [x] 2.1 复核 85 个新增测试的签名、输入、断言与定位，生成逐方法证据与全量未确认清单；不适用异常输入的方法明确分类。
- [x] 2.2 执行 test-plan 中 Maven clean verify，使用独立 MySQL 测试库，留存当前 Surefire 与 JaCoCo 结果，不能用历史结果替代。
- [x] 2.3 更新中期报告、CSV 与真实截图，比较首次结果，核对本次 tracked 修改仅含 tests/OpenSpec，并检查报告链接。

## Workflow follow-up

- 用户尚未授权提交/推送；本轮不归档，不进行远端操作。
- 当前可用技能及本机技能目录未找到 openspec-verify-change，未声称运行该官方工作流。真实 JUnit/MySQL、JaCoCo 和 openspec validate --strict 已执行；CLI 验证不能替代官方实现核验。后续归档前应补齐该工作流。本轮测试报告任务已完成。
