# Test Plan

## frontend--field-customer-list

### Requirement: 客户名称分组与字母导航

#### Scenario: 从首屏直达未加载分组

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::直达远端分组并双向跨页`
  - [x] `pandora_actions/test/api_field/customer_api_repository_test.dart::目录页解析分组位置及分页`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::旧定位结果不能覆盖更新的组选择`
- Assertion scope: 直接定位 Z 组标题与第一条客户，无需依次加载中间页；向上可查看前组，向下可到 #，当前字母随顶部组更新，无重复或遗漏。以 Z 的 firstOffset=43、size=20 核对直达 page=2 页内第 4 条，记录请求序列、相邻行 ID 与末组对齐。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

#### Scenario: 滑动索引和触达空组

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::滑动预览松手定位与空组保护`
- Assertion scope: 滑动时预览字母，松开仅定位 M 一次；空组置灰且不跳转，不触发客户详情；取消手势保持原位置。从非零位置开始拖动并取消，断言预览消失，滚动像素偏移、顶部客户 ID 与高亮均不变。核对拖动和取消期间零请求，仅在有效落点请求未缓存页。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

#### Scenario: 小屏及辅助操作

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::短屏和语义导航可达末组`
- Assertion scope: 仍可选择每个非空组，包括 #；索引不遮挡名称和操作，客户行仍能按原客户标识打开详情。短屏大字和语义树均验证选择面板、点击区域与完整名称。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

### Requirement: 名称搜索与目录状态

#### Scenario: 搜索后定位与恢复

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::关键词与索引联动并丢弃迟到响应`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::清空搜索回首组而不复用旧定位`
- Assertion scope: 字母只跳转匹配结果且保留关键词；清空后恢复全部可见客户并回到首组，旧响应不覆盖；无匹配时显示空态且无法跳转。验证「商贸」仅启用 A/Z，倒序完成响应，空结果禁用全部字母。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

#### Scenario: 重试和访问失效

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::跨组失败重试与失权清理`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::可见页失败后等待显式重试不再自动请求`
- Assertion scope: 普通失败保留已有内容、位置和关键词，可重试目标页；失权或切换账号立即清空旧条目、索引和预览，延迟响应不得恢复它们。模拟超时、重试成功、403、账号切换和旧请求迟到。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。已有「列表失败分页与搜索」只覆盖原分页重试。

#### Scenario: 重复客户或分组位置变化

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::重复ID丢弃冲突页且仅恢复一次`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::分组位置变动重定位及目标消失`
- Assertion scope: 分别制造组计数不变但跨页 ID 重复、同页重复、Z 首位从 43 移至 39、分组数量或集合变化。断言不拼接冲突页，旧缓存和迟到响应不再展示，沿用关键词只重建一次目录，Z 改定位到第 1 页下标 19。目标消失回首个非空组，全空显示空态；恢复中再次冲突停止自动请求，提示手动刷新。原页正常重取不触发恢复。
- Coverage note: 两个场景分支的用例已创建并通过，覆盖请求顺序与最终渲染 ID。

#### Scenario: 详情返回与名称变更

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::详情返回和改名刷新`
  - [x] `pandora_actions/test/field/customers/customer_navigation_test.dart::搜索结果详情返回按会话变更刷新`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::新建匹配客户后启用原空组`
- Assertion scope: 分别通过页眉和系统返回。只读、取消或失败时计数不变，无重查，保留关键词与位置；保存成功递增，同一次详情多次保存返回仅按原条件刷新一次，切换账号后不恢复旧状态。改名后同一 ID 仅出现于匹配的新组，旧组清空则禁用，不再命中时移除。新建匹配客户使原空组启用、总数加一且新 ID 只出现一次，取消新建不刷新。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

## backend--customer

### Requirement: 按客户名称生成稳定目录

