# Design

## Context

当前核对的真实实现与约束：

- 实际人员合同目录为 `pandora_actions/lib/admin/features/personnel/`（不存在 `lib/features/admin/personnel`）；已有组件 `widgets/employee_contract_pane.dart`、条件导入示例 `attachment_downloader.dart`/`attachment_downloader_web.dart`/`attachment_downloader_stub.dart` 与 `contract_file_picker.dart`/`_web.dart`/`_stub.dart`，Web 依赖已有 `package:web`、`dart:js_interop`，项目没有现成 PDF 预览组件或渲染包。
- `EmployeeContractPane` 的已保存合同详情把附件名显示为不可点击的 `AdminOverflowText`，另有独立 `下载附件` 按钮（key `employee-contract-download`）。点击下载走 `_download()` → `EmployeeContractController.downloadSelected()` → `BackendEmployeeContractRepository.downloadAttachment()`：先按所选 `userId`/`contractId` 调详情接口，再用服务端 `downloadPath`（缺省回退 `/api/users/{userId}/employee-contracts/{contractId}/attachment`）经 `AdminApi.fetchBinary` 读取原始 `application/pdf` 字节，最后由 `saveAttachmentToBrowser()` 在 Web 用 Blob + `HTMLAnchorElement.download` 触发保存并释放 Blob URL。
- 新建合同草稿由 `EmployeeContractController` 管理：`selectFile` 接收 `contract_file_pick.dart` 的 `EmployeeContractFilePick(fileName, List<int> bytes)`；控制器通过既有 `validateFile` 校验 `.pdf` 扩展名、非空、`%PDF-` 头和 20 MiB 上限后自动上传，成功后 `_attachmentPhase == uploaded` 且有 `_receipt`、`_selectedFile`（`EmployeeContractSelectedFile` 保留 fileName/bytes/size）。`EmployeeContractPane._buildAttachment` 只显示选择/上传状态文本，没有可点击预览；失败、上传中、替换、清除、放弃草稿、切员工、提交成功均已有各自的状态复位/代数处理。
- 已保存附件的服务端约束已由 `backend--employee-contract` 固定：仅管理员 `ectr` 权限、私有 OSS 受控流式读取、`Content-Type: application/pdf`、`Content-Disposition: attachment` 安全规范名、`X-Content-Type-Options: nosniff`、`Cache-Control: no-store/private`，上传只接受真实可解析 PDF 且 ≤20 MiB，不返回对象 Key/Bucket/签名 URL。预览不新增或修改服务端接口；`Content-Disposition: attachment` 只影响浏览器直接导航，本方案经 HTTP 取字节后在内嵌视图展示，不导航到该地址。
- 管理端人员页已有 `showDialog` / `Dialog` / `AlertDialog`、`PaperButton`、`PaperIconButton`、`PaperCard`、`AdminOverflowText`、`AppTheme` 等组件；本变更不新造主题、颜色、排版体系或页面路由。用户已确认：上传成功即可预览；任何附件名称超链接点击都在同页弹窗打开预览；独立下载按钮及原方式保留。

## Goals / Non-Goals

**Goals:**

- 已保存合同和“上传成功但未提交”的草稿附件通过同一共享入口在同一页面打开可关闭的 PDF 预览窗。
- 保存后预览复用现有管理员专属受控 OSS 读取；保存前预览只用本地已上传成功文件的内存字节，不发附件接口、不要求或构造 `userId`/`contractId`。
- 共享入口接收附件名称 + 本地字节或加载函数，并可接收成对的调用方现有 `Listenable`（如合同/表单控制器 `ChangeNotifier`）`closeSignal` 与 `bool Function()? isCurrent`；每次通知仅在 `isCurrent() == false` 时关闭，普通状态通知保持预览；不引入额外抽象框架，也不重复做已有 PDF/20 MiB 校验。
- 明确预览加载、错误、关闭、替换、切换、失权、迟到响应的资源释放；Blob URL/iframe/预览字节不长期保留。
- 保留独立下载按钮与原交付方式，预览不下载、下载不预览。

**Non-Goals:**

- 不新增/修改后端接口、OSS 权限、PDF 20 MiB 校验、响应头或 OpenAPI 契约。
- 不引入 `pdfrx`/`printing`/`syncfusion` 等新 PDF 渲染依赖，不新增主题/版式、独立路由或预览抽象层。
- 不实现新员工必传首合同页面流程；本变更仅提供不依赖 `userId`/`contractId` 的共享预览入口及现有员工合同窗格接入。
- 不改变现有下载方式、附件命名、上传凭据、权限矩阵或 APP 无合同入口的边界；不提供 PDF 编辑、批注或离线缓存。

