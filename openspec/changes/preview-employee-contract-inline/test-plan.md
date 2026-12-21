# Test Plan

## frontend--admin-personnel

### Requirement: 合同附件同页弹窗预览

#### Scenario: 已保存合同附件同页预览

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::保存合同附件名称打开同页预览，不跳转或下载
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::本地字节与延迟加载共用同一预览入口
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::字节实际传入PDF显示组件
  - [ ] pandora_actions/test/api_admin/personnel/backend_employee_contract_repository_test.dart::预览沿用受控附件路径与认证
  - [X] pandora_actions/test/admin/personnel/admin_personnel_page_test.dart::非管理员看不到任何写入口与合同入口，详情只读
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 点击已保存合同附件名称后出现同页弹窗，未新增路由/未调用 `saveAttachmentToBrowser` 或创建锚点下载；`loadBytes` 经现有管理员受控附件路径（`downloadPath` 或既有回退路径，带认证头）取得当前 `userId`/`contractId` 的真实 PDF 字节，弹窗标题使用服务端 `attachmentName`；调用时捕获 `userId`/`contractId`/会话信息作为 `isCurrent`；关闭按钮/遮罩/返回关闭后员工、合同选择和历史列表保持；非管理员在管理端看不到合同入口。VM 用例断言 stub 的 `EmployeeContractPdfView` 收到正确字节、弹窗加载/关闭生命周期；浏览器验收用例使用真实 Web 条件实现断言 iframe/`blob:` URL 出现、关闭后 iframe 移除且不跳页/不触发锚点下载，并观察浏览器 PDF 渲染。
- Coverage note: 计划新增/更新 VM 用例及浏览器验收用例，尚未创建确认；VM stub 不验证 iframe 创建或 PDF 渲染，真实 Web Blob/iframe 与 PDF 渲染由上述浏览器验收用例覆盖；服务端管理员专属读取/拒绝、私有 OSS 与 20 MiB 约束沿用既有 `backend--employee-contract` 实现及 `EmployeeContractHttpTest.java::roleMatrix`/`nonAdminRejected` 测试，本次无后端增量。

#### Scenario: 预览独立于下载

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::预览与下载按钮互不替代
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::预览受控读取返回真实字节且不改变下载状态与提示
- Assertion scope: 点击附件名称只发起预览读取并打开弹窗，不调用 `saveAttachmentToBrowser`、不改变 `_isDownloading` / `downloadFailure` / `actionMessage`；点击下载按钮仍走原 `downloadSelected` + 原保存方式并使用服务端规范文件名，且不打开预览；两侧失败信息互不串用。
- Coverage note: 计划新增/更新前端用例，尚未创建确认。

#### Scenario: 预览失败与权限隔离

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_controller_test.dart::预览受控读取失败与权限撤销隔离且不落地旧附件
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::加载失败窗内提示且可关闭
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::预览失败窗内提示且不泄露存储信息
- Assertion scope: `loadBytes` 抛出的读取/权限/既有校验错误在弹窗内显示可读错误且仍可关闭，不创建 PDF 视图，错误文本不含 OSS Key、Bucket、存储路径或公开地址；预览中权限撤销触发既有合同内容清空，后续 `closeSignal` 通知时 `isCurrent()` 因合同/员工已失效返回 false 而关闭预览，不保留旧附件数据。
- Coverage note: 计划新增/更新前端用例，尚未创建确认；非管理员及无权访问由既有 `EmployeeContractHttpTest.java::roleMatrix`/`nonAdminRejected` 覆盖（服务端拒绝，不在前端测试重复断言）；PDF 真实格式/20 MiB 准入沿用既有 `employee_contract_controller_test.dart::非 PDF、空文件、超 20MiB、坏文件头都被前置拒绝` 与服务端规则，预览入口不重复校验。

#### Scenario: 关闭与迟到响应释放资源

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::关闭预览后迟到加载被丢弃且不创建PDF视图
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知且isCurrent为假时关闭当前预览并丢弃迟到加载
  - [ ] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::切换员工或合同关闭旧预览且不串附件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 加载中关闭弹窗，或收到 `closeSignal` 通知且 `isCurrent()` 返回 false 后，只关闭当前预览路由并丢弃迟到 `loadBytes` 结果，不重建/显示视图，不写入已关闭窗或新目标；关闭已打开预览后视图移出组件树、弹窗局部字节引用释放且 `closeSignal` 监听移除；切换员工/合同、退出账号使 `isCurrent()` 为 false 后旧预览关闭，重新打开新目标时重新读取独立字节，不串内容；浏览器验收断言真实 Web iframe 在关闭后移除，控制器/全局不缓存预览字节。
- Coverage note: 计划新增/更新用例，尚未创建确认；VM 用例以 stub 覆盖弹窗/监听/字段生命周期，真实 Web Blob URL 撤销与 iframe 移除由 `pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe` 在浏览器条件实现上验收，不新增注入句柄或 CI 门禁。

### Requirement: 上传后草稿附件预览与共享入口

