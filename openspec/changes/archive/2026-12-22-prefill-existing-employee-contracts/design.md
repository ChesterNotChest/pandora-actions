# Design

## Context

已有员工合同管理位于 `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart` 与 `employee_contract_controller.dart`：`EmployeeContractController.selectFile` 校验 PDF 后调用 `_uploadSelected`，上传成功保存 `EmployeeContractUploadReceipt`、置 `attachmentPhase=uploaded` 并把 receipt 写入 `EmployeeContractDraft`；`canSubmit` 由上传成功、凭据未过期和 `validateDraft` 决定，`submit` 用 receipt 调 `createContract`；提交成功路径（约 519-535 行）清空草稿、选中文件、receipt、阶段并回到列表。`EmployeeContractPane` 当前只接收 `userId`、`employeeName` 与回调，不含完整员工身份；合同窗格由 `pandora_actions/lib/admin/pages/admin_personnel_page.dart._buildContractsPane` 在 `_showContracts` 时替换右栏详情窗格构造。合同识别端点与 `EmployeeContractRecognition` 模型/适配器由 `add-contract-recognition-and-salary` 提供，新合同月薪草稿与校验由同一基础变更提供。

**共享预览依赖。** 已有员工合同窗格的已保存合同、上传成功未提交草稿的同页预览与独立下载由 `preview-employee-contract-inline` 提供共享入口 `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})`（`pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart`）及其 `EmployeeContractController.loadSelectedAttachmentForPreview()`/`closeSignal` + `isCurrent` 外部关闭契约；本变更只扩展该窗格的识别状态、预填/警告与提交清理，不重复实现/修改已有草稿/已保存附件预览接线、Blob/iframe 生命周期或独立下载，也不重复其既有测试。识别状态更新不得改变已上传附件预览与下载的可用性；共享入口的关闭由 preview 变更契约负责。

**基础依赖。** 薪资按旧测试合同清退后单向升级；OCR 采用已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime/`ocr_model`（glibc 业务镜像与 CD 运行包交付由基础变更统一提供），字段提取继续复用原 `AI_MODEL`/DeepSeek 接口。本变更复用基础识别契约与统一薪资模型。

## Goals / Non-Goals

**Goals:**

- 上传成功自动调用已有员工识别端点，仅将非空的 `startsOn`、`endsOn`（固定期限时）与 `salary` 预填到合同草稿，保留管理员手工修改优先级（按员工隔离手改状态）。
- 识别失败、超时或字段缺失时保留 PDF、有效凭据与表单当前内容，提供同凭据重试与人工提交；识别不是提交门禁，有效 PDF 仍是前提。
- 将识别 `idCard`/`name`/`phone` 与当前员工值比较，在附件区之后按字段分别显示识别值与员工值差异文字警告；不改员工资料、不阻断提交。
- 提交成功后清空识别/警告/人工修改状态并递增代数；切换员工、替换文件时丢弃旧识别与警告；不修改后端、数据库、权限矩阵或 OpenAPI。
- 复用 `preview-employee-contract-inline` 同一共享预览入口与独立下载契约，不另造渲染器/弹窗/Blob 管理、不重复其窗格预览/下载实现与测试。

**Non-Goals:**

- 不自动修改员工档案（姓名/身份证号/手机号）或提供“应用识别身份到员工”的动作。
- 不把身份差异警告做成提交校验/门禁，不隐藏或伪造识别值。
- 不实现新员工创建表单（`require-contract-on-employee-create`）、不改识别端点/OCR/模型/薪资后端；全空与部分空语义按本设计 D1/D2 区分，不新增重试/补偿框架。
- 不新增/复制 PDF 预览组件、PDF 渲染器、Blob URL/iframe 管理、独立路由或弹窗框架；不修改 `preview-employee-contract-inline` 文件；不改变既有独立下载按钮及其行为。
- 不新增测试文件/SPEC 检查器/CI 门禁；OCR 业务测试使用既有测试文件扩展与 fake/替身，真实 native/runtime 中文 PDF 由基础变更既有测试覆盖，不触达外部模型 API。

## Decisions

### D1 识别结果模型与身份差异规则

