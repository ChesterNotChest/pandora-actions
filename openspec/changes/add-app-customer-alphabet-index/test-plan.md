# Test Plan

## frontend--field-customer-list

### Requirement: 客户名称分组与字母导航

#### Scenario: 从首屏直达未加载分组

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::直达远端分组并双向跨页`
  - [ ] `pandora_actions/test/api_field/customer_api_repository_test.dart::目录页解析分组位置及分页`
- Assertion scope: 直接定位 Z 组标题与第一条客户，无需依次加载中间页；向上可查看前组，向下可到 #，当前字母随顶部组更新，无重复或遗漏。以 Z 的 firstOffset=43、size=20 核对直达 page=2 页内第 4 条，记录请求序列、相邻行 ID 与末组对齐。
- Coverage note: 以上定位为计划新增用例，尚未创建。

#### Scenario: 滑动索引和触达空组

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::滑动预览松手定位与空组保护`
- Assertion scope: 滑动时预览字母，松开仅定位 M 一次；空组置灰且不跳转，不触发客户详情；取消手势保持原位置。核对拖动期间零请求、取消预览消失、仅在有效落点请求未缓存页。
- Coverage note: 以上定位为计划新增用例，尚未创建。

#### Scenario: 小屏及辅助操作

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::短屏和语义导航可达末组`
- Assertion scope: 仍可选择每个非空组，包括 #；索引不遮挡名称和操作，客户行仍能按原客户标识打开详情。短屏大字和语义树均验证选择面板、点击区域与完整名称。
- Coverage note: 以上定位为计划新增用例，尚未创建。

### Requirement: 名称搜索与目录状态

#### Scenario: 搜索后定位与恢复

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::关键词与索引联动并丢弃迟到响应`
- Assertion scope: 字母只跳转匹配结果且保留关键词；清空后恢复全部可见客户并回到首组，旧响应不覆盖；无匹配时显示空态且无法跳转。验证「商贸」仅启用 A/Z，倒序完成响应，空结果禁用全部字母。
- Coverage note: 以上定位为计划新增用例，尚未创建。

#### Scenario: 重试和访问失效

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::跨组失败重试与失权清理`
- Assertion scope: 普通失败保留已有内容、位置和关键词，可重试目标页；失权或切换账号立即清空旧条目、索引和预览，延迟响应不得恢复它们。模拟超时、重试成功、403、账号切换和旧请求迟到。
- Coverage note: 以上定位为计划新增用例，尚未创建。已有「列表失败分页与搜索」只覆盖原分页重试。

#### Scenario: 详情返回与名称变更

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_directory_page_test.dart::详情返回和改名刷新`
- Assertion scope: 无修改时保留关键词与位置；写入成功后按当前条件刷新，客户只出现在匹配的新组，空组索引同步失效。保持搜索条件并核对改名前后同一 ID、分组变化和总数。
- Coverage note: 以上定位为计划新增用例，尚未创建。

## backend--customer

### Requirement: 按客户名称生成稳定目录

#### Scenario: 中英文及特殊名称

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::ordersCustomersByNameOnly`
- Assertion scope: 张三在 Z，alice 和阿明在 A，数字和符号在 #；多音字只入一个固定组，同名以标识区分，重复分页顺序一致，联系人和会员状态不影响分组。固定首选多音字样本，核对空白、大小写、组内全名拼音、原名、ID 次序和 # 末位。
- Coverage note: 以上定位为计划新增用例，尚未创建。

#### Scenario: 历史数据和各写入路径一致

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::keepsDirectoryKeysCurrent`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::indexesImportedCustomerNames`
- Assertion scope: 历史与新增客户均可定位，名称变化后新查询只在新组命中，失败写入不改变原分组。检查回填重复执行、128 码点、改名回滚和导入新建。
- Coverage note: 以上定位为计划新增用例，尚未创建。

### Requirement: 可见目录分页与分组位置

#### Scenario: 可见范围与名称匹配

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::scopesDirectoryToVisibleNames`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::excludesRevokedCustomersFromSections`
- Assertion scope: 只返回当前可见且名称匹配的客户；分组和总数不包含隐藏客户，未授权字段缺席，无会员信息仍可见基本资料；无查看权时拒绝读取。对比创始人与管理员的 items、sections、total，核对六项字段开关和拒绝响应。
- Coverage note: 以上定位为计划新增用例，尚未创建。原列表授权用例未覆盖目录分组计数。

#### Scenario: 全局位置与分页边界

- Test/check:
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::returnsGlobalOffsetsAndValidatesPaging`
  - [ ] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerDirectoryMysqlTest.java::matchesPageRowsToSectionOffsets`
- Assertion scope: 每个非空组给出从零开始的首条全局位置和数量，各页分组信息一致，分页总数等于组数量之和；空结果无分组；默认第 0 页每页 20，页码非负且每页 1 至 100，越界返回参数错误，原列表契约不变。检查 1、100、0、101、负页号、last、items、空组跳过、各组首条与前缀和，原接口仍为标准分页。
- Coverage note: 以上定位为计划新增用例，尚未创建。
