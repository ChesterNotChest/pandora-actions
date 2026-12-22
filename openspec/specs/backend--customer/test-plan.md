# backend--customer Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::客户类型往返
- Assertion scope: 创建企业/个人客户后读取，名称、类型、联系人、合法 11 位手机号、地址、备注准确；不出现客户表会员 id 或资格缓存列。
- Coverage note: 现有定位仍断言合同组，需按新四 bool/当前关系模型改写；改写前不勾选。

#### Scenario: 字段边界与整单拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::字段边界与整单拒绝
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerFoundationMigrationMysqlTest.java::客户电话迁移按trim归一化
  - [x] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::未知字段/超限/空名整单拒绝，PATCH 缺省保持且空白清 null
- Assertion scope: 名称 128/129、类型空/非法、手机号 11 位合法/`111`/12 位、联系人/地址/备注超限时，合法值接受，非法返回 VALIDATION_FAILED 并定位字段，整单不写入；PATCH 缺省保持、空白/显式 null 清空电话；迁移按 TRIM 后新规则保存合法值、非法值置 null，不保留旧格式读取路径。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪`
- Assertion scope: 创始人全量读写；管理员仅本人有效关联；客户写请求 403；列表与详情同授权集合。
- Coverage note: 覆盖四个客户会员/统计字段可见性。

#### Scenario: 逐组字段不泄露

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段含会员日期返利与统计`
- Assertion scope: 联系人/电话、到期日/返利及两个统计分别按对应 bool 可见；地址/备注/无权组不序列化；`membershipBenefits` 永不出现。
- Coverage note: 客户字段裁剪替代旧关系列表断言。

#### Scenario: 撤销后分页与详情一致

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致`
- Assertion scope: 撤销后列表、total 排除客户，详情拒绝，旧缓存不恢复授权。
- Coverage note: 计划测试沿用现有行为，仅确认新字段不扩权。

#### Scenario: 两个统计分别按授权裁剪

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::两个统计独立授权的列表搜索详情投影`
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::任务内客户六项权限裁剪`
- Assertion scope: 固定客户关联，覆盖两个统计开关的 false/false、true/false、false/true、true/true；列表、搜索、详情及任务内客户读取仅序列化已授统计键，未授键不存在而非 0，total 保持；创始人始终看到两项。

### Requirement: 客户会员日期、权益返利与统计字段

#### Scenario: 正常维护会员日期、返利与统计

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::客户会员日期返利统计手工往返`
- Assertion scope: 创始人通过正常 create/PATCH 写入日期、金额、次数并读回；空日期为 null，过期日期仍可读，六项授权不因到期改变，无自动删除/通知；金额以字符串精确返回，覆盖非负、16位整数合法、17位整数/负数/超过2位小数拒绝且不写入，不新增独立会员身份字段。
- Coverage note: 会员身份的日期派生边界由本计划 frontend--field-customer-detail 的固定业务日纯派生测试覆盖，后端只存/返回 DATE，不新增身份字段。

### Requirement: 客户源订单时间只读元数据

#### Scenario: sourceOrderAt 只读

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::sourceOrderAt普通写拒绝且导入可读`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 普通 create/PATCH 带 sourceOrderAt 返回 VALIDATION_FAILED 并定位该字段，整单不写入；管理员导入后，由创始人通过普通接口读回 UTC 毫秒，不能被普通编辑改写。
- Coverage note: 已实现；不重复断言 A 的四个客户字段。

### Requirement: 按客户名称生成稳定目录

#### Scenario: 中英文及特殊名称

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::ordersCustomersByNameOnly`
- Assertion scope: 张三在 Z，alice 和阿明在 A，数字和符号在 #；多音字只入一个固定组，同名以标识区分，重复分页顺序一致，联系人和会员状态不影响分组。固定「重」取 Z，核对空白、大小写、组内全名拼音、原名、ID 次序和 # 末位。遍历固定字典核对规范化音节最长 6 字节；128 个「庄」产生 768 字节，128 个四字节补充字符产生 512 字节，核对只在末码点不同的长名仍完整排序。
- Coverage note: 隔离 MySQL 用例源码已创建；本机未配置隔离 MySQL，映射与断言待运行确认。

