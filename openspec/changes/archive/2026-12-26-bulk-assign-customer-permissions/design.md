# Design

## Context

客户详情授权区位于 `pandora_actions/lib/field/features/customer/widgets/customer_user_access_section.dart`：

- 添加授权人员当前调用 `showPeoplePicker(selected: const [], multiple: false)`，只允许单选，随后打开单人 `_AccessDialog`。
- 共享树形人员选择器 `pandora_actions/lib/core/people_lookup/people_lookup_page.dart` 已支持 `multiple: true`、顶部“已选 N 人”与可叉移除的 `InputChip`，并在初始 `initialSelected` 为空时不显示标签；无需修改共享选择器。
- 客户仓储 `CustomerRepository` 已提供 `createCustomerUser`（POST）与 `setCustomerUser`（PUT，`keepRevokeAt=false` 时显式发送 `revokeAt`，含 `null`）。后端 `CustomerUserService` 已定义创建有效重复返回 409、更新缺失/到期返回 404、六项开关整组覆盖、非空 `revokeAt` 不得早于 `created_at`、`null` 长期有效等语义，无需新增后端接口或改动事务。
- 现有单人编辑弹窗（点击已授权行）支持“未触碰缺键保持、清空显式 null、设置具体时刻”三态；授权名单按页加载，不能完整代表所有已授权人员，因此不能据此预判创建或更新。

## Goals / Non-Goals

**Goals:**

- 添加授权人员入口改为复用现有人员选择器多选；选择标签初始为空，只呈现本次选择，不预选/标记已授权人员。
- 多人确认后使用一个统一配置弹窗：一次设置六项权限开关与同一收回时刻，并逐个员工提交同一整组配置。
- 复用现有 POST/PUT 接口完成“无关系新增、已有关系整组覆盖”，通过 POST 409 → PUT 处理并发/已存在竞态。
- 不引入多人原子事务；任何人失败不回滚已成功人员，明确展示成功/失败/未提交结果，并只重试未成功人员。
- 保持单人编辑、单人收回、长期有效与显式清空、失权/切换隔离及既有后端契约不变。

**Non-Goals:**

- 不新增 batch/原子批量接口、不新增后端 DTO/数据库字段、不改 OpenAPI 或生成客户端。
- 不修改共享人员选择器、不预加载或标记已授权人员、不从分页名单推断写路径。
- 不把多人写入实现为整单失败回滚；不自动重试失败人员，不自动在 PUT 404 后重建授权。
- 不改变既有单人编辑的收回时刻三态（缺键保持/清空/设置）和单人收回确认行为。

## Decisions

### 1. 入口与精确 UI 交互

1. 创始人点击人员授权区的“添加授权人员”图标（保留现有 tooltip/key 路径）时，调用现有 `showPeoplePicker`：
   - `selected: const []`、`multiple: true`、标题“选择授权员工”，复用现有共享人员树。
   - 选择页顶部初始显示“已选 0 人”和空标签区；不读取当前授权名单来预选或灰显已授权人员。用户可跨部门/搜索勾选多人，顶部每个人员标签可叉除，取消返回不打开配置弹窗、不改动授权名单；确认返回空集合视为不新增，不打开配置弹窗。
   - 打开选择器前捕获现有 `customer.generation`；返回后仅在 generation、customerId 与 `canManage` 仍一致时打开统一配置弹窗，否则丢弃结果；刷新名单前同样校验，避免同一客户切换账号等迟到结果串入。
