# Proposal

## Why

管理员在员工右栏查看劳动合同时，附件名称目前只是文本，查看附件只能点击下载按钮触发浏览器保存，无法在原页快速阅读。需要在不新增路由、不暴露 OSS 地址、不绕过管理员权限与私有受控下载的前提下，让已保存合同附件和已上传但尚未提交的草稿附件都能同页弹窗预览，同时保持下载作为独立动作。

## What Changes

- 在 `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart` 提供共享预览入口：`showEmployeeContractAttachmentPreview(context, attachmentName, {bytes, loadBytes, closeSignal, isCurrent})`。它只接收附件名称和已解析的本地 PDF 字节/延迟加载函数，并以成对的 `Listenable? closeSignal` + `bool Function()? isCurrent` 供调用方现有 `ChangeNotifier`（合同/表单控制器）判断目标是否仍为同一附件：每次通知仅在 `isCurrent() == false` 时关闭，普通识别/加载/字段变动通知保持预览；不要求或构造 `userId`/`contractId`，现有合同窗格与上传成功草稿共用同一弹窗、PDF 内嵌显示与关闭释放逻辑。
- **已保存合同**：附件名称变为可点击入口，点击在同一页面打开可关闭的 PDF 预览弹窗；数据仍经现有管理员专属私有 OSS 受控附件接口读取，沿用既有 PDF/20 MiB 约束、权限与安全响应头，不跳转新页、不调用锚点下载、不暴露对象 Key、Bucket 或公开/签名地址。
- **未提交草稿**：附件上传成功后即可点击预览，直接使用本地 `ContractFilePick`/当前选中文件的内存字节与文件名，不请求合同附件接口、不需要员工 `userId`；替换/清除文件、放弃草稿、切换员工或会话变化时通过现有控制器 `closeSignal` + 捕获目标身份的 `isCurrent` 判断关闭并释放预览状态（普通识别/加载/字段变动通知保持预览），提交成功后自然切换为已保存合同的受控读取路径。
- 预览弹窗复用现有 Flutter 对话框与主题/纸感组件，不新增 PDF 渲染依赖，也不在预览层重复做 PDF/20 MiB 校验；Web 端在 `employee_contract_attachment_preview_web.dart` 用最小 Blob + `iframe` 封装显示，非 Web 用同目录 `employee_contract_attachment_preview_stub.dart`，条件导入沿用现有 `if (dart.library.html)` 约定。
- 下载继续使用原独立按钮与原有浏览器保存方式；预览不触发下载，下载不打开预览，两者状态与失败互不替代。服务端接口、权限矩阵和 OpenAPI 契约不变。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--admin-personnel`: 新增劳动合同附件同页弹窗预览要求，覆盖已保存合同受控读取、上传成功后的未提交草稿本地预览、共享预览入口不绑定用户标识、关闭与资源释放，以及下载保持独立。

## Impact

- 前端：人员页合同窗格、合同控制器受控预览读取方法、共享预览入口 `pandora_actions/lib/admin/features/personnel/widgets/employee_contract_attachment_preview.dart` 及其同目录 Web/stub 条件实现；现有下载入口保持。
- 消费计划对齐：`prefill-existing-employee-contracts` 与 `require-contract-on-employee-create` 的上传成功草稿/合同窗格统一调用上述入口，传入现有控制器为 `closeSignal`，并在打开时捕获目标员工/合同或本地文件对象身份与会话状态作为 `isCurrent` 回调；普通识别/加载/字段变动通知因 `isCurrent() == true` 保持预览，仅目标身份变化、清除/替换/放弃、失权、关闭所属表单或提交成功使 `isCurrent() == false` 时关闭旧预览；`add-contract-recognition-and-salary` 不实现预览 UI，其合同窗格/表单接线沿用同一入口与 `closeSignal`/`isCurrent` 约定。
- 后端/存储：不新增接口或字段，不修改管理员权限、私有 OSS 受控下载、PDF 解析与 20 MiB 上传约束；复用既有 `GET /api/users/{userId}/employee-contracts/{contractId}/attachment` 读取路径。
- 测试：新增/更新合同控制器、窗格与共享预览入口测试，覆盖保存后受控预览、草稿本地预览、权限/失败、关闭释放、迟到响应与下载独立性；VM 测试断言字节传入显示组件与弹窗生命周期，真实 Web Blob/iframe/PDF 渲染映射到既有浏览器验收入口；不新增 SPEC 检查器或 CI 门禁。
