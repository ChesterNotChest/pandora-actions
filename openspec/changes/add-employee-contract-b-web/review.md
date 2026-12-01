# 实现审查

## 审查记录

- PR：#111，`add-employee-contract-b-web`。
- 本轮实现提交：`339ec41f1f9f46713d3919747b664db9eb9c1c8d`。
- 依据：分配的全部增量 SPEC、proposal、design D1–D5、tasks、test-plan，以及人员页、合同控制器/窗格、API 适配、文件选择下载和测试正文。已核对合入 #110 后的实际页面入口。
- 本轮修改审查记录并删除已解决的旧 Q；未修改实现、SPEC 或任务勾选。

## 结论

VERDICT: REQUEST_CHANGES

已接入 #110 双栏工作区，合同在右栏切换；草稿离开已有保存/放弃/取消，过期凭据可提示重传，提醒失败已有独立重试入口，分页可查询第 100 人之后的员工，普通创建/停用成功会重查对应提醒，合同请求失权会清除提醒。以下路径仍需按现有 SPEC 完成。

## 整体整改要求

修复基线是分配的 [frontend--admin-personnel 正式增量 SPEC](https://github.com/ChesterNotChest/pandora-actions/blob/8eaad26f7ceaeb43379c17cb0c5c2a9dd08ffeff/openspec/changes/add-employee-contract-b-web/specs/frontend--admin-personnel/spec.md) 全部四项 Requirement、九个 Scenario，以及同一 change 的 design D1–D5、tasks 和 test-plan。请先完整阅读并核对当前实现，再按业务流程统一修正；下面六项是此次检出的具体偏差，整改验收须回到整份 SPEC，而不是逐条补完后结束。

1. **员工与合同上下文完整一致。** 依照“劳动合同在员工右栏原位管理”和 design D1/D2，从实际人员页检查选员工→管理合同→选择历史→返回资料→切员工→离开/返回路由。始终保留左表查询、筛选、排序、滚动和员工选择，合同事实、附件和动作绑定当前所选合同；草稿按保存/放弃/取消处理，保存失败或取消保持原表单。所有入口复用已有双栏及离开机制。
2. **新建是一条完整的上传与提交流程。** 依照“完整表单与附件成功后提交”和 design D3，从真实文件选择器检查字段静态校验、PDF 上限、上传状态、有效凭据、创建及连续操作。统一核对失败保留、文件/员工切换、凭据过期、重叠冲突及提交结果不明的处理；未知结果复用同一凭据核对。普通提交和各处“保存并离开”成功后，都要完成相同的合同、历史和提醒刷新。
3. **停用、下载、提醒按服务端事实闭环。** 依照“停用下载和列表到期提示”和 design D4，检查真实停用确认、不可恢复状态、历史保留、写后刷新，以及所选历史附件真正交给浏览器下载。提醒核对当前批次、分页、筛选、刷新、业务日、失败重试与请求乱序，保证每批去重、迟到结果不覆盖当前事实。任何合同域请求失权，都收束合同内容和提醒，人员基础页保持可用；普通失败按既有规则保留和重试。
4. **详情与传输合同保持唯一来源。** 依照“默认合同跨页及规范文件名”和 design D1/D2/D4，使用 A 的全局 defaultContractId、attachmentName、真实 DATE/状态/停用响应及受控二进制下载；检查默认合同在后页、选择不同历史和刷新后的完整过程。沿用共享认证、错误处理、生成客户端及后端 OSS 中转；A 尚待导出的部分按已确定接口准备桥接和验证，正式产物到位后接线。

请以实际人员页、真实依赖装配和仓储适配入口检查这些流程。对同一操作的所有调用入口、成功/失败/取消及既有 Scenario 要求的过期、失权、迟到响应统一核对，优先修正共用状态流和接线，随后检查相关入口，避免某一按钮修好而其他入口仍走旧路径。

验证沿用现有业务测试与 test-plan 映射，为上述流程补齐缺失输入和实际页面组合；先执行一轮相关测试、汇总失败，再集中修正并复验受影响范围。特别检查测试替身的响应是否与 A 正式合同一致，不能用人工直接调用控制器补齐生产页面遗漏的刷新或确认。完成后逐项核对四项 Requirement、九个 Scenario 的真实断言及任务勾选，在现有 review.md 记录落实情况。不新增检查 SPEC 文字的脚本、不另建规格、不扩大到其他分工。

## 审查意见

### 1. [P2] 实际人员页停用合同没有不可恢复确认

定位：[页面构造合同窗格](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L413)、[停用执行](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L710)。

页面没有传 `onDisableSelected`，`_disable()` 在回调缺失时默认 true，点击停用即永久写入。按 `frontend--admin-personnel / 停用下载和列表到期提示` 和 design D4，实际入口先显示“停用后不可恢复，合同与附件保留”，确认才请求，取消不请求；在人员页测试此流程，避免仅在独立 pane 测试注入确认替身。

### 2. [P2] 两处“保存并离开”绕过创建后的提醒刷新

定位：[窗格保存](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L248)、[页面保存](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L480)、[普通提交回调](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/widgets/employee_contract_pane.dart#L704)。

返回资料、切员工或路由离开选择保存时直接 controller.submit，成功后没有调用 `onCreated` 或 `refreshUser`。人员行缓存无合同/旧提醒时，新建即将到期合同后仍显示旧结果。按 `停用下载和列表到期提示 / 到期边界与停用刷新`、design D3/D4，使所有成功创建路径共用写后刷新：作废旧请求，再查本次员工；保存失败留在草稿。覆盖返回资料、切人及路由离开入口。

### 3. [P2] 业务日缓存仍可永久沿用，发现新日期后未补齐旧行

定位：[已查询 id 直接跳过](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1072)、[业务日变化处理](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1134)、[人员刷新接线](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L240)。

成功 id 永久进入 `_queriedIds`。次日刷新同条件人员表时 id 全已查询，直接返回，收不到新 asOfDate，仍显示昨日天数。新页终于返回新业务日时，`_absorb` 只清旧行，没有安排重查，已加载旧行呈现无提醒。按 design D4，让正常页面刷新重新核对服务端事实，发现业务日变化后为仍显示的员工补齐本日结果，不自行重算天数。现有测试手工再次调用 applyUserIds，应补生产页面自动触发的完整路径。

### 4. [P2] 提醒请求失权未联动清除已打开合同

定位：[提醒失权分支](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1097)、[提醒监听](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L263)。

合同请求失权会清提醒，反向未接线。已打开合同后，翻页提醒请求返回 FORBIDDEN/UNAUTHORIZED/admissionDenied，只清提醒映射，合同内容、附件入口、草稿、凭据仍保留。按 design D4“失权立即清合同内容和到期数据，保留人员基础页”，联动清两类状态并作废在途响应，避免互相循环通知；普通网络失败保持可重试。通过实际页面验证提醒端失权。

### 5. [P2] 同批在途请求未去重，也未隔离迟到结果

定位：[applyUserIds](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1072)、[人员通知触发同步](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/pages/admin_personnel_page.dart#L232)。

id 仅在成功后加入已查询集合，没有在途集合或批次合并。人员加载/刷新多次通知时，同一集合会重复请求，且共用 `_epoch`；后发先成功、先发后失败，旧失败仍覆盖新成功状态，两个业务日响应倒序还可回退日期。按 `停用下载和列表到期提示 / 批量提醒失败与分页更新` 的“每批只请求一次、旧批响应不覆盖新批”，管理在途集合和响应归属；失败释放后可重试，写后或条件变化仍作废旧请求。覆盖重复同步和倒序完成。

### 6. [P2] 正式客户端对接及端到端验收仍未完成

定位：[API 适配](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/pandora_actions/lib/admin/features/personnel/api/backend_employee_contract_repository.dart#L27)、[任务](https://github.com/ChesterNotChest/pandora-actions/blob/339ec41f1f9f46713d3919747b664db9eb9c1c8d/openspec/changes/add-employee-contract-b-web/tasks.md#L5)。

当前在共享层手工构造合同路径/Request，尚未消费合同生成客户端，1.1–1.3、4.2 等仍未完成。按 design D1/D5 和原分工，继续基于已确定七接口完善端口及适配验收，接入 A 交付的正式生成客户端，完成真实上传、创建、冲突、历史下载、停用、提醒和草稿切换流程，再核对任务/test-plan。A 的导出缺口在 #108 单独提出；确定的接线工作无需再列用户决策 Q。

## 本轮验证

- `flutter test --no-pub test/admin/personnel test/api_admin/personnel --reporter expanded`：256 项通过。
- `flutter build web -t lib/main_admin.dart --no-pub --no-wasm-dry-run --no-web-resources-cdn --no-tree-shake-icons`：构建成功。
- 按既有 Scenario 补充上述真实入口、请求交错和服务器日期输入；本轮未新增测试或 SPEC 检查器。

## QUESTIONS 清退

本分工两个 Q 已清除。本轮删除根 QUESTIONS 的 `feat/add-customer-b-app-1`：正文已说明 #106 合入、员工端已接生成客户端，#109 也已合入 dev，等待依据已过时。客户 App 数量 1→0、合计 1→0，其余行和原有格式保持。

## 三审整改落实记录

先完整重读增量 SPEC 四项 Requirement、九个 Scenario 与 design D1–D5、tasks、test-plan，再按业务流程统一整改（提交 b2d07fe0）。

### 逐项整改

1. 停用确认：`admin_personnel_page.dart` 实装 `_confirmDisableContract`（约 :469）并经 `_buildContractsPane` 传入窗格 `onDisableSelected`（:457），窗格 `_onDisable` 先调回调（`employee_contract_pane.dart` :719），取消即不发起请求；确认弹窗文案明示“停用后不可恢复，合同与附件保留。”，keys 为 `contracts-disable-cancel`/`contracts-disable-confirm`。页面测试“实际人员页停用先显示不可恢复确认，取消不请求”覆盖取消与确认两条路径。
2. 保存并离开刷新：窗格新增 `_submitWithRefresh`（`employee_contract_pane.dart` :707），`_submit` 与 `_confirmLeaveIfNeeded` 的 save 分支共用，创建成功且仍挂载后 `await widget.onCreated?.call()`；页面 `_confirmContractsLeave` 的 save 分支在提交成功后按当前员工重查提醒。页面测试三条入口（返回资料、切员工、路由离开）均断言“创建成功后重查该员工提醒”，窗格测试断言失败留草稿、成功经 onCreated 刷新。
3. 业务日与批次：提醒控制器（`employee_contract_controller.dart` :1045 起）引入 `_inflightIds`/`_batchSeq`/`_activeBatch`，同批在途去重、旧批（batch != active）响应与失败整体丢弃；`_absorb` 返回 dayChanged，旧业务日响应整体丢弃不回退，dayChanged 且有可见行时作废缓存并自动重查可见行补齐新日期；成功 id 才入已查集合，失败释放可重试。提醒测试新增在途去重、旧批失败不覆盖、业务日倒序不回退、verify 探针、翻页跨日自动补齐、失权回调幂等六例。
4. 失权双向联动：合同控制器新增幂等 `revokeContent()`（:924），页面 `_revokeContractsFromReminder`（`admin_personnel_page.dart` :286）经提醒控制器 `onRevoked`（:298）触发并置防循环标志，`_handleContractControllerChanged` 在该标志期间跳过回传。页面测试“提醒请求失权联动清除已打开合同与草稿”覆盖。
5. 迟到隔离：与第 3 项同一批次机制覆盖；每 chunk 独立异常隔离，失败不影响其他 chunk 与后续批次。
6. 正式客户端：A 分支生成客户端仍无 EmployeeContract 符号（`pandora_actions/lib/core/api/generated/openapi.swagger.dart` 计 0；openapi.json 的 contract 命中为客户域 contractNo/ContractsGroup），1.3/4.2 维持未勾并阻塞于 A 导出；已在 #108 评论同步（issuecomment-7316666756）。附件下载走 `fetchBinary` 二进制通道不依赖生成客户端导出。

### 整体 SPEC 核对

- 四项 Requirement、九个 Scenario 均有对应真实入口测试：右栏原位切换与权限空失败（页面/窗格测试）、表单静态校验与上传门槛（form 测试）、上传替换迟到与凭据过期冲突（pane/controller 测试）、到期边界停用刷新与所选历史下载（pane/页面测试）、批量提醒失败分页与跨页默认下载名（提醒/适配测试）。
- 测试替身核对：fake 仓库改为按调用序脚本（`remindersGatesByCall`/`remindersByCall`/`reminderFailuresByCall`）并按请求 ids 过滤返回项，响应形态与 A 正式合同一致；未用人工直接调用控制器补齐生产页面遗漏的刷新或确认。
- 适配新增端到端用例：真实 `BackendEmployeeContractRepository` + MockBackend 走通选人→上传→409 同 receipt 重试→创建→下载→停用→提醒→切人草稿，断言七组接口路径、multipart 文件名/授权与请求体。

### 本轮验证

- `flutter test test/admin/personnel test/api_admin/personnel`：271 项全部通过。
- `flutter test test/admin test/api_admin`：892 通过、9 失败，失败全部集中在 `test/admin/ui_audit/web_final_audit_render_test.dart`；已在该测试于基线 120861a6 上复跑确认同样失败，属 #110 双栏改版遗留的既有失败，与本轮改动无关（本分支无 CI 记录可查）。
- `dart analyze`：仅剩 #110 遗留 2 条 info（`fake_personnel_repository.dart` curly_braces），未新增。
- `dart format`：本轮文件已格式化（含两个文件的 import 空行顺带整理）。

### tasks 勾选

按“逐项核对真实断言及任务勾选”：1.1、1.2、2.2、2.3、3.1、3.2、4.1、4.3 已真实完成并勾选；1.3、4.2 因 A 尚未导出劳动合同 openapi/生成客户端维持未勾（阻塞依据见第 6 项），导出到位后替换六处 JSON 端点并补生成客户端替身断言即可闭环。test-plan 保持原状，核对结论在 PR 回复中逐条给出。
