# Test Plan

<!-- Mapping only. Each concrete test/check locator has its own nested checkbox:
     [X] mapping confirmed valid (existing test/check + assertions); [ ] pending or unconfirmed.
     This is not execution/pass/fail and not automatic full-scenario coverage.
     Add rows or a Coverage note when the scenario needs several tests or has partial coverage. -->

## frontend--field-customer-list

### Requirement: 创始人客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::六必需列忽略无关列`
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 用真实 20 列表头 fixture（名称源改为「会员备注」）验证六列映射；会员名称/用户名称/序号/收货人/地址等无关列缺失或非法也通过，且不展示、校验或写入。界面验证创始人页眉导入入口、非创始人无入口。
- Coverage note: 计划修改既有 fixture 与断言：源列「用户名称」改为「会员备注」，新增断言会员名称/用户名称作为无关列被忽略。

#### Scenario: 缺少必需业务列

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::缺少必需列不生成草稿`
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::重选非法表头保留原草稿与可恢复错误`
- Assertion scope: 缺「会员备注」等任一必需列、必需列重复或空表头显示可恢复错误；不生成、不 preview/submit；重选失败保留旧草稿。
- Coverage note: 解析测试将重复列由「用户名称」改为「会员备注」；重选失败保留旧草稿与可恢复错误由新增 widget 用例验证，尚未实现。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
- Assertion scope: 金额 `123456789.10` 精确保留；空日期为未知并排前；Asia/Shanghai `2026-10-01 08:30:00` 转对应 UTC 毫秒且只读。
- Coverage note: 计划仅更新 fixture 源列名，金额/日期/墙钟断言不变。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::非法必需值阻断行`
- Assertion scope: 会员备注空/纯空白/超 128 码点、负/超 2 位小数/非数字金额、非整数次数、非法日期/时间显示行错误，不取整/转 0/猜时区，也不回退取会员名称/用户名称。
- Coverage note: 计划修改：名称源由「用户名称」改为「会员备注」，并新增「会员备注为空/纯空白不回退到会员名称或用户名称」断言。

#### Scenario: 会员备注映射名称而非备注

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员备注映射名称而非备注`
- Assertion scope: 源含「会员备注」「会员名称」「用户名称」三列时，客户名称取会员备注；会员名称/用户名称不参与映射；草稿客户备注仍为空（新客户）或 preview 回填（既有），不把会员备注写入客户 notes。
- Coverage note: 计划新增用例，尚未创建。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同名到期日优先`
- Assertion scope: 同名组（按会员备注客户名称）按到期日最晚选整行；仅日期相同再比下单时间；空日期排前。
- Coverage note: 计划仅更新 fixture 源列名，判新键与断言不变。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::同键冲突与完全相同折叠`
- Assertion scope: 日期/时间相同但金额/次数不同保留冲突，可编辑日期或排除；全部字段相同折叠；不拼接、不静默选。
- Coverage note: 计划仅更新 fixture 源列名，冲突/折叠断言不变。

#### Scenario: 会员备注合组与会员名称无关

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员备注相同会员名称不同合组`
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员名称相同会员备注不同分开`
- Assertion scope: 会员备注相同但会员名称/用户名称不同的多行按客户名称合组并按 (到期日, sourceOrderAt) 选新或冲突；会员名称相同但会员备注不同的多行分属不同组、不因会员名称相同而合并；两者均不使用会员名称/用户名称参与去重或匹配。
- Coverage note: 计划新增两个用例，尚未创建。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::默认included与X排除`
- Assertion scope: 所有有效行初始 included；只有点击 X 才排除，恢复不回退较早行。
- Coverage note: 计划仅更新 fixture 源列名，X 排除断言不变。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
- Assertion scope: 新客户默认普通/null 备注；既有类型/备注回填；点击单元格只改该格；下单时间只读；无联系方式/地址/会员名称列。
- Coverage note: 计划仅更新 fixture 源列名；「无会员名称列」断言保留，另补「用户名称列亦不显示」。

#### Scenario: 会员备注不落入客户备注列

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::会员备注不落入客户备注列`
- Assertion scope: 新客户草稿客户名称列显示会员备注值、备注列为空；既有客户备注列显示 preview 回填值而非源会员备注。
- Coverage note: 计划新增用例，尚未创建。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_import_test.dart::X图标与客户匹配行色`
- Assertion scope: 首列只有 X、4px、无可见小字、tooltip/语义和命中≥28；唯一匹配行浅绿，未匹配无特殊底色；排除行有明确文字提示且不只依赖颜色；无会员三色/绑定。
- Coverage note: 计划仅更新 fixture 源列名，行色与 X 图标断言不变。
