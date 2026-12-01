# 实现审查

## 审查记录

- PR：#111，`add-employee-contract-b-web`。
- 本轮实现提交：`339ec41f1f9f46713d3919747b664db9eb9c1c8d`。
- 依据：分配的全部增量 SPEC、proposal、design D1–D5、tasks、test-plan，以及人员页、合同控制器/窗格、API 适配、文件选择下载和测试正文。已核对合入 #110 后的实际页面入口。
- 本轮修改审查记录并删除已解决的旧 Q；未修改实现、SPEC 或任务勾选。

## 结论

VERDICT: REQUEST_CHANGES

已接入 #110 双栏工作区，合同在右栏切换；草稿离开已有保存/放弃/取消，过期凭据可提示重传，提醒失败已有独立重试入口，分页可查询第 100 人之后的员工，普通创建/停用成功会重查对应提醒，合同请求失权会清除提醒。以下路径仍需按现有 SPEC 完成。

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
