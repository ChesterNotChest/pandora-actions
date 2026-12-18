# frontend--field-customer-list Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量且有新建/资料维护，无会员目录、无 Excel 导入；管理员仅关联客户、无写入口。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [X] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和搜索条件，显示重试；total 以服务端响应为准。

### Requirement: 客户资料手工维护

#### Scenario: 边界输入与草稿保留

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_forms_test.dart::客户资料含会员日期返利统计边界`
- Assertion scope: 各字段合法/上限/超限、电话非法、负金额/超 2 位小数、16位整数合法/17位拒绝、负次数、非法日期即时提示且不发请求；失败/失权保留草稿。
- Coverage note: 客户资料字段替代会员目录字段。

### Requirement: 客户名称分组与字母导航

#### Scenario: 从首屏直达未加载分组

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::直达远端分组并双向跨页`
  - [x] `pandora_actions/test/api_field/customer_api_repository_test.dart::目录页解析分组位置及分页`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::旧定位结果不能覆盖更新的组选择`
- Assertion scope: 直接定位 Z 组标题与第一条客户，无需依次加载中间页；向上可查看前组，向下可到 #，当前字母随顶部组更新，无重复或遗漏。以 Z 的 firstOffset=43、size=20 核对直达 page=2 页内第 4 条，记录请求序列、相邻行 ID 与末组对齐。

#### Scenario: 滑动索引和触达空组

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::滑动预览松手定位与空组保护`
- Assertion scope: 滑动时预览字母，松开仅定位 M 一次；空组置灰且不跳转，不触发客户详情；取消手势保持原位置。从非零位置开始拖动并取消，断言预览消失，滚动像素偏移、顶部客户 ID 与高亮均不变。核对拖动和取消期间零请求，仅在有效落点请求未缓存页。

#### Scenario: 小屏及辅助操作

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::短屏和语义导航可达末组`
- Assertion scope: 仍可选择每个非空组，包括 #；索引不遮挡名称和操作，客户行仍能按原客户标识打开详情。短屏大字和语义树均验证选择面板、点击区域与完整名称。

### Requirement: 名称搜索与目录状态

#### Scenario: 搜索后定位与恢复

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::关键词与索引联动并丢弃迟到响应`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::清空搜索回首组而不复用旧定位`
- Assertion scope: 字母只跳转匹配结果且保留关键词；清空后恢复全部可见客户并回到首组，旧响应不覆盖；无匹配时显示空态且无法跳转。验证「商贸」仅启用 A/Z，倒序完成响应，空结果禁用全部字母。

#### Scenario: 重试和访问失效

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::跨组失败重试与失权清理`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::可见页失败后等待显式重试不再自动请求`
- Assertion scope: 普通失败保留已有内容、位置和关键词，可重试目标页；失权或切换账号立即清空旧条目、索引和预览，延迟响应不得恢复它们。模拟超时、重试成功、403、账号切换和旧请求迟到。

#### Scenario: 重复客户或分组位置变化

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::重复ID丢弃冲突页且仅恢复一次`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::分组位置变动重定位及目标消失`
- Assertion scope: 分别制造组计数不变但跨页 ID 重复、同页重复、Z 首位从 43 移至 39、分组数量或集合变化。断言不拼接冲突页，旧缓存和迟到响应不再展示，沿用关键词只重建一次目录，Z 改定位到第 1 页下标 19。目标消失回首个非空组，全空显示空态；恢复中再次冲突停止自动请求，提示手动刷新。原页正常重取不触发恢复。

#### Scenario: 详情返回与名称变更

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::详情返回和改名刷新`
  - [x] `pandora_actions/test/field/customers/customer_navigation_test.dart::搜索结果详情返回按会话变更刷新`
  - [x] `pandora_actions/test/field/customers/customer_directory_page_test.dart::新建匹配客户后启用原空组`
- Assertion scope: 分别通过页眉和系统返回。只读、取消或失败时计数不变，无重查，保留关键词与位置；保存成功递增，同一次详情多次保存返回仅按原条件刷新一次，切换账号后不恢复旧状态。改名后同一 ID 仅出现于匹配的新组，旧组清空则禁用，不再命中时移除。新建匹配客户使原空组启用、总数加一且新 ID 只出现一次，取消新建不刷新。