2. 统一配置弹窗沿用现有 `AlertDialog(scrollable: true)` 与紧凑 `SwitchListTile`，`showDialog(..., barrierDismissible: false)`：
   - 标题为“批量授权（N 人）”（重试时保持结果区可见）；内容顶部以可叉除 `InputChip` 列出本批当前已选人员，同一区域放 `Icons.person_add_outlined` 继续选人入口；不展示各人现有授权开关。弹窗内部维护本批人员列表并保留 `LookupPerson` 元数据：继续选人调用现有 `showPeoplePicker(selected: 当前本批人员, multiple: true)`，首次从新增入口进入选择器仍传空选择；再次选人取消不改名单，确认后仅更新人员列表及其余待提交集合，保留六项开关与收回时刻，人数/标签/实际提交同步。尚无成功结果时可叉除（仅移出本批，不调用收回接口）或继续添加，移除全部时禁用保存但保留继续选人入口；首次产生成功结果后本批配置与人员名单一并固定，仅重试未成功人员；零成功失败后改名单会清除上次失败结果回到可编辑状态。
   - 只有一组六个开关，顺序与文案保持：联系方式、地址、备注、会员权益、活动参与次数、未中奖次数；初始全部 `false`。
   - 只有一个“收回时刻”，初始“长期有效”；右侧清除图标在非空时显示，点击覆写为长期有效（草稿记为 `null`）。点击时刻字段复用 `showPaperDateTimePicker`，下界使用当前本地时间向上取整到分钟（`earliestRevokeMinute(DateTime.now())`），确保新建行也不会因过去时刻早于服务端 `created_at`；不提供过去时刻的“立即收回”，长期有效通过清空得到。取消选择器不改草稿。每次提交开始、每名员工写入前及 `409` 转 PUT 前都按当前本地时刻重新校验收回时刻不得早于 `earliestRevokeMinute(now)`；已过期则立即停止后续写入并按结果状态反馈：零成功时允许重新选择时刻后重试，已有成功时提示本批收回时刻已过期、保留逐人结果且不再重试。
   - 底部“取消”与“保存”（名单为空时保存禁用），完成后提供“关闭”退出；空白编辑态可用取消/保存离开。提交中禁用开关、时刻编辑、名单调整与保存按钮，并由 `barrierDismissible: false` 与 `PopScope` 禁止遮罩和系统返回离开；非提交中系统返回与当前“关闭/取消”动作一致（结果态返回已成功标记以触发刷新），避免部分成功后系统返回跳过名单刷新。提交中的系统返回被忽略，待本轮请求完成后再呈现结果或自动关闭。
3. 保留点击授权行打开现有单人 `_AccessDialog` 的编辑流、行内“收回”动作、分页加载与错误重试不变。

### 2. 逐人提交顺序与 409/404 衔接

提交不使用新接口，按所选人员当前顺序逐个执行。每轮提交使用当前草稿的同一 `CustomerUserAccess`（六项 bool 整组）与 `DateTime? revokeAt`（统一值；长期有效为 `null`）。首次产生成功结果时，把当时草稿固定为本批配置（含零成功修改草稿后重试成功的那版），后续重试仅使用该固定配置：

1. 先调用 `createCustomerUser(customerId, userId, access, revokeAt: revokeAt)`（POST）。
   - 成功：该员工记为成功；若此前尚无成功人员，将本轮草稿固定为本批配置。
   - `409`：调用 `setCustomerUser(customerId, userId, access, keepRevokeAt: false, revokeAt: revokeAt)`（PUT），显式发送整组六开关与同一 `revokeAt`（含显式 `null`）。PUT 成功记为成功；PUT 404 记为失败（原因“授权状态已变化，重试将重新创建”），不自动再次创建；PUT 其他错误按该员工失败处理。
   - `400`：记为失败并展示既有 `revokeWriteFailureMessage` 的固定文案“收回时间无效”；尚无成功人员时草稿保持可编辑，已有成功人员时配置固定；继续处理下一名员工。
   - `401/403`（由既有 `isAccessDenied` 判定；`isCustomerAccessDenied` 同时识别 `FailureKind.forbidden` 与 `FailureKind.unauthorized`）：立即停止发送后续员工，已成功结果保留、此前失败结果纳入反馈、未发送人员记为未提交；先通过根 `ScaffoldMessenger` 显示一次性 SnackBar 展示本次成功、失败人员及原因与未提交人员名单（只作本次反馈，不含旧客户资料），再调用既有 `handleFailure` 清理授权区，不新增状态系统。
   - 其他失败（含网络失败、5xx）：记为失败，继续下一名员工。网络失败的结果可能已在服务端生效，但重试该员工仍先走 POST：已生效时由 409 转 PUT 覆盖为同一整组配置，因此不会产生重复关系或被误判为冲突失败。
2. 每步请求前后校验仍为打开选择器前捕获的同一 `customer.generation`、原 `customerId` 且 `customer.canManage`；客户已切换、切换账号或本人失权时不再发送后续请求，迟到结果不落地到新客户、不重开弹窗。
3. 不尝试在客户端用名单列表判断走 POST 还是 PUT，也不在失败时回滚已成功员工；服务器逐人事务边界保持不变。

### 3. 结果状态、刷新与仅重试剩余

- 循环期间显示进度（如“正在保存 2/5”），输入控件禁用；循环结束后：
  - 全部成功：关闭弹窗并刷新授权名单（沿用现有 `_refresh`）。
  - 存在失败/未提交：弹窗保留，切换为结果区，逐人列出“成功：姓名”，以及“失败：姓名 — 原因”或“未提交：姓名”。已有成功人员时，本批六个开关和收回时刻固定为首次产生成功结果时使用的草稿版本，成功人员移出待重试集合；尚无任何成功人员时，可修改草稿后重新提交。
  - 结果区提供“重试失败人员（M 人）”与“关闭”。重试只对当前未成功人员执行同一提交算法；已有成功人员时沿用上述首次成功时的固定配置，确保本批全部成功人员配置一致。需要改变配置时关闭并重新选择人员发起下一批。若重试后全部成功则关闭并刷新；若仍有失败则更新结果区。关闭时若已有成功人员也要刷新名单。