- 复用 `add-contract-recognition-and-salary` 在 `employee_contract_models.dart` 提供的 `EmployeeContractRecognition`（六字段可空）与 `EmployeeContractRepository.recognizeContract({required String userId, required String uploadReceipt})` 适配器方法；兼容 `null` 字段。`EmployeeContractRecognition.startsOn`/`endsOn` 为 `DateTime?`：适配器仅将后端严格 `yyyy-MM-dd` 合法日历日期解析为本地 `DateTime(year, month, day)`（不转 UTC、不做时区偏移，`toIso8601String` 前保持本地日期一致），`null`/缺失保持 `null`，非空但格式/日历非法视为 `malformedResponse`；识别返回部分 `null` 为成功，全部六字段为 `null` 为“无可识别字段”语义（保留识别结果对象但无可预填字段）。
- 在 `employee_contract_models.dart` 增加身份差异比较纯模型/函数（不引入 `Personnel` 依赖以避免与 `personnel_models.dart` 循环依赖）：
  - `enum EmployeeContractIdentityField { idCard, name, phone }`；
  - `class EmployeeContractIdentityMismatch { field, recognizedValue, employeeValue }`（employeeValue 为空时显示层用“未填写”，模型保留原值）；
  - `List<EmployeeContractIdentityMismatch> identityMismatches(...)`：识别值为 null 或 trim 后空不比较；身份证号双方 trim 后转大写比较，显示 trim 值；姓名与手机号 trim 后精确比较；非空且不相等才生成一项，顺序固定 `idCard`、`name`、`phone`；不修改输入。识别失败/进行中/无 employee 快照时不显示警告。

### D2 控制器上传后自动识别、预填、失败保护与状态清理

修改 `employee_contract_controller.dart`：

- 状态与枚举：新增 `EmployeeContractRecognitionPhase { idle, recognizing, succeeded, failed }`（置于 `employee_contract_models.dart` 或 controller 内共用）；字段 `_recognition`、`_recognitionPhase`、`_recognitionError`、`_recognitionEpoch`；按员工保存的 `_recognitionsByUserId`、`_recognitionPhasesByUserId`、`_recognitionErrorsByUserId` 与现有 `_draftsByUserId`/`_filesByUserId`/`_receiptsByUserId` 同生命周期；字段级手工修改也按员工保存为 `Map<String, Set<EmployeeContractField>> _manualContractEditsByUserId`，当前员工通过 `_manualContractEditsFor(userId)`/`_saveManualEditsFor(userId)` 读写，禁止单个无归属集合。复用基础识别模型的只读 `hasRecognizableFields`（六字段任一非 null 即 true）；六字段全 `null` 的合法响应仍为 `succeeded`，但由 UI 作为“无可识别字段”提示态展示，而不是预填成功。
- 上传成功自动识别：在 `_uploadSelected` 成功设置 `_receipt`、`attachmentPhase=uploaded`、`_draft=copyWith(uploadReceipt: receipt.receipt)` 并 `_notify()` 后，立即调用 `unawaited(_recognizeCurrent(...))`（或 `await` 同一私有方法；通知先发生使 UI 先显示上传成功再进入识别中）；上传失败路径不调用识别。`selectFile` 开始时清除当前员工 `_recognition`/错误并把 `_recognitionPhase=idle`，递增 `_recognitionEpoch`；`retryUpload` 走同一成功路径后自动识别。
- `_recognizeCurrent(...)`：
  1. 校验 `_receipt != null`、状态非 `recognizing`、epoch 与当前 `_fileEpoch/_uploadEpoch/_userEpoch` 一致；否则直接返回。
  2. 置 `recognizing`、清 `_recognitionError`、`_recognition=null`、递增 `_recognitionEpoch`、`_notify()`；保留 `attachmentPhase=uploaded` 与 receipt。
  3. 调用 `repository.recognizeContract(userId: _userId!, uploadReceipt: _receipt!.receipt)`。
  4. 返回后若任何 epoch 变化、用户切换、文件替换、草稿放弃或 `_disposed`，丢弃结果不写入状态。
  5. 成功响应：`_recognition = recognition`、phase `succeeded`、error null；若 `recognition.hasRecognizableFields` 为 false（六字段全 `null`），不应用任何字段，仅保持表单现状并 `_notify()`，由 UI 展示无可识别字段提示与重试/手填入口；若存在任一可识别字段（部分 `null` 属正常成功），按当前员工 `_manualContractEditsByUserId[_userId]` 逐字段应用非 `null` 值：`startsOn != null && !manual(startsOn)` 更新开始日期；`endsOn != null && draft.termType == fixed && !manual(endsOn)` 更新结束日期（当前 `INDEFINITE` 时不写结束日期，保持空）；`salary != null && !manual(salary)` 用识别返回的规范两位小数字符串填入；一次重建 `EmployeeContractDraft` 保留 `contractNo/termType/signedOn/uploadReceipt` 与未覆盖字段，`_notify()`。不自动改 `contractNo`、`signedOn`、`termType`；`null` 不覆盖任何现有值、其余缺失字段保持可手填；不调用人员资料写接口。部分 `null` 不置失败、不写 `_recognitionError`。
  6. 失败 `AppFailure`：若 `_isPermissionRevoked` 则沿用 `_revokeContractContent()` 清空合同内容/草稿/凭据并进入 denied；若 `_isReceiptExpiredRejection` 则保留本地 PDF 与其它输入，调用 `_enterExpiredReupload()` 清过期凭据并把识别状态设为 `failed`（错误为过期重传提示）；其他失败（OCR/模型 `AI_UPSTREAM_FAILED`、超时、网络、畸形响应）保持 `attachmentPhase=uploaded`、`_receipt`、`_selectedFile`、`_draft` 不变，置 `phase=failed`、`_recognition=null`、`_recognitionError = failure.userMessage`，`_notify()`；非 `AppFailure` 同样保留并给通用识别失败文字。失败不设置 `_formMessage` 阻断提交。合法全 `null` 响应不走失败分支，由成功态的 `hasRecognizableFields == false` 提示处理。