## Decisions

### D1：共享预览入口的准确路径与签名

共享入口放在实际存在的共享组件目录：

`pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart`

导出唯一入口函数：

```dart
Future<void> showEmployeeContractAttachmentPreview(
  BuildContext context,
  String attachmentName, {
  List<int>? bytes,
  Future<List<int>> Function()? loadBytes,
  Listenable? closeSignal,
  bool Function()? isCurrent,
})
```

- 调用方必须且只需提供 `bytes` 或 `loadBytes` 之一：未保存草稿传 `bytes: controller.selectedFile!.bytes`；已保存合同传 `loadBytes: () => controller.loadSelectedAttachmentForPreview()`。可选 `closeSignal` 与 `isCurrent` 成对传入：`closeSignal` 复用调用方现有 `ChangeNotifier`（`EmployeeContractController`、`PersonnelFormController`），`isCurrent` 由调用方在打开时捕获目标员工/合同或本地文件对象身份与会话状态后判断当前是否仍同一附件。只有两者都提供才注册监听；每次收到通知先调用 `isCurrent()`，返回 `true` 时保持当前预览不动（忽略后台识别成功、加载状态更新、普通字段变动等普通 notify），返回 `false` 时才关闭自身预览路由、标记已关闭并丢弃迟到加载结果；`dispose`/`finally` 移除监听。函数签名不含 `userId`/`contractId`，不拼接/猜测员工或合同标识。
- 函数内部用 `showDialog<void>` + `Dialog` 呈现既有主题样式弹窗：头部显示 `attachmentName`、关闭按钮（沿用现有 `PaperIconButton`/`PaperButton`、`AdminOverflowText`/`AppTheme` 等组件，不新增颜色/版式 token）；正文按需显示加载态、错误态或 PDF 视图。关闭按钮/遮罩/返回/Esc（平台支持时）直接关闭弹窗；`closeSignal` 通知仅在 `isCurrent() == false` 时关闭弹窗；关闭时通过弹窗自身 `ModalRoute`/`Navigator` 仅关闭本预览路由，不误关其它弹窗；不调用 `context.push`、不导航新页、不调用 `saveAttachmentToBrowser`。
- `bytes` 直接进入 PDF 视图；`loadBytes` 由弹窗内 `StatefulWidget` 在 `initState` 触发并 `await`，期间显示加载态，抛出异常时在窗内显示可理解错误（`AppFailure.userMessage` 或通用“附件读取失败，请重试”）并保持可关闭；关闭后 `mounted == false` 时丢弃迟到结果，不重建/显示到已关闭窗。弹窗不重复做 `.pdf` 扩展名、非空、`%PDF-` 头或 20 MiB 校验，完全复用既有 `EmployeeContractController.validateFile`、上传校验与服务端受控读取规则；只捕获并显示加载/读取失败。
- 弹窗关闭时释放自身局部字节引用与状态；不把字节写入控制器或全局缓存。`EmployeeContractPane` 只维护当前是否由本窗格打开了预览（如 `_previewOpen`）与 `Future` 收尾清理，在 `finally`/`dispose` 复位，避免叠加多个预览；目标失效时通过 `isCurrent()` 返回 false 触发关闭当前预览，窗格销毁或替换控制器时的兜底关闭只针对自身打开的预览路由。

### D2：已保存合同接入与独立下载

- `EmployeeContractPane._buildContractDetail` 将附件名称从纯 `AdminOverflowText` 改为可点击入口（保留原展示名/语义与无障碍标签），点击时捕获目标员工/合同身份与会话状态并调用：
  ```dart
  final controller = widget.controller;
  final userId = controller.userId;
  final contractId = controller.selectedContractId;
  showEmployeeContractAttachmentPreview(
    context,
    contract.attachmentName,
    loadBytes: () => controller.loadSelectedAttachmentForPreview(),
    closeSignal: controller,
    isCurrent: () =>
        mounted &&
        identical(widget.controller, controller) &&
        controller.userId == userId &&
        controller.selectedContractId == contractId &&
        controller.selectedContract?.contractId == contractId &&
        controller.mode == EmployeeContractPaneMode.list,
  )
  ```