- 成功后刷新只针对仍处于原客户页面且 generation/customerId 未变；切换客户、切换账号或失权后不刷新新目标。部分成功/失败结果文本使用真实人员姓名，缺失姓名沿用“未知人员”，不做历史分组或重授予入口。
- `400` 使用既有 `revokeWriteFailureMessage` 的固定文案“收回时间无效”；404/409/网络失败给出对应明确原因。`401/403` 在调用 `handleFailure` 卸载授权区前，通过根 `ScaffoldMessenger` 一次性 SnackBar 展示“本次成功：…；本次失败：姓名 — 原因（如有）；未提交：…”，只展示本次人员姓名与状态，不展示旧客户资料、不新增状态系统、不保留旧权限或重试入口。

### 4. 复用与改动范围

- 修改 `pandora_actions/lib/field/features/customer/widgets/customer_user_access_section.dart`：添加入口改 `multiple: true` 与空初始选择、把单人 `_AccessDialog` 的六开关/时刻控件复用于多人统一配置弹窗（可提取同文件内私有辅助组件或复用私有常量/格式化函数，避免改动公共 API）、增加逐人提交与结果/重试状态、提交前时刻过期校验、结果态系统返回处理；同时修改 `pandora_actions/lib/field/features/customer/customer_route_pages.dart`，让 `isCustomerAccessDenied` 将 `unauthorized`（401）与 `forbidden`（403）一并纳入中止与失权清理。
- 复用 `CustomerRepository` 现有方法、`AppFailure` 状态码判定、`CustomerDetailController.generation/isAccessDenied/handleFailure`、`showPaperDateTimePicker`、`showPeoplePicker`、`revokeWriteFailureMessage`、`earliestRevokeMinute` 与根 `ScaffoldMessenger`，不新增仓储方法、不修改后端或共享选择器；批量弹窗可选注入时钟仅用于测试确定性过期场景，默认仍使用系统时间。
- 既有单人 `_AccessDialog` 行为保持不变；若共享配置组件与单人弹窗共用六项开关/时刻构建，确保单人“未触碰收回时刻 → `keepRevokeAt=true`”与批量“统一时刻显式覆盖（含 null）”两条提交路径互不混用。

### 5. 备选方案

- 先读取完整授权名单再决定每人 POST/PUT：名单分页且可能过期，且与“初始空、不预标记”冲突；仍无法消除并发竞态，拒绝。
- 先 PUT 再在 404 时 POST：会让原本无关系者先产生一次 404，并可能把已收回授权在用户不知情时重建；与既有“更新缺失不恢复”语义相反，拒绝。
- 新增后端 batch 或前端本地事务队列统一回滚：需要新接口、跨员工大事务，且失败时无法区分每人已提交结果，超出范围，拒绝。
- 失败后整批从头重发：会重复覆盖已成功人员并掩盖部分成功事实，拒绝。

## Risks / Trade-offs

- **部分成功不可回滚**：多名员工依次写入时后续失败无法撤销前者；这是不新增原子接口的显式取舍，通过逐人结果列表、已成功不重发与仅重试失败人员让状态可理解、可收敛。
- **网络结果不确定**：请求超时后服务端可能已提交；重试的 POST → 409 → PUT 路径是幂等的整组覆盖，不会新增重复关系，但会刷新 `updated_at`；保持与服务端现有语义一致。
- **客户端时钟偏差**：批量时刻下界取本地当前分钟向上取整，每次写入前重新校验，过期即停止写入（零成功可重选，已有成功则固定配置并提示关闭后重新发起）；若仍被服务端以 400（早于 `created_at`）拒绝，按该员工失败；尚无成功人员时可调整草稿后重试全部未成功人员，已有成功人员时本批配置固定，需关闭后重新发起下一批。
- **切换/失权中途**：旧请求可能仍在服务端完成，但客户端按 generation/客户隔离丢弃迟到响应且停止发后续请求；403 的一次性 SnackBar 仅作本次操作反馈，不保留旧权限或重试入口。
- **单人/批量语义差异**：单人编辑未动收回时刻仍缺键保持；批量统一配置总是显式覆盖为同一时刻（含 `null` 长期有效），需在测试中分别锁定，防止重构互相污染。