- 新方法 `retryRecognition()`：无 receipt、receipt 已过期、`recognizing` 或 `isSubmitting` 时返回；否则调用 `_recognizeCurrent`，使用同一 receipt，不重新上传；成功/全空响应应用规则同上；过期沿用 `isReceiptExpired` 与 `_enterExpiredReupload`。
- 手工修改追踪与按员工隔离：`updateStartsOn`/`updateEndsOn`/`updateSalary` 将对应 `EmployeeContractField` 加入当前员工的 `_manualContractEditsByUserId[_userId]`（`updateContractNo`/`updateSignedOn`/`updateTermType` 也标记但识别不触碰这些字段）；`startCreate` 系统建议值不标记人工修改，识别非空值可覆盖建议值。`load(userId)` 切换前保存当前员工草稿/文件/receipt/识别状态/错误/手改集合，切换后恢复目标员工状态（无状态初始化为空）；旧员工迟到响应 epoch 丢弃，手改集合不跨员工串用。`discardDraft`、`_revokeContractContent` 清除当前员工相关映射；`clearFile` 清除附件、receipt、识别状态/错误与递增识别 epoch，保留其它表单内容；`selectFile` 替换文件清旧识别与错误。
- **提交成功清理**：`submit()` 成功分支在清空 `_draft`/`_selectedFile`/`_receipt`/附件状态的同时，必须清除当前员工的 `_recognition`、`_recognitionPhase=idle`、`_recognitionError`、递增 `_recognitionEpoch`，并移除 `_recognitionsByUserId`/`_recognitionPhasesByUserId`/`_recognitionErrorsByUserId`/`_manualContractEditsByUserId` 当前员工条目；下一份草稿不残留旧警告，也不会因旧人工修改标记阻止新识别预填。其他用户映射不受影响。
- 不新增识别成功作为 `canSubmit` 条件；`validateDraft` 月薪规则来自基础变更；`_fieldErrorsFromFailure` 增加 `salary` 映射（识别失败不写字段错误）。控制器公开 getter：`recognition`、`recognitionPhase`、`recognitionError`（以及 `recognition?.hasRecognizableFields` 供 UI 区分成功预填与全空无可识别字段）。

### D3 已有员工身份快照、差异警告与识别状态 UI

- `EmployeeContractPane` 增加可选 `Personnel? employee`（仅用于标题展示与警告比较，不作为授权依据）；`pandora_actions/lib/admin/pages/admin_personnel_page.dart`：
  - `PersonnelDetailPaneState` 增加只读 getter `Personnel? get personnel => _controller.personnel;`；
  - 页面增加 `Personnel? _contractEmployee`；在 `onOpenContracts` 切换到合同窗格时 `setState(() { _contractEmployee = _detailKey.currentState?.personnel; _showContracts = true; })`；选择其它用户/返回资料/刷新时按选中用户更新或清空，`_buildContractsPane` 仅在 `_contractEmployee?.id == userId` 时传入 `EmployeeContractPane(employee: _contractEmployee)`，标题仍回退 `_personName(userId)`。详情尚未加载时不传入 employee，不显示警告（不影响上传/识别/提交）。
