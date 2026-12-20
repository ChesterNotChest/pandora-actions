# Test Plan

## frontend--admin-personnel

### Requirement: 已有员工合同上传后识别预填与差异警告

#### Scenario: 上传成功后自动预填合同字段

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::上传成功后自动识别并仅预填非空合同日期与月薪
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::当前无固定期限时不写入识别结束日期
- Assertion scope: 用 fake repository 记录上传与识别调用，断言合法 PDF 上传成功后自动以同一凭据调用识别；识别返回非空 `startsOn`、`endsOn`、`salary` 与部分身份字段时，仅将非 `null` 值分别写入草稿且后续可编辑，`contractNo`/`signedOn`/`termType` 不变；`startsOn`/`endsOn` 按严格 `yyyy-MM-dd` 解析为本地 `DateTime(year,month,day)`，不发生时区漂移；当前期限为无固定期限时忽略识别 `endsOn` 且草稿结束日期保持为空；识别返回 `null`（含单字段无效被服务端归一为 `null`）的字段不覆盖既有值、不填入默认数值，部分 `null` 仍为成功态、不显示失败提示且其余字段可手填。

#### Scenario: 识别失败保留附件与表单并可重试或手填

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败保留已上传 PDF 凭据与表单并可重试同一凭据
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::全空识别显示无可识别字段提示并允许重试或手填
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::识别失败或缺失仍可人工补齐后提交
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别失败或无可识别字段显示提示与重新识别入口且保留附件状态
- Assertion scope: 识别抛 OCR/模型失败、超时、畸形响应时，断言 `attachmentPhase` 仍为上传成功、receipt 与选中 PDF、当前合同表单值不变，失败原因与重新识别入口可见；合法响应六字段全 `null` 时断言显示“未识别到可识别字段”提示并提供同凭据重试与人工手填入口、不预填、不显示失败原因；重试使用保留的同一 receipt 再次调用识别且不再次调用上传；管理员补齐必填日期/月薪后 `canSubmit` 成立并可创建合同，失败/全空本身不阻断提交；权限撤销/凭据过期沿用既有清空/重传流程；部分 `null` 不属于本场景失败集合，已在上方成功场景断言为成功仅预填非 `null`。

#### Scenario: 三个身份字段分别显示差异警告且不阻断提交

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::附件后按字段显示身份证号姓名手机号差异警告并同时显示识别值与员工值
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::身份差异警告不阻断人工提交且不修改员工资料
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别匹配或 null 字段不显示警告
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::无 employee 快照或识别未成功时不显示警告
- Assertion scope: 输入识别值中身份证号/姓名/手机号分别与当前员工不等，断言附件区之后按不符字段逐一显示包含字段名、识别值与员工值（员工空值显示“未填写”）的警告文字；比较按 trim 后精确/身份证号大写归一，匹配或 null 字段不显示警告；存在警告时仍可点击提交并成功调用合同创建，提交请求不含识别身份字段、不调用人员更新接口、窗口内员工对象不变；识别未成功或未提供员工快照时不显示警告。

#### Scenario: 手改保护、提交清理与迟到结果丢弃

- Test/check:
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::管理员手改字段不被迟到识别覆盖
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::提交成功后清空识别警告与人工修改并隔离下一草稿
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::切换员工保留各自手改保护且不串用迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::替换文件或切换员工丢弃迟到识别
  - [X] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::切换员工或替换文件后旧警告消失
- Assertion scope: 管理员在识别返回前手工修改合同字段，断言迟到识别仅填充未手改字段、手改值保持；提交成功后断言当前员工识别结果、识别错误、差异警告及人工修改集合全部清空并递增识别代数，下一份草稿不残留旧警告/旧手改保护且可再次被识别预填；切换员工时断言各自手改集合分别保存/恢复、不把一名员工的手改状态带入另一员工；替换文件/切换员工/迟到响应丢弃旧识别与旧警告，不在新表单显示。
