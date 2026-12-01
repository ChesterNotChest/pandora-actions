# 实现二审

## 审查记录

- PR：#111，`add-employee-contract-b-web`。
- 首审实现：`4eca89717139eff7651bf8d5f3787ba89ed7bd0d`；本次修正：`8e74c119fd3234ca6d2f937f76c839d27c442263`；同步 `dev@67f949f5` 后为 `2548953a`。
- 核对本 change 全部四项 Requirement、九个 Scenario、proposal、design D1–D5、tasks、test-plan，以及生产入口、状态控制、仓储适配、平台文件操作及业务测试；接口对照 A 的实际 DTO、附件端点和批准契约。
- 本轮仅处理与 dev 的 QUESTIONS 合并冲突、更新审查记录，没有修改实现、SPEC、任务勾选或测试。

## 结论

VERDICT: REQUEST_CHANGES

本次修正已解决多项首审问题，以下七项仍需按分配的 SPEC 完成。右栏使用 #110 的既有扩展接口；合同接口和生成客户端由 #108 提供。不另建人员页面、合同弹窗或另一套响应。

## 首审修正核对

- 无界高度已改为有限高度，原布局异常已修复；右栏接入见意见 1。
- 默认 Web PDF 选择器已接线；multipart 已携带真实文件名和 PDF 类型。
- 状态解析已使用 A 的 `PENDING`；停用已消费 `contractId/disabledAt`，随后加载该合同详情。
- 下载已复用认证请求边界读取 PDF 字节，并按服务端规范名交给浏览器保存。
- 创建及停用成功后复位忙碌状态；历史选择加入独立代数，加载期间禁用停用和下载。
- 主合同读取、创建、停用和下载的失权分支已清理合同状态；上传和提醒的遗漏见意见 7。
- 提交按钮已使用 `canSubmit`；提醒已接到人员行。过期恢复和提醒问题见意见 3–6。
- 合同详情读取失败已有独立错误展示，任务勾选也已回退。

## 审查意见

### 1. [P1] 合同仍挂在旧员工详情弹窗，未接入规定的双栏工作区

定位：[弹窗及合同构造](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/widgets/personnel_detail_dialog.dart#L364)。

生产入口仍为 `AlertDialog`，用宽 720、高 560 的弹窗展示合同。有限高度解决了布局异常，但没有实现左表常驻、右栏原位切换。依照 [劳动合同在员工右栏原位管理](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L5)、proposal 依赖说明及 design D1/D2，接入 #110 的 `contractsPaneBuilder` 和选中员工生命周期，保留搜索、筛选、排序、滚动和离开保护，清退合同对旧详情弹窗的依赖。

### 2. [P2] 草稿离开缺少保存选项，取消前已切走新建模式

定位：[返回资料先改变模式](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L147)、[离开确认](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/widgets/personnel_detail_dialog.dart#L147)。

按钮先执行 `backToDetail()` 再确认离开，取消时新建模式已变成列表；确认仅有放弃/取消，缺少保存；放弃只 `clearFile()`，编号、日期等草稿仍保留。依照 design D2“有新建草稿切人/返回前沿用人员改版的保存/放弃/取消确认”，复用 #110 的离开机制：先决策再切换，取消保留原表单，保存成功才离开，放弃清理该员工完整草稿及附件状态。

### 3. [P2] 凭据过期后缺少可达的提示与重传流程

定位：[提交门槛](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L174)、[submit 内的过期分支](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L451)、[附件状态及重传按钮](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L453)。

过期后 `canSubmit=false`，界面仍显示“上传成功”；重传只在 failed 时出现，而切入 failed 的过期代码位于已被禁用按钮阻断的 `submit()`。后端先于本地时钟判定过期时，错误分支也保留 uploaded 和旧 receipt。依照 [并发冲突和凭据过期](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L29)及 design D3，明确提示过期，提供保留原文件和其他输入的重传；服务端过期拒绝进入相同流程，不继续使用旧 receipt。

### 4. [P2] 提醒只取累计人员前 100 名，后续分页漏查

定位：[累计人员请求](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L198)、[截断前 100 个 id](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1044)。

页面传根人员和全部已加载人员，再 `take(batchSize)`。累计超过 100 名后，新页员工不进入请求，批次 key 还可能不变而跳过查询。依照 [批量提醒失败与分页更新](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L45)及 design D4，后续分页仅请求新一批去重 id，每批最多 100；按人员 id 保留已加载行所需结果，条件/会话变化时丢弃旧代数。

### 5. [P2] 提醒请求失败没有界面提示和重试入口

定位：[仅重绘的提醒监听](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L183)、[仅记录错误的请求分支](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L990)。

controller 提供 failure、errorMessage 和 retry，生产人员页却只读取 `reminderFor`，没有失败及重试控件。首次网络失败时，所有员工都呈现为没有到期提示。依照 [批量提醒失败与分页更新](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L45)及 design D4，独立显示“合同到期信息暂不可用”和重试，人员表保持可用，并在实际人员页验证这一入口。

### 6. [P2] 创建/停用后未可靠重查提醒，缓存也没有业务日刷新

定位：[先刷新再失效](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/widgets/personnel_detail_dialog.dart#L392)、[页面回调](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L351)、[失效实现](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1035)。

成功回调先刷新人员，再移除提醒、清 batchKey，随后没有查询。已返回的新提醒会被删除；在途旧请求又因未改变代数而能回写。同 key 成功后还会永久跳过，响应 `asOfDate` 没有参与缓存刷新，跨业务日可一直显示旧天数。依照 [到期边界与停用刷新](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L37)及 design D3/D4，写成功时作废旧批次并重新查询；按服务器业务日处理缓存有效性，不在客户端自行重算天数。

### 7. [P2] 上传和提醒失权时仍保留旧合同及到期信息

定位：[上传错误分支](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L837)、[提醒错误分支](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1012)。

上传 FORBIDDEN 只标附件失败，已加载合同和草稿仍在；提醒 FORBIDDEN 只存 failure，旧提醒仍展示。主合同 controller 的清理也未联动独立提醒 controller。依照 design D4“失权立即清合同内容和到期数据，保留人员基础页”和 [下载按所选历史合同](https://github.com/ChesterNotChest/pandora-actions/blob/8e74c119fd3234ca6d2f937f76c839d27c442263/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md#L41)，统一收束各合同请求的失权响应，清两类状态并作废在途响应；普通网络失败仍保持可重试。

## 验证与任务记录

- `flutter test --no-pub test/admin/personnel test/api_admin/personnel`：220 项通过。
- `flutter build web -t lib/main_admin.dart --no-pub --no-wasm-dry-run --no-web-resources-cdn --no-tree-shake-icons`：构建成功。
- 上述修正补入既有人员页、窗格、控制器及适配测试的业务输入，不新增 SPEC 检查器。
- tasks 仅勾选 2.1、3.3，其余保持待办。按原分工完成右栏、真实 A 客户端对接和 4.2 端到端验收，再核对勾选及 test-plan。

## QUESTIONS

本分支自己的两个旧问题已删除、计数归零；根 QUESTIONS 的客户 APP 一项继承自 dev，已由 #106/#109 解决。右栏接入、文件选择和合同对接都有既定 SPEC，无需另立产品决策。清退已完成问题时删除正文并同步计数，保留现有文件格式。
