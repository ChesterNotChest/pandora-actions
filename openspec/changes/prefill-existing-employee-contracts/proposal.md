# Proposal

## Why

已有员工新增合同时，管理员仍要从 PDF 抄录起止日期与薪资，且 OCR 识别出的身份证号、姓名、手机号可能与当前员工档案不一致。需要在上传成功后自动预填合同字段，并把身份差异作为明确的文字警告展示，同时保持人员资料不变且不把提示变成提交门禁。

## What Changes

- 已有员工合同窗格选择合法 PDF 并上传成功后，自动用本次有效上传凭据调用合同识别端点；识别成功后将非空的合同开始日期、结束日期、月薪预填到新合同表单，管理员可继续确认修改。当前合同为无固定期限时不自动写入结束日期，识别不改变合同编号、签订日或期限类型；管理员已手工改动的字段不被迟到识别结果覆盖（手改状态按员工分别保存/恢复）。
- OCR/模型失败、超时或字段全为 `null`（无可识别字段）时保留已上传 PDF、有效凭据与表单当前内容，显示失败原因或无可识别字段提示并提供“重新识别”与人工填写路径；部分字段为 `null` 且存在可识别字段时视为成功，仅预填非 `null`、其余可手填且不显示失败提示；有效 PDF 仍是提交前提，识别失败或缺失不阻断管理员补齐后提交。换员工、换文件或旧上传响应迟到时丢弃旧识别结果与警告，不串入新表单；识别不设业务页数上限/截断，空白页跳过，整次识别按统一截止时间与逐字段容错（无效单字段为 `null`）失败后允许手填。
- 识别结果中的身份证号、姓名、手机号分别与当前员工对应值比较；不一致时在附件后按字段分别显示差异文字警告，同时给出识别值与员工值（员工空值显示未填写）。识别值为 `null` 不产生警告；身份信息只用于提示，不自动修改员工资料，不改变提交校验或阻止提交。
- 提交成功后 MUST 清空识别结果、识别错误、差异警告与人工修改集合并递增识别代数，避免残留到下一份草稿；放弃/清除/失权/切换员工时按员工隔离清理，不把一名员工的手改状态带入另一员工。
- 附件同页弹窗预览与独立下载由同计划树 `preview-employee-contract-inline` 提供：共享入口 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})` 已负责现有合同窗格的已保存合同、上传成功未提交草稿预览及独立下载接线。本变更不另造 PDF 渲染器/弹窗/Blob 管理、不重复实现或改动其窗格预览/下载测试；只确保识别状态更新（识别中/失败/成功/提交清理）不改变既有附件预览与下载契约，依赖其共享入口及 `closeSignal` + `isCurrent` 外部关闭契约。
- 复用 `add-contract-recognition-and-salary` 的后端识别契约、月薪字段与前端识别适配器；OCR 方案采用已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime（由基础变更统一交付），模型提取仍用原 `AI_MODEL`/DeepSeek 接口。薪资采用旧测试合同清退后的统一模型。测试使用识别替身并扩展既有文件，真实 native/runtime 中文 PDF 由基础变更既有测试覆盖。

## Capabilities

### New Capabilities

（无；已有员工合同识别预填与差异提示属于 `frontend--admin-personnel`。）

### Modified Capabilities

- `frontend--admin-personnel`: 增加已有员工新合同上传后的自动识别预填、失败保留/重试/人工提交、提交成功与切员工时的识别状态清理、身份证号/姓名/手机号差异文字警告（提示而非门禁、不改员工资料）。

## Impact

- 前端：`pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart`、`employee_contract_models.dart`、`employee_contract_repository.dart`、`api/backend_employee_contract_repository.dart`、`widgets/employee_contract_pane.dart`；既有 `pandora_actions/test/admin/personnel/employee_contract_controller_test.dart`、`employee_contract_pane_test.dart` 与 `support/fake_employee_contract_repository.dart` 扩展。
- 依赖：`add-contract-recognition-and-salary`（新合同 `salary` 口径、六字段识别端点/前端适配器；OCR 采用本地 WeChatOCR-SDK v0.2.1/JNA 5.14.0 与官方 Linux runtime，glibc 业务镜像与 CD 运行包/权重由基础变更交付，本变更不假设其未定内容）；`preview-employee-contract-inline`（已有员工合同窗格同一共享预览入口与独立下载，本变更不重复实现/不改其文件与测试）。本变更不改后端实现、数据库、权限矩阵或 OpenAPI 契约。
- 交互：警告位于新建合同表单附件区之后，仅管理员 mng 合同窗格可见；不新增路由、弹窗框架、草稿平台或提交门禁。
