# Tasks

## 1. 上传后识别与合同字段预填

- [X] 1.1 按 design D1/D2 在 `employee_contract_controller.dart` 接通上传成功后的 `recognizeContract`，仅填入未手改的非空合同起止日期和月薪，保持合同编号、签订日及期限类型；无固定期限忽略识别结束日。扩展并运行 `employee_contract_controller_test.dart` 中 test-plan 指定的自动预填、无固定期限用例；覆盖 `frontend--admin-personnel / 已有员工合同上传后识别预填与差异警告 / 上传成功后自动预填合同字段`。
- [X] 1.2 按 design D2 保留识别失败时的已上传 PDF、有效凭据和当前输入，提供同凭据重试及人工补齐后提交；合法六字段全 `null` 走成功态但显示“未识别到可识别字段”提示并提供重试/手填，部分 `null` 成功仅预填非 `null`、不显示失败提示；在 `employee_contract_pane.dart` 用现有组件展示识别状态与重试操作。运行 test-plan 中 controller/pane 的失败、全空、重试、手填用例；覆盖同一 Requirement 的 `识别失败保留附件与表单并可重试或手填`（含全空无可识别字段提示）。

## 2. 身份差异与草稿生命周期

- [X] 2.1 按 design D1/D3 从当前员工快照逐项比较身份证号、姓名、手机号，在附件之后分别显示不符字段的识别值和员工值；匹配及 null 项不提示，合同提交保持原权限及校验。扩展并运行 `employee_contract_pane_test.dart` 对应三项差异用例，断言提交不带身份字段且未调用人员更新接口；覆盖同一 Requirement 的 `三个身份字段分别显示差异警告且不阻断提交`。
- [X] 2.2.1 按 design D2 将手改集合和识别草稿按员工保存、恢复；替换、放弃、失权及成功提交按相应生命周期清理，提交成功后递增识别代数并隔离下一份草稿。按 design D1 明确识别日期严格解析为本地 `DateTime?`、不做时区漂移；在 `pandora_actions/lib/admin/pages/admin_personnel_page.dart` 传递员工快照。运行 test-plan 中手改保护、提交清理、跨员工、替换迟到响应及无 employee/未成功不显示警告 controller/pane 用例；覆盖同一 Requirement 的 `手改保护、提交清理与迟到结果丢弃` 与身份差异警告相关断言。
- [X] 2.2.2 等 `preview-employee-contract-inline` 提供共享入口后，按 design D3 在 `EmployeeContractPane` 复用 `showEmployeeContractAttachmentPreview` 及 `closeSignal` / `isCurrent` 关闭契约，保留独立下载。运行共享预览变更在 `employee_contract_pane_test.dart` 中的相关用例，并在管理端验收已保存合同和已上传草稿的同页预览。确认识别中、成功、失败及普通字段通知均保持同一附件预览，替换附件或切换员工后关闭旧预览。

## Workflow follow-up

- 接入 `add-contract-recognition-and-salary` 提供的基础识别能力，完成 2.2.2 的共享预览接线和界面验收，再执行官方 verify。通过后同步主规格及 Anvil sidecar，最后归档本 change。
- [X] 2026-12-22 已合入最新 dev（含 #163 共享预览与 #165 基础识别/薪资/OCR 交付），采用生成客户端并保留严格日期字面量解码；完成五份相关前端测试、静态分析与格式检查，按 review 记录验收并执行主规格同步、sidecar 更新及归档。
