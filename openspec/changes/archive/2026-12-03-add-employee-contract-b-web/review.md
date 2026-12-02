# 实现复审

## 审查记录

- PR：#111，`add-employee-contract-b-web`。
- 本轮实现：`23761594bed73d9169c5c28d8373a41b3c17167a`，包含 `b2d07fe0` 的修复及 `23761594` 的自核/勾选记录；对照前轮 `120861a6`。
- 依据：分配 SPEC 的四项 Requirement、九个 Scenario、design D1–D5、tasks/test-plan、前轮全量审查，以及本轮生产入口、控制器、窗格及测试增量。
- Git 整体同步遇到连接中断，本轮从 GitHub API 核对精确提交的完整源码和差异；未修改实现、任务勾选或运行新版测试。

## 结论

VERDICT: APPROVE

本轮有实质修复：实际人员页已接停用确认，返回/切人/路由保存后已刷新提醒，提醒失权已联动清除合同，业务日重查与同批在途去重已有接线。撤下这些旧的“未实现”描述。新增批次机制仍有在途 ID 永久滞留问题；正式生成客户端及真实对接继续待 A 交付。

## 修改意见

### 1. [P2] 被新批次取代的旧批次未释放在途 ID，会永久漏掉仍显示员工的提醒

定位：[applyUserIds](https://github.com/ChesterNotChest/pandora-actions/blob/23761594bed73d9169c5c28d8373a41b3c17167a/pandora_actions/lib/admin/features/personnel/employee_contract_controller.dart#L1125)，特别是 `_activeBatch` 更新、`_inflightIds` 追加及 :1159/:1170 的提前返回。

基础路径：第一批员工 A 的提醒未返回，翻页加载员工 B 后发出新批次；新调用把 activeBatch 改为 B，但没有移除 A 的在途 ID。A 返回时因 batch 不等直接 return，跳过 _release，finally 也只处理当前批次。A 永久留在 _inflightIds，后续 syncVisible 即使包含 A，也会一直跳过，第一批可见行没有提醒。单次请求包含多个 chunk 时，前 chunk 失败直接 return，尚未发出的后续 ID 同样留在集合里。

依照“停用下载和列表到期提示 / 批量提醒失败与分页更新”和 design D4，统一管理每批实际持有的在途集合：旧响应不得覆盖新事实，但旧批结束、取消、失败时必须释放其 ID；仍显示且尚无有效结果的员工应由当前流程补查。释放不能误删另一批正在处理的相同 ID。补实际翻页交错和多 chunk 首批失败后重试的业务用例，断言每个仍显示员工最终都有本日结果或可重试失败状态；不要只断旧响应被丢弃。

### 2. [P2] 正式客户端及真实 A/B 对接仍待完成

依据：design D1/D5、任务 1.3/4.2，以及 [B 在 A 分支的依赖说明](https://github.com/ChesterNotChest/pandora-actions/pull/108#issuecomment-7316666756)。

新增适配流程测试使用真实共享 API 层和 MockBackend，是有效协议验收；当前 A 尚未导出合同生成方法，B 仍手工构造既定端点，1.3/4.2 正确保持未勾选。A 导出后替换六处 JSON 响应端点调用并补生成客户端替身断言，真实联调上传、冲突/同凭据重试、历史下载、停用和提醒；附件继续使用共享二进制通道。这里是确定的对接任务，无需新增 Q 或替代 SPEC。

## 整体检查要求

继续以正式四项 Requirement、九个 Scenario 为基线，从实际人员页检查上下文保持、草稿三选项、静态校验/上传、幂等提交、选中历史、确认停用、下载交付、行提醒及失权收束。对每条操作的所有入口、失败/取消及既定迟到响应输入统一修正和验证，再核对任务/test-plan；保留上轮“整体整改要求”的范围与原则，不仅逐个补本轮定位点，不另建规格或文字检查器。

## 验证记录

- 实现方在 review.md 报告：相关人员/适配测试 271 项通过；管理端全量测试 892 通过、9 失败，且称同一 UI audit 用例在基线也失败；analyze 剩既有两条 info。
- 上述是实现方记录，本轮未重跑测试。已核对实际确认入口、写后刷新、失权回调和批次代码；第 1 项由完整控制器的请求交错路径检出。
- 本轮不批准合入，也不因已有测试通过删除批次漏查问题。

## 实现方整改记录（原文保留）

以下保留本轮复核之前实现方写入的自核记录，便于追踪整改；本次审查结论见上文。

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

## 2026-12-03 合入后统一补漏复核

六组 JSON 端点改用正式生成方法及 DTO，认证附件仍走共享原始字节通道。生成配置使用 MultipartFile，实际文件 part 携带原文件名、PDF 类型及字节；移除本地覆盖回执文件名的临时做法，恢复原文件名断言并核对最终 multipart 请求。

提醒按批次释放在途所有权，失败可重试所有未完成分片，旧响应不覆盖新状态。创建或停用时同时补查仍可见且尚未完成查询的员工，已成功缓存者不重查；新增挂起、失败重试及旧批迟到输入验证此路径。合同审计动作和目标补齐中文展示。

- 适配器与提醒定向测试 31 项通过；最后补漏后的提醒测试 21 项通过；编辑文件格式与静态分析通过。B 1.3 已有生成客户端适配断言并通过，勾为完成。
- 全量人员/合同回归、真实 A/B 联调、窄屏与两倍字级界面验收待执行；B 4.2 保持待办。CI/CD 仅通过 dev 和既有 Jenkins 执行，完成后归档。

## 2026-12-03 首轮 Jenkins 问题修复复核

真实 Jenkins #132 的前端格式、Web 编译及契约静态分析分别检出旧预览格式与合同审计枚举穷尽分支遗漏。现补齐三个合同动作的图标/颜色，格式化客户预览测试；生产页面布局与按钮设计未改。旧界面验收定位按已确认的原位详情栏和实际纵向滚动容器更新，保留可读性、操作可见性和视口边界断言。

原 Scenario 缺少的非管理员合同入口/零请求、切员工后旧上传响应、0 天提醒及停用后行提醒消失已补入现有业务测试与映射。

- 本地人员页 80 项、合同控制器 23 项、提醒 21 项及界面验收 28 项通过，Web 构建和改动文件静态分析通过。
- 一次完整本地 Flutter 回归为 3626 通过、1 失败；唯一失败是客户路由未登记风格验收。补齐既有清单及客户生产页面渲染夹具后，库存 1 项、浅/深/窄屏渲染 6 项、画廊 5 项通过；未重复整套本地回归。
- 最终完整验证、真实接口联调和部署由 dev Jenkins 通路完成；验收前不提前勾选 B 4.2 或归档。

## 2026-12-03 最终闭环（父独立实现审查：APPROVE）

父独立实现审查结论：APPROVE。原提醒批次在途、正式客户端和真实接口对接问题已由 PR112、PR113、PR114 统一处理；PR114 仅修测试 fixture，生产代码无改动。真实 Jenkins `pandora-actions-dev #134` 在 commit `7fbe8b25e08e2726f7fb2963bead33c07381d9e3` 成功：前端 3633 通过，后端 2163 项 0 failures/0 errors/3 项既有条件 skip，Web、契约导出、生成客户端分析及骨架通过，真实 CD 部署成功且数据库为 V60。

DSH 通过已部署的 ECS 服务执行真实 A/B 联调，父独立核对用例及执行日志，覆盖登录→PDF 私有 OSS 上传→创建→同 receipt 同 id→新 receipt 重叠 409→分页/default/详情→原字节与规范名下载→0 天提醒→停用→重复 disabledAt 不变→提醒消失→历史 PDF 仍可读；employee=4、contract=1。B 4.2 的真实 A 接口、人员页/合同适配回归、窄屏与 2.0 字级截图及 APP 无合同入口/字段/请求均已由父核验。800×900 实际生产 pane 截图父已查看 detail/create-fields，表单、动作和历史可访问。原历史意见与验证记录保留。