- 在 `EmployeeContractController` 新增 `Future<List<int>> loadSelectedAttachmentForPreview()`（与 `downloadSelected` 同级职责，但独立状态）：
  - 校验当前 `userId`、所选 `contractId`、未处于详情加载中且所选合同与 id 一致，捕获 `_userEpoch`/`_selectEpoch`；复用 `repository.downloadAttachment(userId: ..., contractId: ...)`（内部仍是现有详情读取 + 服务端 `downloadPath`/回退路径 + 经 Bearer 的 `AdminApi.fetchBinary`）。返回结果校验 `attachment.contractId == contractId` 后返回 `attachment.bytes`。
  - 请求期间若用户/所选合同变化、进入新建或失权，丢弃迟到结果并按取消/失败结束；不写入旧目标。收到权限撤销类 `AppFailure` 时沿用 `_revokeContractContent()`，由窗格关闭预览。
  - **不修改** `_isDownloading`、`_downloadFailure`、`_actionMessage`，不调用 `saveAttachmentToBrowser()`；下载按钮 `key`/文案/行为与 `_download()` 完全保持。普通读取失败通过 `loadBytes` 抛给预览窗内显示，不伪装成下载失败或成功。
- 控制器/弹窗只保留本次读取所需局部引用，关闭后释放；预览与下载可各自独立发起，不互相复用结果状态。

### D3：未提交草稿接入（上传成功即允许预览）

- `EmployeeContractPane._buildAttachment` 中，当 `attachmentPhase == uploaded` 且 `selectedFile != null` 时，将当前附件名/上传成功状态中的文件名作为可点击入口；点击捕获本地文件对象身份、目标员工与当前表单模式后调用：
  ```dart
  final controller = widget.controller;
  final file = controller.selectedFile!;
  final userId = controller.userId;
  showEmployeeContractAttachmentPreview(
    context,
    file.fileName,
    bytes: file.bytes,
    closeSignal: controller,
    isCurrent: () =>
        mounted &&
        identical(widget.controller, controller) &&
        controller.userId == userId &&
        controller.mode == EmployeeContractPaneMode.create &&
        identical(controller.selectedFile, file) &&
        controller.attachmentPhase == EmployeeContractAttachmentPhase.uploaded,
  )
  ```
- 该路径不调用 `repository.downloadAttachment`、不访问合同附件接口、不需要 `userId`/`contractId`、不构造假员工标识；新员工首合同草稿等无 `userId` 场景可直接传同名函数的本地 `bytes`。
- 上传未成功、上传失败、未选择或已清除文件时不可预览；上传成功即可预览，上传凭据过期不阻止本地字节预览（预览不依赖服务端）。关闭预览不调用 `clearFile()`/`discardDraft()`，不清除草稿字段与待提交文件。
- 文件替换（`selectFile` 重新选文件）、`clearFile()`、上传失败重选、`discardDraft()`、切换员工/退出会话/失权时，controller 通知到达后由 `isCurrent()` 检查发现本地文件对象身份/员工/阶段/模式已变化（返回 false）才关闭当前预览并清理窗格预览标记；识别中/成功/失败、上传状态展示、普通字段编辑等通知因 `isCurrent()` 为 true 保持预览。提交成功后控制器原有逻辑清空 `_selectedFile`/`_receipt`/阶段，后续附件按 D2 已保存合同路径预览。
- 消费方调用方式（共用同一签名/实例，不复制预览实现）：
  - `prefill-existing-employee-contracts` 复用现有 `EmployeeContractPane`：草稿点击与已保存合同点击都沿用 D2/D3 的 `closeSignal: controller` + 捕获身份/文件对象/会话状态的 `isCurrent` 回调；`selectFile`、`clearFile`、`discardDraft`、切换员工/重置、失权/会话变化使 `isCurrent()` 为 false 时关闭旧预览并丢弃迟到结果；识别进度/成功/失败通知保持预览打开；关闭预览保留草稿/文件/识别状态。
  - `require-contract-on-employee-create` 的新增人员表单：`PersonnelFormDialog` 上传成功后以 `PersonnelFormController`（已是 `ChangeNotifier`）调用：
    ```dart
    final controller = widget.controller;
    final file = controller.selectedContractFile!;
    showEmployeeContractAttachmentPreview(
      context,
      file.fileName,
      bytes: file.bytes,
      closeSignal: controller,
      isCurrent: () =>
          mounted &&
          identical(widget.controller, controller) &&
          controller.mode == PersonnelFormMode.create &&
          identical(controller.selectedContractFile, file),
    )
    ```
    `selectContractFile` 替换文件、`clearContractFile`、清除/放弃、切换/取消、提交成功及失权/会话变化使 `isCurrent()` 为 false 时关闭旧预览；识别状态变化、识别预填/普通字段编辑等通知因文件对象身份与表单仍当前而保持预览；该路径不要求/构造 `userId`/`contractId`，关闭预览不丢表单/文件/凭据。
  - `add-contract-recognition-and-salary` 不实现预览 UI；其合同窗格/新合同表单接线沿用上述两个调用方的入口与 `closeSignal`/`isCurrent` 约定。

