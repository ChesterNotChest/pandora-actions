# Tasks

## 1. 服务端名称排序与数据升级

- [ ] 1.1 实现版本固定的分组和排序算法。运行 `CustomerDirectoryMysqlTest::ordersCustomersByNameOnly`，核对字典音节上限、128 码点的 768/512 字节边界、末字符差异、同名及 # 的稳定次序。（`backend--customer` / 按客户名称生成稳定目录 / 中英文及特殊名称）
- [ ] 1.2 在新版本 Flyway Java 迁移内创建列、分批回填、逐行校验并建立最终约束和全列索引。运行 `CustomerDirectoryMigrationMysqlTest` 的 `migratesExistingDirectoryKeys` 与 `doesNotRewriteOnSecondMigrate`，检查升级结果、空键和非法键为零、原业务数据与授权不变、二次执行数为零。（`backend--customer` / 目录排序数据一次性前向迁移 / 存量客户升级与重复启动）
- [ ] 1.3 增加只读启动检查及停流、核验、前向恢复发布说明。运行 `CustomerDirectoryMigrationMysqlTest` 的 `resumesFailedBackfillForwardOnly` 与 `rejectsIncompleteDirectorySchemaAtStartup`，确认失败阻止开放，修复后仅向前完成目标结构，再部署匹配版本。（`backend--customer` / 目录排序数据一次性前向迁移 / 迁移中断或目标结构异常）
- [ ] 1.4 将普通新建、改名和 Web 导入新建接入同一排序算法。运行 `indexesManuallyCreatedCustomer`、`keepsDirectoryKeysCurrent`、`indexesImportedCustomerNames` 和 `migratesExistingDirectoryKeys`，对照历史客户检查新建键、改名换组及失败事务不改变分组。（`backend--customer` / 按客户名称生成稳定目录 / 历史数据和各写入路径一致）

## 2. 可见目录与客户端契约

- [ ] 2.1 复用客户查看权限、关键词和字段投影，在同一快照聚合并读取目录。运行 CustomerHttpTest 与 CustomerDirectoryMysqlTest 对应授权用例，核对撤销、拒绝和隐藏字段。（`backend--customer` / 可见目录分页与分组位置 / 可见范围与名称匹配）
- [ ] 2.2 提供目录视图，计算分组位置、总数和标准分页。运行边界与位置用例，留存全量、稀疏授权、关键词及深分页查询计划，确认只读取目标页明细。（`backend--customer` / 可见目录分页与分组位置 / 全局位置与分页边界）
- [x] 2.3 导出服务端 OpenAPI、同步 Flutter 快照和生成客户端，接入目录仓储。运行客户 API 仓储测试，核对非零页、首条位置及客户投影，检查其他消费者的列表契约无变更。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）
- [x] 2.4 在 `customer_api_repository_test.dart` 运行「目录不可用时不切换普通列表」，确认目录 404、403 及服务错误均不触发备用查询。（`backend--customer` / 目录排序数据一次性前向迁移 / 迁移中断或目标结构异常）

## 3. APP 浏览与搜索

- [x] 3.1 新增目录专用控制器和懒加载分组列表，接入客户路由。运行直达远端分组用例，检查跨页请求顺序、反向补页、高亮和末组对齐。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）
- [x] 3.2 实现右侧字母栏、拖动预览、松手定位、空组及取消保护。运行手势用例，核对单次跳转、客户卡片点击隔离、取消时滚动偏移及首行 ID 不变。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 滑动索引和触达空组）
- [x] 3.3 实现短屏选择面板、读屏语义及大字布局。运行短屏与语义导航用例，检查 # 可达且原详情入口有效。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 小屏及辅助操作）
- [x] 3.4 联动搜索、清空、无匹配和查询轮次。运行乱序响应测试，核对关键词及启用字母集合。（`frontend--field-customer-list` / 名称搜索与目录状态 / 搜索后定位与恢复）
- [x] 3.5 处理失败重试和账号隔离。运行超时、403 和切换账号用例，确认无过期页或预览回流。（`frontend--field-customer-list` / 名称搜索与目录状态 / 重试和访问失效）
- [x] 3.6 合并分页前检查重复 ID 及分组位置、数量和集合变化。运行「重复ID丢弃冲突页且仅恢复一次」和「分组位置变动重定位及目标消失」，确认作废旧页、按关键词定位一次、目标消失时回首组或空态、重复冲突提示手动刷新。（`frontend--field-customer-list` / 名称搜索与目录状态 / 重复客户或分组位置变化）
- [x] 3.7 接入会话内 `directoryRevision`、等待详情返回和新建对话框结果。运行导航与目录页面对应测试，核对页眉及系统返回、失败或取消不刷新、多次保存合并刷新、改名后分组迁移和新增匹配客户时字母启用、总数加一且新 ID 唯一。（`frontend--field-customer-list` / 名称搜索与目录状态 / 详情返回与名称变更）

## 4. 回归与界面验收

- [ ] 4.1 在配置隔离测试库与迁移库且 `PANDORA_MYSQL_TEST=true` 的 pandora_server 运行 `./mvnw.cmd test`。核对报告中迁移、写入、分页与授权测试实际执行并通过，跳过不算完成。验证独立列表消费者契约不变。（`backend--customer` / 可见目录分页与分组位置 / 全局位置与分页边界）
- [ ] 4.2 在 pandora_actions 运行 `flutter test test/field/customers test/api_field/customer_api_repository_test.dart` 和 `flutter analyze`，检查原客户权限、新建和分页重试回归。提供常规屏、短屏大字、拖动、搜索空态及末组截图供审核。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 小屏及辅助操作）
- [x] 4.3 联调验证首屏到 Z、回看前组及继续滚到 #，检查请求记录无中间页串行下载。执行 `openspec validate add-app-customer-alphabet-index --strict --no-interactive` 和 `git diff --check`。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）

## Workflow follow-up

- 实施期间若调整需求、设计或测试映射，先重新独立评审。测试执行结果保留在日志中。
- 实施完成后使用官方 openspec-verify-change 流程。截图经用户审核通过后再提交与归档。
- 主规格同步成功后按 anvil-test-plan 更新两个受影响能力的测试映射。
