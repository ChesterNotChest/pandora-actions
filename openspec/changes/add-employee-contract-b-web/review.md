# 实现审查

## 审查记录

- PR：#111，`add-employee-contract-b-web`。
- 实现提交：`4eca89717139eff7651bf8d5f3787ba89ed7bd0d`。
- 依据：分配的 `add-employee-contract-b-web` 全部增量 SPEC、proposal、design、tasks、test-plan；实际入口、窗格、控制器、仓储适配及测试正文。接口对照 A 的实际 DTO、控制器和批准设计。
- 本轮仅更新本审查记录；未修改实现、规格、任务勾选或测试，也未运行测试。

## 结论

VERDICT: REQUEST_CHANGES

本分支使用了分配的 SPEC，没有另外 propose。模型、控制器、分页和状态展示已开展，但下列真实入口、协议与交互缺口尚未符合规格。A 或人员双栏分支未合入时，可以按已批准契约准备桥接；桥接仍须消费真实合同，不能自行约定另一个响应形状。

## 审查意见

### 1. [P1] 生产入口给合同窗格无界高度，打开即产生布局错误

定位：[人员详情中的承载](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/personnel_detail_dialog.dart#L320)、[合同窗格 Expanded](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L106)。

生产入口将 `EmployeeContractPane` 放在仅限定宽度的 `SingleChildScrollView` 内，而窗格根 Column 包含纵向 Expanded，无法获得有限高度。独立测试给 pane 的有限空间没有覆盖这个生产组合。依照“劳动合同在员工右栏原位管理”和 design D1/D2，接入人员工作区的有界右栏、保留上下区域的滚动边界；不要以旧详情弹窗作为最终交付。

### 2. [P1] 真实选择文件入口未接线，multipart 文件名也被丢弃

定位：[生产 EmployeeContractPane 构建](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/personnel_detail_dialog.dart#L325)、[_pickFile](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L592)、[上传适配](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/api/backend_employee_contract_repository.dart#L67)。

生产构建未传 `onPickPdf`，按钮点击后直接返回，用户无法开始上传。此外上传方法接收 `fileName` 却只发送 `PartValueFile<List<int>>`；当前 Chopper 对该类型构造的 MultipartFile 没有 filename，不能按 A 的 MultipartFile 文件字段正确接收。依照“完整表单与附件成功后提交”和 design D3，接入实际 Web 文件选择，并发送有文件名和正确类型的文件 part。测试应从生产入口选取文件并核对真实上传请求，而非直接调用 controller 冒充入口完成。

### 3. [P1] 未生效状态没有消费 A 的 PENDING 字面量

定位：[EmployeeContractStatus.tryParse](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_models.dart#L87)；对照 [A 的状态定义](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/services/EmployeeContractModule/EmployeeContractStatus.java#L17)。

A 返回 `PENDING`，B 只接受 `PENDING_ACTIVATION/NOT_STARTED`。只要列表中有一份未生效合同，整页解析就会失败，跨页默认详情也一样失败。依照“默认合同跨页及规范文件名”、design D2 与 A 契约使用真实状态值；不要保留自行猜测的兼容值。适配测试应使用 A 的真实响应。

### 4. [P1] 停用已成功却按完整合同解析结果，前端会报告失败

定位：[disableContract](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/api/backend_employee_contract_repository.dart#L103)；对照 [A 的 DisableResult](https://github.com/ChesterNotChest/pandora-actions/blob/455fba19adf2aeff534f36901d0871bf9fd87b0b/pandora_server/src/com/pandora/server/requests/EmployeeContractDtos.java#L69)。

A 停用只返回 `contractId/disabledAt`，B 立即用完整 `EmployeeContract.fromJson` 读取必填 userId、编号、日期等。后端已不可逆停用，前端却抛解析错误并保持旧展示。依照“停用下载和列表到期提示 / 到期边界与停用刷新”及 design D4，正确消费停用结果，再按同一合同 id 刷新真实详情、历史及提醒。当前适配测试把停用响应伪造成完整合同，应改为真实载荷。

### 5. [P1] 下载既按错误的 JSON 协议读取，也没有把文件交给浏览器

定位：[downloadAttachment](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/api/backend_employee_contract_repository.dart#L116)、[_download](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L615)。

A 附件端点返回 `application/pdf` 原始字节，B 通过 JSON envelope 请求读取 `data` 数组，和批准的下载合同不符；即使仓储返回了附件，按钮也丢弃返回值，只显示“附件已读取”，没有浏览器保存/下载动作。依照“下载按所选历史合同”“跨页默认与历史下载名”和 design D4，复用认证、超时和失败处理读取 PDF 字节，并以该合同的服务端规范名交给浏览器下载。不要要求 A 改成 JSON 数组或公开 OSS 地址。

### 6. [P2] 创建或停用成功后忙碌状态永不复位

定位：[submit 成功路径](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L440)、[disableSelected 成功路径](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L496)。

`_isSubmitting/_isDisabling` 只在失败或切员工时置回 false，成功路径始终保留 true。同一员工成功创建一份后无法再提交新合同；成功停用一份后，选择另一份仍无法停用。依照 design D3/D4 的创建、历史选择及停用流程，在当前请求结束时正确复位，同时保持重复点击防重；补足同一员工连续操作的断言。

### 7. [P1] 快速选择历史合同时会串用响应，加载期间还可能停用错记录

定位：[selectContract](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L245)、[停用按钮](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L251)。

选择 B 时先改 selectedContractId，却保留 A 的详情；按钮只检查 isDisabling，加载 B 期间点击停用会向 B 发请求，而上方仍展示 A。快速选择 B/C 的响应也只校验 userEpoch，先发请求的迟到响应可以覆盖后选记录。依照“下载按所选历史合同”和 design D2/D4，为历史选择核对当前请求及合同 id；详情与所选 id 不一致时停止相关写动作，迟到响应不得改变后选记录。

### 8. [P2] 收到失权响应后仍保留合同敏感内容

定位：[列表失败路径](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L702)、[下载失败路径](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L549)。

读取、停用或下载收到 forbidden 后只保存 error，已有 page、selectedContract、草稿及凭据没有清除，页面仍继续展示原合同内容。design D4 明确要求失权立即清合同内容和到期数据、保留人员基础页。按共享 AppFailure 的授权失败类型收束合同状态和在途请求，避免把失权当普通可重试读取错误。

### 9. [P2] 新建草稿返回或切人没有保存/放弃/取消确认

定位：[返回资料](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L140)、[backToDetail](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L292)。

当前直接退出或缓存草稿，没有使用已有人员离开确认；离开人员页面后控制器销毁，缓存也随之丢失。按 design D2 复用人员工作区的离开保护：切员工、返回资料及离页时处理保存/放弃/取消，并保留选中员工及左表条件。不要为合同另建一套页面或离开框架。

### 10. [P2] 提交按钮未使用上传门槛，凭据过期也没有进入重传状态

定位：[提交按钮](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L419)、[submit](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L423)。

按钮只按 isSubmitting 禁用，尚未上传成功也可点击；controller 的 canSubmit 未被使用，expiresAt 没有参与任何提示或状态更新。后端因凭据过期拒绝时，文件仍保持 uploaded，继续点击会重复使用失效凭据。依照“完整表单与附件成功后提交 / 静态校验和上传门槛、并发冲突和凭据过期”及 design D3，明确上传成功与有效凭据的提交门槛，过期提示并提供同文件重传，保留其它输入；最终有效性仍由 A 验证。

### 11. [P2] 批量到期提醒尚未接到人员列表

定位：[仅定义的提醒控制器](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L824)、[任务 4.1–4.3](https://github.com/ChesterNotChest/pandora-actions/blob/4eca89717139eff7651bf8d5f3787ba89ed7bd0d/openspec/changes/add-employee-contract-b-web/tasks.md#L1)。

虽然已有独立提醒控制器和测试，生产人员页没有实例化/调用它，也没有姓名下的提醒、独立失败重试及创建/停用后的失效接线。依照“停用下载和列表到期提示 / 批量提醒失败与分页更新、到期边界与停用刷新”以及 design D4，消费本批去重员工 id 一次查询并显示，使用服务端天数，条件/分页/会话切换丢弃旧响应。已保留未勾选的 4.1–4.3 应继续按真实接线与联调完成。

## 任务记录与 QUESTIONS

1.1、1.2 的右栏接入，1.3 的真实客户端适配，以及 2.2、2.3、3.1、3.2 的入口/状态/下载部分仍有上述缺口；先恢复相应未完成勾选，修复后按既有场景与真实断言重新确认。现有隔离窗格及假响应测试不足以覆盖这些生产入口差异，应补在现有业务测试中，不新增规格检查器。

根 QUESTIONS 的文件选择和双栏承载两项属于既定实施与对接工作，不需要新的用户决策。按批准设计完成后删除已解决问题并同步计数，保留其余问题格式；不要继续用“等待插件选型/另一个分支”替代已明确的实现工作。
