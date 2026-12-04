# Test Plan

## frontend--field-customer-list

### Requirement: 创始人客户 Excel 导入入口与文件选择

#### Scenario: 创始人选择有效文件

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::创始人客户列表显示导入动作且非创始人不显示`
  - [ ] `test/field/customers/customer_import_test.dart::创始人点击导入打开选择器并进入预览页`
- Assertion scope: 创始人列表存在「导入」页眉动作，非创始人不存在；点击后调用注入的 picker，preview 页可见，列表仓库没有写调用，关闭后回到原列表。
- Coverage note: 测试尚未创建；导入入口与预览页均为本轮新增行为。

#### Scenario: 首次取消返回客户列表

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::首次取消返回客户列表且不显示错误`
- Assertion scope: 首次打开导入页即取消后，导入页从导航栈移除、原客户列表可见；没有错误、预览或成功提示，客户列表仍保留原查询/滚动位置。
- Coverage note: 测试尚未创建；需覆盖首次取消与“无预览”分支。

#### Scenario: 重新选择取消保留原预览

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::重新选择取消保留原预览`
- Assertion scope: 已有预览时点击「重新选择」并取消，导入页不关闭，原工作表名、行内容和截断提示保持不变，不显示错误或成功。
- Coverage note: 测试尚未创建；需用连续两次 picker 结果验证取消不清空预览。

#### Scenario: 非 xlsx

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::非 xlsx 文件显示格式错误且不调用解码`
- Assertion scope: `.xls`/`.csv`/`.xlsm`/无扩展名在选择后被拒绝，解析器调用次数为 0，页面没有导入按钮或成功提示，重新选择入口仍可用。
- Coverage note: 测试尚未创建；扩展名过滤分支只有计划断言。

### Requirement: 有效 xlsx 的原始结构预览与映射 TODO

#### Scenario: 任意首行都只做原始预览

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::任意首行按原始行列预览且无导入动作`
  - [ ] `test/field/customers/customer_import_test.dart::预览显示行列字母与工作表名`
- Assertion scope: 首行文字只作为第 1 行显示，不生成客户字段/表头；列标签为 A/B/C；页面显示「字段映射待确认，本轮不导入」，不存在「导入」「下一步」「完成」动作，也不显示成功。
- Coverage note: 测试尚未创建；空表/任意首行的结构预览为本轮新增行为。

#### Scenario: 空工作表与预览上限

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::空工作表显示零行结构预览`
  - [ ] `test/field/customers/customer_import_test.dart::超过预览上限截断并提示`
- Assertion scope: 空工作表显示 0 行且无格式错误、无成功；51 个有效行只显示前 50 行并提示其余未展示；65 个非空列只显示前 64 列并提示；两种输入都不被拒绝。
- Coverage note: 测试尚未创建；截断提示的具体文案在实现时固定。

### Requirement: 文件解码与读取失败反馈

#### Scenario: 空文件、损坏文件与无工作表

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::空文件与损坏工作簿显示可恢复错误`
  - [ ] `test/field/customers/customer_import_test.dart::无工作表显示结构错误而非空预览`
- Assertion scope: 0 字节显示空文件错误；损坏/非工作簿 ZIP 显示解码失败；无工作表显示无工作表错误；三者均不显示预览或成功，重新选择/关闭入口仍可用。
- Coverage note: 测试尚未创建；错误文案以 `CustomerImportFailureKind` 映射。

#### Scenario: 超限、失败与重新选择

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::超过5MiB在解码前拒绝`
  - [ ] `test/field/customers/customer_import_test.dart::已有预览重选失败保留旧预览并显示附加错误`
  - [ ] `test/field/customers/customer_import_test.dart::重新选择合法文件替换旧预览与错误`
- Assertion scope: 首次超限不进入解码并显示大小错误；已有预览后重选非法文件时旧预览仍在、附加错误可见、无成功；改选合法文件后旧错误和旧预览被新结构替换，无写入。
- Coverage note: 测试尚未创建；首次超限、已有预览失败、改选成功三个分支都要覆盖。

### Requirement: 导入页会话边界与迟到结果

#### Scenario: 选择中退出

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::选择中退出关闭页面且迟到选择不渲染`
  - [ ] `test/field/customers/customer_import_test.dart::sessionBoundRouteAndGateCloseOnSignOut`
- Assertion scope: 选择器 future 未完成时退出/换账号，导入路由被关闭；`SessionBoundRoute` 与 `SessionGate` 组合生效，旧页面不渲染；picker 随后返回不触发 setState、不显示预览/错误/成功。
- Coverage note: 测试尚未创建；需使用 gated picker + 真实 `SessionBoundRoute`/`SessionGate` 组合，而不是只测单个组件。

#### Scenario: 解码中换账号

- Test/check:
  - [ ] `test/field/customers/customer_import_test.dart::lateDecodeResultAfterAccountSwitchIsIgnored`
  - [ ] `test/field/customers/customer_import_test.dart::解码中换账号关闭页面且旧文件名单元格不可见`
- Assertion scope: isolate/解析 future 未完成时切换账号，页面关闭；迟到结果不 setState、不显示旧文件名/单元格；新账号看不到上一账号文件。
- Coverage note: 测试尚未创建；需用 gated parser 与可控会话控制器验证 generation/owner 检查。