### D4：真实 Web 条件导入与最小 Blob iframe 封装

条件导入文件与主入口同目录，沿用项目既有 `if (dart.library.html)` 约定：

- `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart`：主入口文件，包含
  ```dart
  import 'employee_contract_attachment_preview_stub.dart'
      if (dart.library.html) 'employee_contract_attachment_preview_web.dart';
  ```
  并使用同名的 `EmployeeContractPdfView(bytes: bytes)` 组件。
- `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview_web.dart`：最小 Web 封装，`EmployeeContractPdfView` 为 `StatefulWidget`，接收 `List<int> bytes`：
  - 静态递增计数生成唯一 `viewType`（如 `'employee-contract-pdf-${_nextViewType++}'`）。
  - `initState` 中用 `Uint8List.fromList(bytes)` 构造 `web.Blob(<JSAny>[...].toJS, web.BlobPropertyBag(type: 'application/pdf'))`，`web.URL.createObjectURL(blob)` 得到对象 URL；创建 `web.HTMLIFrameElement`，设置 `src=url`、`style.border='0'`、宽高 `100%`，不设置 `download`、不创建锚点；通过 `dart:ui_web` 的 `platformViewRegistry.registerViewFactory(viewType, (int viewId) => _iframe!)` 注册，`build` 返回 `HtmlElementView(viewType: viewType)`。
  - `dispose` 中仅释放一次：`web.URL.revokeObjectURL(url)`（若 URL 非空后置空）并清空 iframe 引用；不保留字节/URL 到静态或全局缓存。不添加 PDF 校验或解码逻辑。
- `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview_stub.dart`：同名 `EmployeeContractPdfView`，在非 Web/测试环境返回明确“不支持预览”文本/空视图，不引入 `package:web` 或 `dart:ui_web`。
- 若浏览器自身禁用内嵌 PDF 查看，iframe 无法渲染时保持弹窗可关闭，不改为新页面或强制下载；不增加额外 PDF 解析/渲染库。
- 测试边界与真实 Web 验收：VM widget 测试使用 stub，只断言 `EmployeeContractPdfView` 收到正确字节、弹窗加载/错误/关闭/迟到与 `closeSignal` 生命周期，不验证 iframe 创建或 PDF 渲染；真实 Web 条件实现由既有浏览器验收入口 `pandora_actions/test/chrome_ui_acceptance.dart` 中计划新增的 `Browser: 合同附件同页预览显示并释放iframe` 覆盖（用真实 `employee_contract_attachment_preview_web.dart` 断言 iframe/Blob URL 出现、关闭后移除且不跳页/不触发锚点下载、记录浏览器 PDF 插件渲染结果），不增加注入句柄或 CI 门禁。

### D5：切换、失权、迟到响应与字段生命周期清理

