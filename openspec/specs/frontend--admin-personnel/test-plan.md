# frontend--admin-personnel Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 人员资料可选字段以留空表达清除

#### Scenario: 生日留空保留原生日

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::留空电话/MBTI 清除，生日未改时回读保留的原生日`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::生日留空保存：请求为 null，服务端保留原生日并回读`
- Assertion scope: 页面生日未修改时提交并回读原值；控制器发送 null 时替身仓储保留原生日。
- Coverage note: 仓储使用测试替身，真实服务端语义由后端测试验证。

### Requirement: 人员资料文本字段按 Unicode 代码点限定边界

#### Scenario: 姓名 64 与 65 代码点

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 64 个 Unicode 代码点`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::边界值 64/32/18 在 trim 后提交`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 64 个代码点可提交；65 个字符显示姓名过长且不调用仓储。

#### Scenario: 电话 32 与 33 代码点

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 32 个 Unicode 代码点`
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::可留空`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::边界值 64/32/18 在 trim 后提交`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 32 个代码点可提交，33 个显示电话过长且不提交；空电话允许。

#### Scenario: 非空电话拒绝控制字符

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::非空时拒绝换行与控制字符`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::无效邮箱、未来生日与电话控制字符就近显示且不提交`
- Assertion scope: 换行和控制字符被校验拒绝；表单对控制字符显示电话字段错误且不提交。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号形状非法时本地拦截`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 17 位身份证号在字段旁显示位数错误且不提交。

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::单个 @ 的地址形状`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::无效邮箱、未来生日与电话控制字符就近显示且不提交`
- Assertion scope: abc@def 被拒绝，邮箱字段旁显示格式提示且不提交。

#### Scenario: 生日选择未来日期

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::不晚于今天、不早于 1900-01-01`
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::无效邮箱、未来生日与电话控制字符就近显示且不提交`
- Assertion scope: 未来生日被校验拒绝，生日字段旁显示区间提示且不提交。
- Coverage note: 测试向表单控制器输入未来日期，未操作系统日期选择器。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::服务端字段错误回填到对应字段位置`
- Assertion scope: 服务端字段错误显示在电话输入项内，姓名、邮箱和电话草稿保持原值。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 留空提交

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号、邮箱、生日与电话可留空提交，草稿保持未登记`
- Assertion scope: 三字段留空可提交，仓储收到空值且返回人员的三字段为空。
- Coverage note: 使用测试替身仓储。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职`
- Assertion scope: 测试人员有身份证号，但列表中未显示该身份证号。

### Requirement: 身份字段对非管理员只读

#### Scenario: 非管理员看到只读姓名

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [X] `pandora_actions/test/admin/personnel/personnel_models_test.dart::身份未知按只读处理`
- Assertion scope: 非管理员详情显示姓名与身份证号，且没有身份字段输入框或保存入口；未知身份不授予写权限。

#### Scenario: 管理员可编辑

- Test/check:
  - [X] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员变更资料走独立表单，不含密码字段`
- Assertion scope: 管理员修改姓名与身份证号后提交，仓储收到两个新值。
- Coverage note: 使用测试替身仓储。
