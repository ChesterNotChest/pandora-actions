# 本地验证

日期：2026-10-22。

- 专用 MySQL 127.0.0.1:13317，测试库 `pandora_test_annotation_decisions`。未操作生产数据库。
- `AnnotationMysqlTest` 与 `AnnotationMigrationMysqlTest` 共 18 项通过：百万长度接收／超限拒绝、真实存储、创建和改名重名返回 409、自身改色、删除后复用、并发同名仅一个成功、旧重复数据阻止 V29 且不删除旧标签，以及原有权限、顺序、并发与升级回归。
- `flutter test --no-pub test/field/annotations test/api_field/annotation_api_test.dart`：13 项通过，包括超过旧 2000 上限的评论发表。
- `flutter analyze --no-pub`：无问题。
- OpenAPI 请求／响应形状不变；未手改或重新生成无变化的客户端。
- 两项用户决策已写入主规格，已解决问题从 `QUESTIONS.md` 移除，旧归档保留原样。

首次全量执行暴露了重复使用测试库时固定样例名称冲突，以及测试 Spring 上下文耗尽 MySQL 连接额度。已为样例生成独立名称，并仅调整本次专用测试实例的临时连接额度后重新执行。生产配置未改动。

验证范围是本地服务／数据库及 Flutter 组件，不代表远程 CI、真实手机端到端或生产升级成功；旧库同名数据的取舍不由迁移自动决定。MySQL DDL 非整体事务，部署时须检查迁移历史并先处理重复数据。

最终 mvn -B -o -f pandora_server/pom.xml verify：795 项，0 失败、0 错误、1 项既有跳过，构建成功。主规格 54 项、当前 change 1 项严格校验通过。
