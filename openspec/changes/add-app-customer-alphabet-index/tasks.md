# Tasks

## 1. 服务端名称排序与数据升级

- [ ] 1.1 实现名称分组和排序键，补齐 CustomerDirectoryMysqlTest 排序用例。运行该用例核对汉字、大小写、同名、多音字及 # 的稳定次序。（`backend--customer` / 按客户名称生成稳定目录 / 中英文及特殊名称）
- [ ] 1.2 增加兼容迁移及新建、编辑、导入共用的写入逻辑，提供可重跑的历史回填和回退说明。运行 CustomerDirectoryMysqlTest 与 CustomerImportMysqlTest 对应写入用例，核对并发改名保护、重复回填后空键及错键为零。（`backend--customer` / 按客户名称生成稳定目录 / 历史数据和各写入路径一致）

## 2. 可见目录与客户端契约

- [ ] 2.1 复用客户查看权限、关键词和字段投影，在同一快照聚合并读取目录。运行 CustomerHttpTest 与 CustomerDirectoryMysqlTest 对应授权用例，核对撤销、拒绝和隐藏字段。（`backend--customer` / 可见目录分页与分组位置 / 可见范围与名称匹配）
- [ ] 2.2 提供目录视图，计算分组位置、总数和标准分页。运行边界与位置用例，留存全量、稀疏授权、关键词及深分页查询计划，确认只读取目标页明细。（`backend--customer` / 可见目录分页与分组位置 / 全局位置与分页边界）
- [ ] 2.3 导出服务端 OpenAPI、同步 Flutter 快照和生成客户端，接入目录仓储。运行客户 API 仓储测试，核对非零页、首条位置及客户投影，检查旧列表接口无变更。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）

## 3. APP 浏览与搜索

- [ ] 3.1 新增目录专用控制器和懒加载分组列表，接入客户路由。运行直达远端分组用例，检查跨页请求顺序、反向补页、高亮和末组对齐。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）
- [ ] 3.2 实现右侧字母栏、拖动预览、松手定位、空组及取消保护。运行手势用例，核对单次跳转和客户卡片点击隔离。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 滑动索引和触达空组）
- [ ] 3.3 实现短屏选择面板、读屏语义及大字布局。运行短屏与语义导航用例，检查 # 可达且原详情入口有效。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 小屏及辅助操作）
- [ ] 3.4 联动搜索、清空、无匹配和查询轮次。运行乱序响应测试，核对关键词及启用字母集合。（`frontend--field-customer-list` / 名称搜索与目录状态 / 搜索后定位与恢复）
- [ ] 3.5 处理失败重试、目录变动和账号隔离。运行超时、403 和切换账号用例，确认无过期页或预览回流。（`frontend--field-customer-list` / 名称搜索与目录状态 / 重试和访问失效）
- [ ] 3.6 接入详情返回与写后刷新。运行详情返回和改名刷新用例，并检查新增匹配客户时原空组启用、总数加一且新 ID 只出现一次。（`frontend--field-customer-list` / 名称搜索与目录状态 / 详情返回与名称变更）

## 4. 回归与界面验收

- [ ] 4.1 在 pandora_server 运行 `./mvnw.cmd test` 并检查目录相关 MySQL 和 HTTP 测试实际执行，核对旧客户端仍可读取原列表。（`backend--customer` / 可见目录分页与分组位置 / 全局位置与分页边界）
- [ ] 4.2 在 pandora_actions 运行 `flutter test test/field/customers test/api_field/customer_api_repository_test.dart` 和 `flutter analyze`，检查原客户权限、新建和分页重试回归。提供常规屏、短屏大字、拖动、搜索空态及末组截图供审核。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 小屏及辅助操作）
- [ ] 4.3 联调验证首屏到 Z、回看前组及继续滚到 #，检查请求记录无中间页串行下载。执行 `openspec validate add-app-customer-alphabet-index --strict --no-interactive` 和 `git diff --check`。（`frontend--field-customer-list` / 客户名称分组与字母导航 / 从首屏直达未加载分组）

## Workflow follow-up

- 实施期间若调整需求、设计或测试映射，先重新独立评审。测试执行结果保留在日志中。
- 实施完成后使用官方 openspec-verify-change 流程。截图经用户审核通过后再提交与归档。
- 主规格同步成功后按 anvil-test-plan 更新两个受影响能力的测试映射。
