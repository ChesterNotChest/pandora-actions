# frontend--admin-personnel Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 人员资料可选字段以留空表达清除

#### Scenario: 生日留空保留原生日

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::留空电话/MBTI 清除，生日未改时回读保留的原生日`
- Assertion scope: 原映射记载：生日没有清除控件；未改动时按原值提交并回读，符合不可清空。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 人员资料文本字段按 Unicode 代码点限定边界

#### Scenario: 姓名 64 与 65 代码点

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 64 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 32 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::不允许换行与控制字符（单行结构检查）`
- Assertion scope: 原映射记载：代码点边界由本地校验断言；未接真实后端。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 电话 32 与 33 代码点

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 64 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 32 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::不允许换行与控制字符（单行结构检查）`
- Assertion scope: 原映射记载：代码点边界由本地校验断言；未接真实后端。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 非空电话拒绝控制字符

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 64 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::trim 后最多 32 个 Unicode 代码点`
  - [ ] `pandora_actions/test/admin/personnel/personnel_validation_test.dart::不允许换行与控制字符（单行结构检查）`
- Assertion scope: 原映射记载：代码点边界由本地校验断言；未接真实后端。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 人员资料字段校验与错误反馈

#### Scenario: 身份证位数不足

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号形状非法时本地拦截`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 原映射记载：本地校验与错误就近显示；未逐项跑未来生日等全部日期参数。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 邮箱缺少域名点号

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号形状非法时本地拦截`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 原映射记载：本地校验与错误就近显示；未逐项跑未来生日等全部日期参数。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 生日选择未来日期

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号形状非法时本地拦截`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 原映射记载：本地校验与错误就近显示；未逐项跑未来生日等全部日期参数。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 字段错误就近显示且保留草稿

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号形状非法时本地拦截`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::姓名/电话/身份证号/邮箱/生日超出边界时本地拦截，不调用 repository`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 原映射记载：本地校验与错误就近显示；未逐项跑未来生日等全部日期参数。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 人员表单登记身份证号邮箱与生日

#### Scenario: 留空提交

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_controller_test.dart::身份证号、邮箱、生日与电话可留空提交，草稿保持未登记`
- Assertion scope: 原映射记载：三字段留空都允许提交，草稿保持未登记。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 列表不出现身份证号

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职`
- Assertion scope: 原映射记载：列表字段闭集有页面断言；未单独构造含身份证号的摘要并逐字断言不渲染。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

### Requirement: 身份字段对非管理员只读

#### Scenario: 非管理员看到只读姓名

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口，详情只读`
  - [ ] `pandora_actions/test/admin/personnel/personnel_models_test.dart::身份未知按只读处理`
- Assertion scope: 原映射记载：非管理员详情只读；身份未知也不授予编辑。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。

#### Scenario: 管理员可编辑

- Test/check:
  - [ ] `pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::管理员以列表看到人员、职位、电话、MBTI 与在职/已离职`
  - [ ] `pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::姓名/电话/身份证号/邮箱边界错误就近显示且不提交`
- Assertion scope: 原映射记载：管理员表单可编辑并校验；未单独构造管理员改名/改身份证号的保存端到端。
- Coverage note: 迁移自旧映射，测试位置和断言尚待重新核对。