#### Scenario: 上传成功后可预览本地草稿

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::上传成功后未提交草稿附件可预览且关闭不丢文件
  - [ ] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::本地字节直接显示且不调用附件读取
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::字节实际传入PDF显示组件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: 合法 PDF 上传成功且未提交时，草稿附件名称可点击并调用 `showEmployeeContractAttachmentPreview(context, attachmentName, bytes: ..., closeSignal: controller, isCurrent: ...)` 打开与已保存合同相同的预览窗，展示本地 `fileName` 与字节；`isCurrent` 捕获当前员工、表单模式、本地文件对象身份与上传阶段；不调用附件读取接口、不要求或生成 `userId`/`contractId`；未上传/上传失败/清除文件时无可用预览入口；提交成功后同一附件改走已保存合同受控读取路径。VM 断言 stub 视图收到本地字节；浏览器验收断言真实 Web iframe/PDF 显示。
- Coverage note: 计划新增/更新用例，尚未创建确认；VM stub 不验证真实 iframe/PDF 渲染，本地字节在真实 Web 的显示由上述浏览器验收用例覆盖。

#### Scenario: 草稿预览源切换与资源释放

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知且isCurrent为假时关闭当前预览并丢弃迟到加载
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::草稿清除替换经closeSignal关闭旧预览
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::首份合同清除替换切换经closeSignal关闭旧预览
- Assertion scope: 现有合同窗格（`prefill-existing-employee-contracts` 复用）与新增人员表单（`require-contract-on-employee-create`）在草稿预览打开/加载中遇到关闭按钮、`selectFile`/`selectContractFile` 替换文件、`clearFile`/`clearContractFile`、上传失败重选、`discardDraft`/放弃、切换员工或退出账号时，controller 通知后由各自 `isCurrent` 捕获的员工/表单/本地文件对象身份判断返回 false，关闭当前预览并丢弃迟到结果；关闭预览不调用控制器清理方法、不清除未放弃的草稿字段与待提交文件；预览与上传/下载状态互不影响。
- Coverage note: 计划新增/更新现有窗格用例并由消费计划补充新增人员表单用例，均尚未创建确认；两消费计划统一传 `closeSignal: controller` + 捕获目标身份的 `isCurrent`，不复制预览实现；真实 Web iframe/Blob 释放由浏览器验收用例覆盖。

#### Scenario: 普通状态通知保持当前预览

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::closeSignal通知但isCurrent为真时保持预览
  - [x] pandora_actions/test/admin/personnel/employee_contract_pane_test.dart::识别或字段普通通知不关闭草稿预览
  - [ ] pandora_actions/test/admin/personnel/personnel_form_dialog_test.dart::识别状态和字段普通变动不关闭首合同预览
- Assertion scope: 草稿预览打开且当前员工/合同或本地文件对象与会话状态未变时，分别触发控制器后台识别中/识别成功/识别失败、上传/加载状态展示、普通表单字段编辑等非目标失效通知；`closeSignal` 通知到达后 `isCurrent()` 返回 true，当前预览保持打开、不重建 PDF 视图、不丢失已显示字节；仅当文件对象身份、员工/合同标识、表单模式/所属表单或会话状态变化使 `isCurrent()` 返回 false 时才关闭并丢弃迟到结果。
- Coverage note: 计划新增/更新共享入口、现有合同窗格与新增人员表单用例，尚未创建确认；两消费计划均以捕获目标身份/文件对象/会话状态的 `isCurrent` 回调接入，不新造 notifier/句柄；VM stub 覆盖通知判断与生命周期，真实 Web 视图保持由浏览器验收覆盖。

#### Scenario: 共享入口不绑定用户标识

- Test/check:
  - [x] pandora_actions/test/admin/personnel/employee_contract_attachment_preview_test.dart::共享预览入口不要求userId且两类来源复用同一组件
  - [x] pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe
- Assertion scope: `showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})` 不要求 `userId`/`contractId`；`bytes` 与 `loadBytes` 两条路径调用同一弹窗/PDF 视图/关闭释放逻辑，`closeSignal` 与 `isCurrent` 成对使用（仅两者均传入时监听，通知时仅 `isCurrent() == false` 关闭）；本地草稿（含模拟尚无 `userId` 的新员工首合同草稿）直接显示、不发任何附件请求、不构造假标识；已保存合同通过受控 `loadBytes` 进入同一入口，加载/权限失败按弹窗错误规则处理且不泄露存储信息；浏览器验收确认真实 Web 条件实现复用同一 iframe/Blob 预览。
- Coverage note: 计划新增用例，尚未创建确认；VM stub 仅断言字节传入与弹窗/关闭生命周期，真实 Web iframe/PDF 渲染由浏览器验收用例覆盖；新员工必传首合同页面流程由 `require-contract-on-employee-create` 按相同签名与 `closeSignal`/`isCurrent` 调用，已有员工流程由 `prefill-existing-employee-contracts` 复用合同窗格调用。
