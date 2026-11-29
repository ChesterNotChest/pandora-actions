# Test Plan

本计划为实施待办；每个定位为拟新增或扩展的具体测试，未执行前不勾选。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## frontend--admin-personnel

### Requirement: 劳动合同在员工右栏原位管理

#### Scenario: 合同与资料原位切换
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::合同与资料原位切换
- Assertion scope: 输入：从选中员工资料进入管理合同，选择历史后返回资料。断言：左栏搜索排序筛选及所选员工不变；历史事实附件对应所选行，不产生写请求。

#### Scenario: 权限与空失败分开
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::权限与空失败分开
- Assertion scope: 输入：非管理员看同页，或管理员员工无合同、读取失败。断言：非管理员无合同入口/请求；成功无记录显示空状态，失败有可重试提示且不伪装无合同。

### Requirement: 完整表单与附件成功后提交

#### Scenario: 静态校验和上传门槛
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_form_test.dart::静态校验和上传门槛
- Assertion scope: 输入：输入超限编号、缺必填、反向日期、无固定期限结束值或文件尚未上传成功。断言：字段旁就近提示且不调用创建；合法日期和成功凭据齐全后才可提交。

#### Scenario: 上传失败替换与迟到
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_form_test.dart::上传失败替换与迟到
- Assertion scope: 输入：上传失败后重试，期间换文件或切员工，再收到旧上传成功。断言：草稿可恢复，旧响应被丢弃，不提交错误员工/文件；有效成功才解锁提交。

#### Scenario: 并发冲突和凭据过期
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_form_test.dart::并发冲突和凭据过期
- Assertion scope: 输入：后端因合同重叠、过期凭据或网络结果不明拒绝创建。断言：显示实际原因，保留输入；重叠刷新历史，过期引导重传；未知结果先核对同一附件提交结果，不盲目重复创建。

### Requirement: 停用下载和列表到期提示

#### Scenario: 到期边界与停用刷新
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::到期边界与停用刷新
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::到期边界与停用后行提醒失效
- Assertion scope: 输入：本页员工返回 30、1、0 或无提醒，停用该合同后刷新。断言：按返回显示准确文案，无提醒不占空提示位；停用后提示消失且历史可查，无恢复动作。
- Coverage note: 窗格测试验证停用命令、历史及不可恢复动作；提醒测试验证人员行文案、边界与对应缓存失效。

#### Scenario: 下载按所选历史合同
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::下载按所选历史合同
- Assertion scope: 输入：先选历史行再点击下载，或下载时资格已变化。断言：下载请求绑定所选合同，失败不导向公开 OSS；失权收束，不泄露附件地址。

#### Scenario: 批量提醒失败与分页更新
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_reminder_test.dart::批量提醒失败与分页更新
- Assertion scope: 输入：管理员翻页或改筛选后本批最多100名员工需要提醒，提醒请求失败再重试且旧页迟到；另以非管理员打开人员表。断言：每批只请求一次且仅携带本批去重id，失败独立显示可重试状态且不阻塞人员表；旧批响应不覆盖新批，非管理员提醒零请求；31天、负天数和无结果不提示，0、1、30使用服务端天数，停用或新增后失效对应提醒。

### Requirement: 默认合同跨页及规范文件名

#### Scenario: 跨页默认与历史下载名
- Test/check:
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::跨页默认与历史下载名
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::分页默认合同规范文件名及下载失败
- Assertion scope: 输入：默认生效中合同在第二页以后，首次进入并再选另一历史合同下载。断言：先按defaultContractId读取正确详情；切历史后显示/下载绑定该id及其attachmentName，左表状态不变。适配器断言page/size及员工/合同id准确传给生成客户端，defaultContractId和attachmentName原样映射，下载失败保留错误且不拼公开地址。
- Coverage note: 窗格测试验证跨页选择和历史切换；适配器测试验证实际生成客户端参数、元信息与失败映射。