#### Scenario: 历史数据和各写入路径一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::migratesExistingDirectoryKeys`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::indexesManuallyCreatedCustomer`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::keepsDirectoryKeysCurrent`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::indexesImportedCustomerNames`
- Assertion scope: 通过真实 Flyway 升级前置库验证历史客户排序键，分别通过普通新建入口与 Web 导入提交新建同规则样本，核对查询可定位且与历史样本归组一致。改名成功后仅新组命中，改名失败时原名称、键和分组均不变。
- Coverage note: 隔离 MySQL 用例源码已创建；本机未配置隔离 MySQL，映射与断言待运行确认。

### Requirement: 目录排序数据一次性前向迁移

#### Scenario: 存量客户升级与重复启动

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::migratesExistingDirectoryKeys`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::doesNotRewriteOnSecondMigrate`
- Assertion scope: 在隔离的真实 MySQL 库用 Flyway 迁至目标前一版本，插入含授权关系、中英文、多音字、特殊字符及 128 码点边界的客户，再迁至目标。检查迁移结果成功且本次执行目标版本一次，历史表仅一条对应成功记录。逐 ID 比对预期组序、完整拼音键及原名字节，核对总数、ID 集合、业务字段（含 updated_at）及授权不变，空值、空串、超长、错键和非法组序均为零。检查最终类型、NOT NULL、CHECK 拒绝非法写入和四列索引顺序、无前缀。再次 migrate 执行数为零，成功记录仍唯一，数据快照不变。
- Coverage note: 隔离 MySQL 用例源码已创建；本机未配置隔离 MySQL，映射与断言待运行确认。

#### Scenario: 迁移中断或目标结构异常

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::resumesFailedBackfillForwardOnly`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::resumesAfterInvalidNameFix`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMigrationMysqlTest.java::rejectsIncompleteDirectorySchemaAtStartup`
  - [x] `pandora_actions/test/api_field/customer_api_repository_test.dart::目录不可用时不切换普通列表`
- Assertion scope: 制造回填校验失败，验证迁移报告原因、无目标成功记录、服务不就绪。按已完成阶段修复后向前续迁，验证已填行无损、缺失项补齐并通过目标校验。另在已迁库移除目标约束，断言只读启动检查报错并阻止开放，修复后才就绪。目录 404、403 或服务错误不向普通列表发送请求。
- Coverage note: 失败恢复与启动校验的隔离 MySQL 用例源码已创建但本机未执行，映射与断言待运行确认；客户端不可用分支已由 Flutter 用例覆盖。

### Requirement: 可见目录分页与分组位置

#### Scenario: 可见范围与名称匹配

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::scopesDirectoryToVisibleNames`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::excludesRevokedCustomersFromSections`
- Assertion scope: 只返回当前可见且名称匹配的客户；分组和总数不包含隐藏客户，未授权字段缺席，无会员信息仍可见基本资料；无查看权时拒绝读取。对比创始人与管理员的 items、sections、total，核对六项字段开关和拒绝响应。
- Coverage note: 隔离 MySQL 用例源码已创建；本机未配置隔离 MySQL，映射与断言待运行确认。

#### Scenario: 全局位置与分页边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::returnsGlobalOffsetsAndValidatesPaging`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::matchesPageRowsToSectionOffsets`
- Assertion scope: 每个非空组给出从零开始的首条全局位置和数量，各页分组信息一致，分页总数等于组数量之和；空结果无分组；默认第 0 页每页 20，页码非负且每页 1 至 100，越界返回参数错误，原列表契约不变。检查 1、100、0、101、负页号、last、items、空组跳过、各组首条与前缀和，原接口仍为标准分页。
- Coverage note: 隔离 MySQL 用例源码已创建；本机未配置隔离 MySQL，映射与断言待运行确认。