- `employee_contract_pane.dart` 新建表单差异警告：
  - 在附件区 `PersonnelFieldGridRow` 之后、表单错误/提交按钮之前渲染：使用 `widget.employee` 与 `controller.recognition` 调用 `identityMismatches`；每个 mismatch 渲染一行 `Text`，key `employee-contract-identity-warning-${field.name}`，文字为 `身份证号与当前员工不一致：识别值 ${recognized}，员工值 ${employeeValue.isEmpty ? '未填写' : employeeValue}`（姓名/手机号同理）。样式使用警告/错误色但位于独立警告区，不写入字段错误 map、不设置控件 `errorText`；无 mismatch 或识别失败/无 employee 时不渲染。警告不改变 `canSubmit`、不改变提交请求、不调用任何人员更新接口。
- 识别状态 UI：`_buildAttachment` 上传成功状态文本下方显示识别状态行（key `employee-contract-recognition-state`）：`recognizing` 显示“正在识别合同内容…”；`failed` 显示 `识别失败：${controller.recognitionError ?? '请重试或手工填写'}`；`succeeded` 且 `recognition.hasRecognizableFields == false` 显示“未识别到可识别字段，请手工填写或重新识别”；`succeeded` 且存在可识别字段显示“识别完成，请确认预填内容”（部分 `null` 亦属此成功态，不显示失败提示）；`idle` 不显示。识别失败、凭据过期或全空无可识别字段成功态时显示 `PaperButton`（key `employee-contract-retry-recognition`，label “重新识别”）按条件 `retryRecognition`；按钮在凭据过期/识别中/提交中禁用；全空/部分空均可直接手填后提交，不改变 `canSubmit`。识别状态与既有附件预览/下载相互独立：识别失败不关闭/不隐藏既有预览入口，不阻止本地 PDF 预览；预览入口/关闭与独立下载由 `preview-employee-contract-inline` 实现，本变更不新增预览 key 或复制关闭处理，识别状态仅更新自身状态并保持既有控制器通知契约兼容。
- 合同表单沿用基础变更的月薪输入/`TextEditingController`，仿照 `_contractNoController` 在 `_syncControllerText` 中同步 controller 的 `salary` 文本，仅当内容不同时赋值；日期/期限沿用既有 controller 驱动控件；保留离开草稿确认/保存并离开与 `onCreated` 刷新提醒。窗格不缓存识别字段到任何人员模型。

### D4 权限、隐私与测试落点（既有测试文件扩展）

- 权限：复用合同窗格仅管理员可见与后端 `mng:edit:ectr`；识别失败 `FORBIDDEN/UNAUTHENTICATED/admissionDenied` 时继续清空合同内容并进入 denied；附件预览/独立下载沿用 `preview-employee-contract-inline` 契约；警告与识别不新增任何请求/权限。
- 隐私：警告仅在管理员合同窗格内存显示识别值/员工值，不写日志/缓存文件/审计；不向人员资料提交识别身份值；错误文案不含 OSS 地址/对象 Key；前端测试使用 fake `EmployeeContractRepository`，不访问外部模型 API；OCR 真实 native/runtime 由基础变更既有测试覆盖；预览本体测试归 `preview-employee-contract-inline`。
- 前端既有测试文件扩展：
  - `pandora_actions/test/admin/personnel/employee_contract_controller_test.dart`：
    - `上传成功后自动识别并仅预填非空合同日期与月薪`（含部分字段 `null` 不覆盖现有值、不填默认值、日期按本地 `yyyy-MM-dd` 解析无时区漂移、部分 `null` 仍为成功不显示失败提示）；
    - `当前无固定期限时不写入识别结束日期`；
    - `管理员手改字段不被迟到识别覆盖`；
    - `提交成功后清空识别警告与人工修改并隔离下一草稿`（断言提交成功清识别/错误/警告/手改集合、递增代数，下一草稿可再次预填且无旧警告）；
    - `切换员工保留各自手改保护且不串用迟到识别`（断言 per-user 手改集合加载保存恢复，不跨员工串用）；
    - `识别失败保留已上传 PDF 凭据与表单并可重试同一凭据`（含失败/超时/权限撤销/凭据过期，重试同凭据不重传）；
    - `全空识别显示无可识别字段提示并允许重试或手填`（合法六字段全 `null`：成功响应不预填、不显示失败原因，保留 receipt/PDF，重试同凭据或手填可提交）；
    - `识别失败或缺失仍可人工补齐后提交`；
    - `替换文件或切换员工丢弃迟到识别`。
  - `pandora_actions/test/admin/personnel/employee_contract_pane_test.dart`：
    - `附件后按字段显示身份证号姓名手机号差异警告并同时显示识别值与员工值`（含 trim/身份证大写归一、员工空值“未填写”）；
    - `身份差异警告不阻断人工提交且不修改员工资料`；
    - `识别匹配或 null 字段不显示警告`；
    - `识别失败或无可识别字段显示提示与重新识别入口且保留附件状态`（失败/超时显示失败原因，合法全空显示“未识别到可识别字段”并显示重试/手填，部分 null 成功不显示失败提示）；
    - `无 employee 快照或识别未成功时不显示警告`；
    - `切换员工或替换文件后旧警告消失`。
  - 更新 `pandora_actions/test/admin/personnel/support/fake_employee_contract_repository.dart`，为 `recognizeContract` 提供默认成功（六字段 null）与可编排 Completer/异常；`employee_contract_pane_test.dart` 构造窗格时传入测试 `Personnel`（含 idCard/name/phone）；`admin_personnel_page_test.dart` 补充合同窗格打开时员工快照传递验证；不新增测试文件/测试类、不新增 SPEC 检查器或 CI 门禁；不修改/重复 `preview-employee-contract-inline` 的草稿/已保存附件预览与独立下载测试。
