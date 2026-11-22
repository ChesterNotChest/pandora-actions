# 归档核对

日期：2026-11-23。范围：分工 B 的既有规格及 A/B/C 接口整合。集成分支为 `feat/task-department-abc-integration`，保留原 PR #91 的提交；A 后合入产生的接缝在本分支补齐，不重写已合入历史。

- 七份 delta 已同步主规格；任务归属、负责人、只读权限、动态审核、已完成冻结、派生归档及版本要求保持原合同。
- 任务版本关系锁由 JPA 按数据库方言生成；真实 MySQL 的 `TaskHistoryMysqlTest` 30 项通过，覆盖顺延单版本、冻结与恢复边界。
- 正式应用导出两份 OpenAPI 快照并重新生成 Dart 客户端；正式导出及生成漂移检查通过，不含测试探针接口。
- 当前生成物上的相关 Dart 测试 140 项通过，`flutter analyze` 无问题；任务和日志 OpenAPI 合同测试合计 12 项通过。
- 目标 schema 的真实 MySQL/Spring 启动测试 12 项通过，覆盖旧模型拒绝及校验只读。

`OrganizationTaskNotificationSqliteTest` 8 项通过，真实 A→B→C 写事务验证顺延只改负责人并追加一个版本，不改创建人、部门、状态及轮次；完成/归档排除、个人十大归档清序、失败整体回滚和读取无写入均有断言。真实 MySQL 的 `TaskMergeCompositionMysqlTest` 5 项、`FrontendCredentialFlowMysqlTest` 1 项与 `OrganizationSummaryQueryTest` 3 项组合通过；保留合法组织分配、当前唯一审核人、验收终点、旧删除入口退役及会话生命周期断言。

主代理已核对整合改动及映射：282 个场景、581 行定位，576 行已确认，5 行未单列的 MySQL 全链原子性计划保留未勾选及 Coverage note；不把 SQLite 联合事务或分模块 MySQL 并发测试扩大为这些计划已运行。旧方法及退役依赖定位已替换。当前 13 个主规格及 sidecar 同步结果见 A 的归档核对。

完整 Flutter 回归另有 3 项失败（证书测试 setup/teardown 与缺少其他 change 的页面清单），原执行范围及结果保留在 review.md。后端无库环境全量曾为 1764 项、0 failure、9 个连接拒绝 error、313 skipped；其中 9 个用例已在隔离 MySQL 上组合通过，本轮没有重新执行配置数据库的后端全量，也未将历次定向结果拼成全量通过。