#### Scenario: 中英文及特殊名称

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::ordersCustomersByNameOnly`
- Assertion scope: 张三在 Z，alice 和阿明在 A，数字和符号在 #；多音字只入一个固定组，同名以标识区分，重复分页顺序一致，联系人和会员状态不影响分组。固定「重」取 Z，核对空白、大小写、组内全名拼音、原名、ID 次序和 # 末位。遍历固定字典核对规范化音节最长 6 字节；128 个「庄」产生 768 字节，128 个四字节补充字符产生 512 字节，核对只在末码点不同的长名仍完整排序。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

#### Scenario: 历史数据和各写入路径一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::migratesExistingDirectoryKeys`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::indexesManuallyCreatedCustomer`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::keepsDirectoryKeysCurrent`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::indexesImportedCustomerNames`
- Assertion scope: 通过真实 Flyway 升级前置库验证历史客户排序键，分别通过普通新建入口与 Web 导入提交新建同规则样本，核对查询可定位且与历史样本归组一致。改名成功后仅新组命中，改名失败时原名称、键和分组均不变。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。

### Requirement: 目录排序数据一次性前向迁移

#### Scenario: 存量客户升级与重复启动

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::migratesExistingDirectoryKeys`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::doesNotRewriteOnSecondMigrate`
- Assertion scope: 在隔离的真实 MySQL 库用 Flyway 迁至目标前一版本，插入含授权关系、中英文、多音字、特殊字符及 128 码点边界的客户，再迁至目标。检查迁移结果成功且本次执行目标版本一次，历史表仅一条对应成功记录。逐 ID 比对预期组序、完整拼音键及原名字节，核对总数、ID 集合、业务字段（含 updated_at）及授权不变，空值、空串、超长、错键和非法组序均为零。检查最终类型、NOT NULL、CHECK 拒绝非法写入和四列索引顺序、无前缀。再次 migrate 执行数为零，成功记录仍唯一，数据快照不变。
- Coverage note: 迁移用例源码已新增，使用真实 Flyway 迁移链；本地未配置隔离 MySQL 未执行。

#### Scenario: 迁移中断或目标结构异常

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::resumesFailedBackfillForwardOnly`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::resumesAfterInvalidNameFix`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::rejectsIncompleteDirectorySchemaAtStartup`
  - [x] `pandora_actions/test/api_field/customer_api_repository_test.dart::目录不可用时不切换普通列表`
- Assertion scope: 制造回填校验失败，验证迁移报告原因、无目标成功记录、服务不就绪。按已完成阶段修复后向前续迁，验证已填行无损、缺失项补齐并通过目标校验。另在已迁库移除目标约束，断言只读启动检查报错并阻止开放，修复后才就绪。目录 404、403 或服务错误不向普通列表发送请求。
- Coverage note: 客户端请求断言已创建并通过；失败恢复与启动校验用例源码已新增，本地未配置隔离 MySQL 未执行。

### Requirement: 可见目录分页与分组位置

#### Scenario: 可见范围与名称匹配

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::scopesDirectoryToVisibleNames`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::excludesRevokedCustomersFromSections`
- Assertion scope: 只返回当前可见且名称匹配的客户；分组和总数不包含隐藏客户，未授权字段缺席，无会员信息仍可见基本资料；无查看权时拒绝读取。对比创始人与管理员的 items、sections、total，核对六项字段开关和拒绝响应。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。原列表授权用例未覆盖目录分组计数。

#### Scenario: 全局位置与分页边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::returnsGlobalOffsetsAndValidatesPaging`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::matchesPageRowsToSectionOffsets`
- Assertion scope: 每个非空组给出从零开始的首条全局位置和数量，各页分组信息一致，分页总数等于组数量之和；空结果无分组；默认第 0 页每页 20，页码非负且每页 1 至 100，越界返回参数错误，原列表契约不变。检查 1、100、0、101、负页号、last、items、空组跳过、各组首条与前缀和，原接口仍为标准分页。
- Coverage note: 以上用例已创建并通过 `flutter test`/`dart analyze`。
