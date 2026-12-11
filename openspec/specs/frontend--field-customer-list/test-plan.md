# frontend--field-customer-list Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量、有新建/资料维护/导入，无会员目录；管理员仅关联客户、无写入口；total 服务端。
- Coverage note: 更新 A 的同一个测试，把创始人的“无导入”断言改为“有导入”，保留无会员目录、资料维护及管理员只读断言；不新增另一个相反断言的测试。已实现。

#### Scenario: 列表失败分页与搜索

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_list_page_test.dart::列表失败分页与搜索`
- Assertion scope: 搜索翻页失败保留已加载内容和条件，显示重试，数量以服务端为准。
- Coverage note: 计划测试沿用现有行为。

### Requirement: 客户资料手工维护

#### Scenario: 边界输入与草稿保留

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_forms_test.dart::客户资料含会员日期返利统计边界`
- Assertion scope: 各字段合法/上限/超限、电话非法、负金额/超 2 位小数、16位整数合法/17位拒绝、负次数、非法日期即时提示且不发请求；失败/失权保留草稿。
- Coverage note: 客户资料字段替代会员目录字段。

### Requirement: 创始人客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::六必需列忽略无关列`
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 用真实 20 列表头 fixture 验证六列映射；无关列缺失或非法也通过，且不展示、校验或写入。界面验证创始人页眉导入入口、非创始人无入口、只读草稿的源行号及字段错误，不发预览或提交请求。退出页面或权限变化丢弃草稿与迟到结果。
- Coverage note: 已实现；fixture 必须含真实 20 个列名。

#### Scenario: 缺少必需业务列

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 缺少/重复必需列或空表头显示可恢复错误；不生成、不 preview/submit；重选失败保留旧草稿。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
- Assertion scope: 金额 `123456789.10` 精确保留；空日期为未知并排前；Asia/Shanghai `2026-10-01 08:30:00` 转对应 UTC 毫秒且只读。
- Coverage note: 已实现；直接构造 OOXML 原始数字文本。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::非法必需值阻断行`
- Assertion scope: 空/超长名称、负/超 2 位小数/非数字金额、非整数次数、非法日期/时间显示行错误，不取整/转 0/猜时区。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::同名到期日优先`
- Assertion scope: 同名组按到期日最晚选整行；仅日期相同再比下单时间；空日期排前；客户与所有客户字段只取胜出整行。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::同键冲突与完全相同折叠`
- Assertion scope: 日期/时间相同但金额/次数不同保留冲突，可编辑日期或排除；全部字段相同折叠；不拼接、不静默选。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
- Assertion scope: 所有有效行初始 included；只有点击 X 才排除，恢复不回退较早行。
- Coverage note: 已实现；首列无绑定图标。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览`
- Assertion scope: 新客户默认普通/null 备注；既有类型/备注回填；点击单元格只改该格；下单时间只读；无联系方式/地址/会员名称列。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::X图标与客户匹配行色`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 首列只有 X、4px、无可见小字、tooltip/语义和命中≥28；唯一匹配行浅绿，未匹配无特殊底色；排除行有明确文字提示且不只依赖颜色；无会员三色/绑定。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::创建更新跳过摘要`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::混合导入摘要与两条跳过原因`
- Assertion scope: 提交预览一致的新客户、较新更新、较旧跳过；显示真实 created/updated/skipped 和原因；清空并刷新列表。

#### Scenario: 冲突或失败保留

- Test/check:
  - [x] `pandora_actions/test/field/customers/customer_import_test.dart::冲突失败保留与迟到隔离`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::确认失败保留草稿和行错误`
  - [X] `pandora_actions/test/field/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 同名歧义/同键冲突/预览变化/请求失败不写部分客户；保留草稿与 X；退出/换账号关闭，迟到结果不显示。
- Coverage note: 已实现；迟到 preview/commit 结果隔离已覆盖，真实 SessionBoundRoute+SessionGate 的换账号仍由 3.0/3.5 既有用例承接。
