# Test Plan

<!-- Mapping only. Each concrete test/check locator has its own nested checkbox:
     [X] mapping confirmed valid (existing test/check + assertions); [ ] pending or unconfirmed.
     This is not execution/pass/fail and not automatic full-scenario coverage. -->

## frontend--admin-customer-import

### Requirement: 创始人客户 Excel 导入入口与必需列

#### Scenario: 选择含六必需列的合法文件

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::六必需列忽略无关列`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 用真实多列表头 fixture 验证六列映射（会员备注、会员到期日、会员权益已省金额、活动参与次数、未中奖次数、下单时间）；用户名称/会员名称/序号/收货人/地址等无关列缺失或非法也通过，且不展示、不校验、不写入；界面验证创始人入口、非创始人无入口、本地草稿源行号与字段错误，不发预览或提交请求；退出页面或权限变化丢弃草稿与迟到结果。
- Coverage note: 计划测试由 `test/field/customers/customer_import_test.dart` 机械搬迁，未创建；fixture 需含真实多列列名并按六列口径断言「会员备注为必需列、用户名称/会员名称为忽略列」。

#### Scenario: 缺少必需业务列

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::缺少必需列不生成草稿`
- Assertion scope: 缺少/重复必需列或空表头显示可恢复错误；不生成、不 preview/submit；重选失败保留旧草稿。

### Requirement: 精确解析与客户固定映射

#### Scenario: 精确金额、空日期与墙钟

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::精确金额空日期与UTC墙钟`
- Assertion scope: 金额 `123456789.10` 精确保留；空日期为未知并排前；Asia/Shanghai `2026-10-01 08:30:00` 转对应 UTC 毫秒且只读；会员备注映射为客户名称。

#### Scenario: 非法必需值阻断了行

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::非法必需值阻断行`
- Assertion scope: 空/超长名称、负/超 2 位小数/非数字金额、非整数次数、非法日期/时间显示行错误，不取整/转 0/猜时区。

### Requirement: 同名判新与行级冲突

#### Scenario: 到期日优先

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同名到期日优先`
- Assertion scope: 同名组按到期日最晚选整行；仅日期相同再比下单时间；空日期排前；客户与所有客户字段只取胜出整行。

#### Scenario: 同键不同内容与完全相同

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::同键冲突与完全相同折叠`
- Assertion scope: 日期/时间相同但金额/次数不同保留冲突，可编辑日期或排除；全部字段相同折叠；不拼接、不静默选。

#### Scenario: 默认 included 与 X 排除

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
- Assertion scope: 所有有效行初始 included；只有点击 X 才排除，恢复不回退较早行。

### Requirement: 紧凑草稿与客户匹配状态

#### Scenario: 单元格编辑与默认值

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::草稿字段默认与单元格编辑`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::回填资料不受其他格编辑影响且需要重新预览`
- Assertion scope: 新客户默认普通/null 备注；既有类型/备注回填；点击单元格只改该格；下单时间只读；无联系方式/地址/会员名称列。

#### Scenario: X 图标与客户匹配行色

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::X图标与客户匹配行色`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::默认included与X排除`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::首列X无小字但语义完整`
- Assertion scope: 首列只有 X、4px、无可见小字、tooltip/语义和命中≥28；唯一匹配行浅绿，未匹配无特殊底色；排除行有明确文字提示且不只依赖颜色；无会员三色/绑定。

### Requirement: 预览提交与创建/更新/跳过恢复

#### Scenario: 创建、更新、跳过摘要

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::创建更新跳过摘要`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::混合导入摘要与两条跳过原因`
- Assertion scope: 提交预览一致的新客户、较新更新、较旧跳过；显示真实 created/updated/skipped 和跳过原因（OLDER/UNCHANGED）；成功后清空草稿且不刷新客户列表。

#### Scenario: 冲突或失败保留

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::冲突失败保留与迟到隔离`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::确认失败保留草稿和行错误`
  - [ ] `pandora_actions/test/admin/customers/customer_import_test.dart::独立导入入口与本地草稿`
- Assertion scope: 同名歧义/同键冲突/预览变化/请求失败不写部分客户；失败保留草稿与 X；退出/换账号关闭，迟到 picker/preview/提交结果不显示。

## frontend--field-customer-list

### Requirement: 客户列表与创始人动作

#### Scenario: 创始人与管理员看到不同集合

- Test/check:
  - [ ] `pandora_actions/test/field/customers/customer_list_page_test.dart::创始人新建与管理员只读`
- Assertion scope: 创始人列全量且有新建客户、资料维护，无会员目录、无 Excel 导入；管理员仅关联客户、无写入口；total 以服务端为准。
- Coverage note: 计划修改既有同一测试，把「有导入动作」断言改为「无导入动作」，保留无会员目录、资料维护与管理员只读断言；不新增相反断言的新测试。未修改前不确认。

## frontend--admin-shell

### Requirement: 管理端导航提供客户导入入口与直接路由授权

#### Scenario: 导入入口可达

- Test/check:
  - [ ] `pandora_actions/test/admin/shell/admin_nav_test.dart::导入导航入口`
- Assertion scope: 管理端导航存在可进入客户导入页的入口，导入页可打开；不改变导航分组规则。

#### Scenario: 直接访问由服务端授权

- Test/check:
  - [ ] `pandora_actions/test/admin/customers/customer_import_page_test.dart::非创始人直接访问无权态`
- Assertion scope: 创始人进入导入流程；非创始人（含管理员）直接访问导入路由显示无权态，预览/提交返回 FORBIDDEN，不显示草稿或匹配内容。
- Coverage note: 计划测试未创建；「创始人进入」的断言依赖待确认的创始人准入方案，准入落地前不写死「创始人能登录管理端」的前端分支，只断言页面按服务端 FORBIDDEN 呈现无权态。
