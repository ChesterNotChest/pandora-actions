# 归档核对

日期：2026-11-23。范围：分工 A 的既有规格及 A/B/C 接口整合。集成分支为 `feat/task-department-abc-integration`，基于已合入 A、B、C 的 `f75dc33f`；原 PR 提交和作者保留，不重写合入历史。

- 七份 delta 的要求与场景已同步主规格；`backend--role-permission` 和 `standard--backend-data-model-common` 与 B/C 的改动按要求合并，保留各自内容。
- 组织写命令显式传递真实操作者，接入 B 的顺延与 C 的开放请求修正；部门归档在组织锁和同一事务内清个人顺序。旧关系服务、旧权限 bean 和兼容构造已退役。
- `OrganizationPersonnelContractTest` 51 项、`OrganizationPersonnelSqliteTest` 14 项通过；源测试及映射核对保留各场景已有的 Coverage note。
- 隔离 MySQL 的 `OrganizationMigrationMysqlTest` 2 项通过；迁移门禁 Python 测试 17 项、部署合同测试 7 项通过。迁移文件未因整合改写。
- 生成契约、客户端和相关 Dart 测试纳入整合验证。D/E 的页面交互、视觉稿和截图验收仍由各自活动 change 承担。

`OrganizationTaskNotificationSqliteTest` 8 项通过：真实组织命令覆盖同部门换组审核人变化、跨部门负责人顺延、回池且负责人空缺时由创始人接管、离职/复职、团队停用、已完成冻结、部门归档清个人十大顺序、修正失败整体回滚、重复命令幂等与只读零写入；同时覆盖原评论不可用及同号跨类型评论过滤。没有以组织端口替身代替该联合链路。

主代理已核对整合改动、测试断言和本分工映射；279 个场景、433 行定位均已核对，具体共享或部分覆盖继续由 Coverage note 明示。A/B/C 共同同步 13 个主规格：129 条 delta 要求正文一致，119 条未变要求正文保留；957 个主场景均有映射，含 333 个未变场景的原映射。A/B/C 各自严格校验通过，主规格普通校验 66/66 通过。主规格严格校验另有 4 个要求正文长度警告，未为消除格式警告改写已确认要求。