- 预览读取复用现有控制器代数与目标快照（`_userEpoch`、`_selectEpoch`、`selectedContractId`、文件/上传阶段）：发起 `loadBytes` 前捕获目标；返回时若已切换员工/合同、进入新建、替换/清除/放弃草稿、退出登录或失权，丢弃结果并结束；不得显示到新目标/新弹窗。
- 外部关闭统一走成对的 `closeSignal` + `isCurrent`：现有 `EmployeeContractPane`、新增人员表单分别把现有 `EmployeeContractController` / `PersonnelFormController` 作为 `Listenable? closeSignal` 传入，并在打开预览时捕获目标员工/合同或本地文件对象身份与会话状态构造 `bool Function() isCurrent`；在 `selectFile`/`selectContractFile` 替换文件、`clearFile`/`clearContractFile`、`discardDraft`/放弃、`selectContract`/切回资料/进入新建、切换员工、提交成功、失权或会话变化时，既有 controller 状态复位并 `notifyListeners`，弹窗监听通知后先调用 `isCurrent()`：仅当返回 `false` 才关闭自身预览路由并丢弃迟到结果；识别中/成功/失败、上传状态展示、普通字段编辑等通知若 `isCurrent()` 仍为 true 则保持当前预览、不重建视图。`dispose`/`finally` 移除监听。窗格额外用 `_previewOpen` 防叠加，在 `didUpdateWidget` 控制器替换或 `dispose` 时若预览仍打开则仅关闭该窗格打开的预览路由（兜底处理未 notify 的销毁路径），不误关其它弹窗/路由。
- 失权沿用 `_revokeContractContent()` 清空合同内容、草稿与选中项，controller 通知后 `isCurrent()` 因目标/会话失效返回 false，关闭预览并丢弃迟到结果；预览错误与日志不包含 OSS Key/Bucket/存储路径/公开地址。
- 清理现有字段：关闭预览不改变 `_downloadFailure`/`_isDownloading`/`_actionMessage` 等下载状态；草稿预览关闭不改变 `_selectedFile`/`_receipt`/`_attachmentPhase`/草稿输入；仅在窗格销毁或状态复位路径按既有规则清空自身 `_previewOpen`/弹窗局部状态；不新增长期保存预览字节的字段。

### D6：后端与权限不变

- 不修改服务端 `EmployeeContractController`、附件端点、OSS 读取、上传 PDF 校验/20 MiB、`Content-Disposition`/`nosniff`/`no-store` 与 OpenAPI。预览只消费现有受控读取结果，管理员权限、私有 OSS、审计与失败语义保持同一份实现，不产生第二套下载或权限绕过。
- 现有下载测试与合同权限测试作为回归基线保留；本变更只新增/调整前端预览测试，并在既有浏览器验收入口补充真实 Web 预览用例，不新增 CI 门禁。

## Risks / Trade-offs

- **浏览器内嵌 PDF 行为差异**：部分浏览器设置会把 PDF 查看器改为下载或禁用内嵌插件；应用代码不设置 `download`/不点击锚点/不导航新页，使用 iframe/Blob 内嵌，若环境不支持则保持弹窗可关闭。VM widget 测试以 stub 验证字节传递、弹窗与 `isCurrent` 生命周期，真实 Web Blob/iframe 创建、关闭移除与 PDF 插件渲染由 `pandora_actions/test/chrome_ui_acceptance.dart::Browser: 合同附件同页预览显示并释放iframe` 验收覆盖。
- **关闭信号误关门**：直接以整个 controller `notifyListeners` 关闭会在识别成功、加载状态或普通字段变化时误关预览；通过成对 `closeSignal`/`isCurrent` 只在 `isCurrent() == false` 时关闭，普通 notify 保持当前预览；测试覆盖识别/加载/字段普通通知不关闭与目标身份变化才关闭两种情况。
- **20 MiB 内存复制**：已保存读取的字节再构造 `Uint8List`/Blob 会带来短期内存峰值；沿用 20 MiB 上限、关闭即释放、不长期缓存、避免叠加弹窗缓解；草稿字节控制器在提交前本就保留，关闭预览不额外复制保留。
- **资源释放竞态**：弹窗关闭、加载中关闭、切换对象、权限撤销可能并发；以弹窗 `mounted`/Future 收尾与 Web `dispose` 幂等（URL 置空后只撤销一次）保证不重复释放；`_stub` 与条件导入避免非 Web 编译/测试失败。
- **复用既有校验的边界**：共享入口信任已校验的来源（草稿经 `validateFile`/上传成功，已保存经服务端真实 PDF/20 MiB 校验）；若加载函数抛错只在窗内显示错误，不创建 Blob 视图。异常来源的字节不由预览层重复拦截。
- **与下载状态混淆**：若预览复用 `downloadSelected()` 的 `_isDownloading`/`_actionMessage`，会破坏独立下载语义；设计明确使用单独的 `loadSelectedAttachmentForPreview()` 返回值给弹窗，不触碰下载字段。
- **权限撤销竞态**：预览请求返回前管理员失权/切换员工必须按现有代数和 `_revokeContractContent` 丢弃并关闭，否则可能展示旧附件；以控制器代数和窗格关闭时点覆盖。