- 依赖：依赖 `add-contract-recognition-and-salary` 提供的后端识别端点、`EmployeeContractRecognition`、`recognizeContract` 适配器、新合同月薪字段与 `EmployeeContractRules`，并保留其已确定的本地 WeChatOCR-SDK v0.2.1/JNA 5.14.0 与官方 Linux runtime 方案；依赖 `preview-employee-contract-inline` 共享预览入口与独立下载契约，不重复实现或修改其测试；不改 OpenAPI、后端代码或权限矩阵。

## Risks / Trade-offs

- **识别依赖**：复用基础变更已实测定型的本地 WeChatOCR-SDK v0.2.1 + JNA 5.14.0 与官方 Linux 微信 4.1.13.29 runtime/`ocr_model`、glibc 业务镜像与 CD 运行包交付，以及原 `AI_MODEL` 模型通道。
- **预览归属**：共享预览入口/外部关闭契约与独立下载由 `preview-employee-contract-inline` 负责；本变更不复制实现/测试，只保证识别状态变化（识别中/失败/成功/提交清理）不关闭或禁用已上传附件预览、不改变下载契约。
- **提交后状态残留**：提交成功必须清除识别/错误/警告/手改集合并递增代数，否则下一份草稿可能残留警告或阻止预填；通过专门既有测试覆盖。
- **按员工手改隔离**：`_manualContractEditsByUserId` 随员工草稿/文件/receipt/识别状态同生命周期保存恢复，避免单集合导致的跨员工覆盖或丢失；切换员工/替换/放弃/失权/提交后按规则清理。
- **员工快照时机**：警告比较使用进入合同窗格时从详情控制器取得的完整 `Personnel` 快照；若外部同时修改员工资料，退出合同窗格返回资料刷新后再进入即可更新。详情未加载/测试未提供 employee 时不显示警告，仍不阻断合同流程。
- **识别延迟与手改冲突**：识别自动异步；用 per-user 手改集合保护人工输入，用 file/upload/recognition/user epoch 防止旧响应串入新文件或新员工；失败不改变表单值；不设业务页数上限/截断，超时/失败保留 PDF 与表单可手填。
- **警告与门禁边界**：差异警告独立于字段错误，不改变 `canSubmit` 与提交载荷；识别身份值仅用于文字提示，不写入员工或合同，管理员需自行决定是否去资料页维护员工身份。
- **测试稳定性**：既有上传测试因自动识别新增请求，fake repository 默认返回即时全 `null` 成功（合法全空显示“无可识别字段”提示并保持表单，不视为失败/不阻断提交）；新增行为测试显式编排部分 null、全 null、Completer/错误，不依赖真实网络/时间/外部模型 API/浏览器 PDF 插件；真实 native/runtime 中文 PDF 由基础变更既有测试覆盖。
