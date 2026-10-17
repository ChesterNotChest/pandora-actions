# Coverage — frontend--admin-personnel

> 同步 dev 后的状态（2026-10-17）：目标、日志契约与生成客户端已随上游入库。下文 owner 阶段的“空契约／无生成客户端”描述是实施期历史，不能代表当前仓库；页面 API 绑定、真实联调及已登录最终镜像测量仍按 Q-96 后置。

> 主代理集成记录：本文件保留 owner 的分阶段观察；涉及“待父执行”、早期失败、构建及浏览器限制的旧结论，以 [verification.md](../verification.md) 中后续实际验证为准。真实 API 绑定、业务联调及依赖真实登录态的最终镜像性能测量按 Q-96 后置，不计作已通过。

Owner: `frontend--admin-personnel` DSH（官方 provider=deepseek-official, model=deepseek-flash）。
Change: `implement-frontend-specs`（tasks.md 第 5 组 5.1–5.4）。
主规格：`openspec/specs/frontend--admin-personnel/spec.md`（全部 4 个 Requirement / 8 个 Scenario）。
本合同同时引用 `standard--frontend-visual-style`、`frontend--design-language`（经 core 契约）、
`frontend--admin-shell`（管理端长文本阅读）、`backend--user`、`backend--role-permission`。

**状态：代码、owner 自检与主代理集成验证均完成。早期 ACL 限制已解除，后文保留分阶段记录；最终全库、构建及运行证据见 [verification.md](../verification.md)。**
真实业务联调**未完成**（业务 OpenAPI 为空），见文末「未完成 / 外部依赖」。

## 交付文件

| 文件 | 作用 |
|---|---|
| `pandora_actions/lib/admin/pages/admin_personnel_page.dart` | 页面主类 `AdminPersonnelPage`（可 `const` 构造，repository 可选注入） |
| `pandora_actions/lib/admin/features/personnel/personnel_models.dart` | 应用层视图模型（职位五值、`DISABLED`、完整 16 型 MBTI、查询指纹、权限事实、统一失败） |
| `pandora_actions/lib/admin/features/personnel/personnel_validation.dart` | 字段级校验（电话文本保真、MBTI 完整枚举、年龄/姓名边界） |
| `pandora_actions/lib/admin/features/personnel/personnel_repository.dart` | 应用层 repository 端口 + `UnavailableAdminPersonnelRepository`（未连接显式失败） |
| `pandora_actions/lib/admin/features/personnel/personnel_list_controller.dart` | 列表/分页/查询/刷新/失败与权限态协调（复用 `PagedListController`） |
| `pandora_actions/lib/admin/features/personnel/personnel_form_controller.dart` | 新增/变更表单状态、校验、提交中防重与失败呈现 |
| `pandora_actions/lib/admin/features/personnel/personnel_detail_controller.dart` | 详情读取、离职、独立重置（不驻留凭据） |
| `.../personnel_admission.dart` | 管理端准入拒绝 → 外壳上报（`AdminSessionScope.reportAdmissionDenied`，普通 `FORBIDDEN` 不上报） |
| `.../widgets/personnel_full_text.dart` | 已移除无调用的再导出文件，页面直接引用 admin-shell 共享组件 |
| `.../widgets/personnel_list_view.dart` | 宽屏表格 / 窄屏卡片列表（接共享 `PagedListView`；长文本用共享 `AdminOverflowText`） |
| `.../widgets/personnel_status_chip.dart` | 在职 / 已离职标签（图标 + 文字，不靠颜色单独表意） |
| `.../widgets/personnel_form_dialog.dart` | 新增 / 变更资料表单浮层（**无新密码字段**） |
| `.../widgets/personnel_credential_dialog.dart` | 一次性凭据交付浮层（只有「我已交付，关闭」，无取消） |
| `.../widgets/personnel_confirm_dialog.dart` | 确认动作（转调共享 `showPaperConfirmDialog`，未另建浮层） |
| `.../widgets/personnel_detail_dialog.dart` | 详情 + 生命周期动作与失败呈现 |
| `pandora_actions/test/admin/personnel/**` | 显式测试替身与行为测试（8 个文件） |

未修改：其他 page、`admin_app.dart`/`field_app.dart`、`core/**`、`pubspec.yaml`、根 `tasks.md`、`QUESTIONS.md`；无 Git 操作。

## Requirement / Scenario 覆盖

### R1 人员增删仅限管理员

| Scenario | 实现 | 行为验证 |
|---|---|---|
| 管理员增删人员 | 页面按 `PersonnelAccess.forOperator(viewer)` 派生 `canManageOthers`（仅管理员）；新增走 `_openCreate`→表单→`createPersonnel`；离职走详情→确认→`disablePersonnel`（`DISABLED`，记录保留） | `admin_personnel_page_test.dart`「管理员以列表看到人员…」「提交成功后一次性交付初始密码…」「确认后标记为已离职并保留记录…」；`personnel_form_controller_test.dart`「合法输入提交后返回记录与一次性初始密码」；`personnel_detail_controller_test.dart`「管理员离职成功后记录仍在且状态为已离职」 |
| 非管理员增删人员 | 页面不渲染任何写入口；控制器在调用 repository 前拦截（`PersonnelFailureKind.forbidden`，统一文案），服务端仍按矩阵拒绝 | `admin_personnel_page_test.dart`「非管理员看不到任何写入口，详情只读」「身份未知同样不提供写入口」；`personnel_form_controller_test.dart`「非管理员提交被拦截，不调用 repository」；`personnel_detail_controller_test.dart`「非管理员离职被拦截且不调用 repository」 |

补充：权限事实按 `backend--role-permission` 矩阵派生（`user` 看=完全放行 → 可查看；
`user` 改=仅管理员完全放行 → 仅管理员可增改他人与重置他人密码），查看与写权限分离。
拒绝结果文案统一（「没有执行该操作的权限。」），不包含对象存在性/名称/数量/归属，
集合读取被拒时整体进入权限态，不逐对象给出差异。

### R2 完整的人员生命周期

| Scenario | 实现 | 行为验证 |
|---|---|---|
| 覆盖完整生命周期 | 录入（新增表单）、变更（编辑表单，独立于新增结果）、离职（确认后 `disablePersonnel`）、读取（列表 + 详情）、独立重置密码；列表分页 + 状态筛选 + 关键字查询 | 页面测试四组：列表形态、新增与一次性初始密码、变更资料、离职；`personnel_list_controller_test.dart` 分页/查询/失败；`personnel_form_controller_test.dart` 新增与编辑两条路径 |
| 离职不删除记录 | `disablePersonnel` 返回 `status=DISABLED` 的记录，界面同步为「已离职」，没有删除/移除动作 | `personnel_detail_controller_test.dart`「…记录仍在且状态为已离职」（断言 `records.length == 1`）；`admin_personnel_page_test.dart`「…保留记录…」（断言 `records.length == 1` 且 `isDisabled`） |

补充状态：正常 / 空 / 失败 / 权限 / 提交中 / 分页（含显式末页与「已到最后一页」）/
长文本（悬停与焦点全文）/ 取消（离职与重置确认可取消且不发请求）/ 过期响应（旧世代丢弃）。

### R3 重置他人密码是独立授权动作

| Scenario | 实现 | 行为验证 |
|---|---|---|
| 独立重置入口 | 详情内独立动作「重置密码」→ 明确确认 → `resetPersonnelPassword`；表单与 `PersonnelDraft` **在类型层面没有密码参数**，表单浮层无密码输入框 | `admin_personnel_page_test.dart`「表单内没有新密码字段」「管理员确认后重置并一次性交付新密码…」；`personnel_form_dialog_test.dart`「编辑表单：预填原值、无密码字段」 |
| 一次性交付 | 新增/重置成功后由 `showPersonnelCredentialDialog` 只呈现一次，仅「我已交付，关闭」（无取消、点击浮层外不可关闭）；关闭后引用即丢，列表与详情结构上没有密码字段 | `admin_personnel_page_test.dart` 创建与重置两处：交付浮层出现 → 关闭后 `SelectableText` 中不再含该密码、`find.text` 也找不到；`personnel_detail_controller_test.dart`「管理员重置成功后返回一次性新密码」（控制器不驻留，`resetPassword` 直接返回给调用方） |
| 非管理员不可重置 | 入口不渲染；`canResetOthersPassword=false` 时控制器直接 `forbidden` 且不调用 repository；服务端按 `backend--role-permission` 独立拒绝 | `admin_personnel_page_test.dart`「非管理员看不到任何写入口，详情只读」；`personnel_detail_controller_test.dart`「非管理员既不获得入口也不获得凭据」 |

补充：不使用邮箱/短信等外部通道；交付值不写入日志、列表、详情或任何缓存；
重置失败（`INTERNAL_ERROR`/`FORBIDDEN`/`NOT_FOUND`）不交付任何密码。

### R4 人员管理以列表形式呈现

| Scenario | 实现 | 行为验证 |
|---|---|---|
| 列表形态 | `PersonnelListView`：宽屏表格列（姓名/职位/年龄/电话/MBTI/状态/操作），窄屏同字段卡片；`PagedListView` 按视口加载、末页由服务端 `hasMore` 显式给出 | `admin_personnel_page_test.dart`「管理员以列表看到人员、职位、电话、MBTI 与在职/已离职」「滚动到已加载末尾附近才请求下一页，末页不再请求」「空列表显示空态…」「窄屏使用同字段的卡片列表」 |

## 关联规格的适用条款

| 条款 | 实现 | 验证 |
|---|---|---|
| `frontend--admin-shell`「只读长文本可通过鼠标与键盘完整阅读」 | **复用该 owner 的 `AdminOverflowText`**（`lib/admin/shell/admin_long_text.dart`）：单行省略号保持列布局，悬停或键盘焦点显示同一份原文浮层，限制在工作区矩形内、可纵向滚动、Escape 关闭、原文逐字符保真；管理端**不**套用员工端自动滚动/触摸拖动 | `admin_full_text_test.dart`（本页对共享组件的使用契约：未超出不显示 / 悬停 / 焦点 / Escape / 前导零保真）；`admin_personnel_page_test.dart`「长姓名与长电话号码可在浮层读到完整原值」 |
| `frontend--admin-shell`「降级后退出管理端」 | 页面收到 `PersonnelFailureKind.admissionDenied` 时经 `personnel_admission.dart` 上报 `AdminSessionScope.reportAdmissionDenied(context, AdminDenialReason.downgradedToEmployee)`；普通业务 `FORBIDDEN` 不上报 | `admin_personnel_page_test.dart`「管理端准入被拒时上报外壳（降级退出管理端）」（断言恰好一次、原因为 `downgradedToEmployee`）与「普通业务权限不足不上报外壳，避免误退出管理端」 |
| `frontend--admin-shell` 工作区契约（外层边距/背景由 `AdminWorkArea` 提供，页面不再加第二层） | 页面返回 `Material(color: paper)` + `Column`，无自带 `Scaffold`、无第二层 `24` 边距；`AdminPageBindings.production` 已用 `viewer: PersonnelOperator(...)` 绑定本页 | 由父集成构建与浏览器验证；本页测试在无外壳时同样渲染（`pumpPage` 直接挂载页面） |
| `standard--frontend-visual-style`（色彩/字级/档位/组件状态/两主题） | 只用 `AppTheme.colors/text`、`AppSpace/AppRadius/AppStroke/AppIconSize`；胶囊按钮、纸面卡片、状态文字冗余；浅深主题同一套语义角色 | `admin_personnel_page_test.dart`「深色主题与放大文字下仍完整呈现列表」（含 `takeException()==null`） |
| `frontend--design-language`（分页/刷新/失败态/过期响应） | 复用 `PagedListController`/`PagedListView`/`PaperListFooter`/`AsyncRegion`/`PullToRefresh`；查询指纹变化作废旧请求；失败保留已加载内容并可重试 | `personnel_list_controller_test.dart`（分页、末页、失败保留、刷新、过期响应、无权限） |
| `backend--user`（字段闭集 / 电话文本 / 自动生成密码 / 稳定错误码 / 离职计数语义） | 模型只含 id/姓名/年龄/职位名/电话/MBTI/状态，无职称；电话全程按文本；`PersonnelFailureKind` 与 `VALIDATION_FAILED`/`NOT_FOUND`/`FORBIDDEN`/`UNAUTHENTICATED`/`STATE_CONFLICT`/`RATE_LIMITED`/`INTERNAL_ERROR` 对应；失败不返回伪资料或零值 | `personnel_models_test.dart`、`personnel_validation_test.dart`、`personnel_repository_default_test.dart`、三个控制器测试的失败用例 |

## 未完成 / 外部依赖（不得当作已完成）

1. **真实业务接口联调未完成**：业务 OpenAPI 完全为空，没有端点/schema；本轮不猜端点、不手写请求 DTO 或序列化，
   因此没有生产 repository 适配器，也没有任何真实读写、分页、权限或一次性密码的服务端联调证据。
   默认实现 `UnavailableAdminPersonnelRepository` 对每个方法都显式抛 `backendUnavailable`，页面按用户可读文案
   「暂时无法访问人员数据，请稍后重试。」如实呈现失败（不暴露契约/适配器等实现细节）；
   演示数据、空结果冒充成功、假凭据一律不存在（`personnel_repository_default_test.dart` 逐方法验证）。
2. **`core/auth` 会话未公布**（client-entrypoints owner）：页面用可注入的 `PersonnelOperator` 承载职位事实，
   默认未知身份 → 只读。admin-shell 已在实际绑定里完成 `AdminPrincipal → PersonnelOperator` 映射
   （`personnelPositionOf`，只映射五值职位，未识别为 `null`）；本页的权限事实**不代替**服务端授权。
   真实适配器落地后，服务端的准入拒绝应映射为 `PersonnelFailureKind.admissionDenied`，
   由本页上报外壳（本轮已实现该上报路径与测试）。
3. **`core/ui/paper_ui.dart` 与 `admin/shell/admin_long_text.dart` 由其它 owner 发布**：
   本页只 import 这两个入口与 `core/theme/app_theme.dart`，不自建配色/字级/刷新/分页/长文本实现。
   原先自建的长文本浮层及无调用的再导出文件均已移除，页面直接引用 admin-shell 共享组件，避免第二套实现。
   若其签名变更，本页需要随之调整（没有平行实现可回退）。
4. **已验证（本 capability 自己的运行，2026-10-16）**：`flutter analyze` 与 `flutter test` 已在
   `lib/admin/features/personnel`、`lib/admin/pages/admin_personnel_page.dart`、`test/admin/personnel`
   上真实执行并通过（命令、退出码、通过条数、日志路径见下方「自检执行记录」）。
   **仍未验证**：两端 release 构建、浏览器/设备级界面验收（深浅主题、深链、预压缩、缓存预算）、
   真实服务端联调——这些不属于本 capability 的自检范围，由父在集成阶段执行。
5. **未做**：真实二次确认（Toast/SnackBar 之外的持久反馈）、批量导入/导出、复职、部门与团队归属维护
   （归属由 `backend--user-department` / `backend--user-team` 关系模块负责，本页不并入资料形状）。

## 自检执行记录（真实运行，非「待跑」）

从仓库根 `E:\AI\pandora-actions` 执行（helper 限 2 个 Flutter worker，`--concurrency=1`、每套件 180s 硬超时）：

```powershell
python .cache/frontend-implementation/self_check.py frontend--admin-personnel
```

| 检查 | 命令（helper 内部） | 退出码 | 结果 | 日志 |
|---|---|---|---|---|
| analyze | `flutter analyze --no-pub lib/admin/features/personnel lib/admin/pages/admin_personnel_page.dart test/admin/personnel` | **0** | `No issues found! (ran in 1.5s)`（3 items，0 error/warning/info） | `.cache/frontend-implementation/self-check/frontend--admin-personnel/analyze.log` |
| test | `flutter test --no-pub --concurrency=1 --timeout=30s test/admin/personnel` | **0** | `+125: All tests passed!`（125 通过 / 0 失败 / 0 跳过） | `.cache/frontend-implementation/self-check/frontend--admin-personnel/test.log` |

机器可读记录（含运行前后源码哈希、逐项 args/exit_code）：`.cache/frontend-implementation/self-check/frontend--admin-personnel/result.json`。
首次运行 test 为 **exit 1**（1 个用例失败，见下），修复后重跑 exit 0；两次都写在同一日志目录（当前文件为通过那一次）。

### 本轮修掉的两个真实行为缺陷（不是测试问题）

1. **对话框期间按钮永久「提交中」**（首轮 `pumpAndSettle timed out` 的共同根因，也是真实用户可见缺陷）：
   页面把「等待浮层关闭」的 Future 直接交给共享 `PaperButton.onPressed`，按钮按契约进入进行中状态并持续转圈，
   直到浮层关闭为止——浮层不关就永不结束（测试里 `pumpAndSettle` 因此超时）。
   修复：打开浮层的动作改为不返回该 Future（`onPressed: () => unawaited(_open…)`），
   重复触发由页面自己的 `_openingForm` / `_openingDetail` / 详情 `_busy` 标志拦截（不降低防重语义）。
2. **提交按钮丢进行中状态**：表单浮层按提交状态增删父组件
   （`submitting ? PopScope(child: dialog) : dialog`）会在首次提交时改变元素树结构、整棵子树重建，
   提交按钮的进行中状态与输入焦点被丢弃（表现为「点了提交却没有进度」）。
   修复：包裹层始终存在，只切换 `PopScope.canPop`（`PopScope(canPop: !submitting, child: dialog)`）。
   这正是首轮唯一失败断言 `find.byType(CircularProgressIndicator)` 为 0 的原因。

测试侧同时按父要求改为**有限帧推进**（`pumpFrames`，24×50ms）而非无限 `pumpAndSettle`：
树里只要存在持续动画（提交中指示、光标、自动滚动）`pumpAndSettle` 只会等到超时，
既不能证明行为也不能作为失败依据；断言内容与强度不变（仍断言明确可见状态与提交状态，未删场景、未放宽断言、未延长超时）。

### 本范围外的观察（未改他人文件）

1. **共享 `PaperButton` 的用法风险（供父转交其他页面 owner）**：把「打开浮层并等待其关闭」的 Future
   交给 `PaperButton.onPressed`，按钮会按共享契约进入进行中状态并**在浮层整个生命周期内持续转圈**
   （真实用户看到永久加载；该页面的 `pumpAndSettle` 也永不返回）。任何「按钮 → 浮层 → 等待结果」的页面
   都有同样风险：应改为不返回该 Future 的 void 回调，并在页面自己的状态标志上防重。
   本页两个缺陷（永久提交中、提交按钮丢进行中状态）已按此修复并验证。
2. **`frontend--admin-shell` 的失败用例**：首轮全量测试中与我同批出现的失败还有
   `test/admin/shell/admin_auth_adapter_test.dart:418`（「服务端未给出准入结论：不进入工作区并如实说明」
   期望文案含「未取得管理端准入结论」）。该文件属于 `frontend--admin-shell` owner，本页未引用其断言文案，
   未做修改；在此仅作记录。

## 校验口径（QUESTIONS.md Q-97，与员工端统一）

只保留**必要的输入结构检查**，未确认的口径不在前端自行阻断：

| 字段 | 本轮口径 | 证据 |
|---|---|---|
| 姓名 | 必填（去空白非空）+ 单行；**无长度上限** | `personnel_validation_test.dart`「必填」「不设长度上限」 |
| 年龄 | 可留空；填写时必须是非负整数；**无上限**（`Personnel.age` / `PersonnelDraft.age` 均为 `int?`） | 「可留空」「填写时必须是非负整数」「不设上限」 |
| 职位 | 必填（记录的身份事实，五值之一） | 「必填且取五值之一」 |
| 电话号码 | 可留空；按文本原样保存，保留前导零与区号；**不限制字符集与长度**、不做整数转换 | 「可留空」「保留前导零、国际区号…」「不限制字符集与长度」 |
| MBTI | 可留空；填写时必须是真实 16 型之一（不接受 `INTJ-T`、`IIII` 这类写法，也不静默截断） | 「标准 16 型全部合法」「枚举外写法被拒绝」 |

服务端字段级拒绝（`VALIDATION_FAILED`）仍如实回填到对应字段并保留草稿；前端通过不代表已保存。
已取消的临时限制（姓名 64 / 年龄 150 / 电话 32 与字符集）**不得**当作已确认需求写回主规格。

## 静态验收（`.cache/frontend-implementation/diagnostics/frontend--admin-personnel.log`，full-analyze-03）

13 error / 2 warning / 6 info 已全部在本页范围内修复，未删除需求、未屏蔽检查、未改他人文件：

| 类别 | 数量 | 修复 |
|---|---|---|
| `missing_required_argument` / `extra_positional_arguments_could_be_named`（`AdminOverflowText`） | 5 + 5 | 长文本调用全部改为共享 `AdminOverflowText(text: …)`；本页原来自建的长文本浮层改为再导出（`widgets/personnel_full_text.dart`，空壳可删） |
| `undefined_identifier`（`adminViewer` / `headViewer` / `unknownViewer`） | 3 | `personnel_models_test.dart` 引入测试替身文件（提供三个操作者事实） |
| `unused_import` | 2 | 移除 `admin_personnel_page_test.dart` 的 `paper_ui.dart`、`personnel_list_controller_test.dart` 的 `personnel_repository.dart` |
| `prefer_initializing_formals` | 6 | 三个控制器的 `repository` / `access` 改为公开只读字段 + `required this.…` 初始化形参（参数名与调用点不变） |

`ReadOnlyText` 保持位置参数调用（其构造函数仍是位置参数 `ReadOnlyText(this.text, {...})`），
未按命名参数改写；一次性凭据仍由它呈现，不经 `AdminOverflowText` 回显。

## 决策与待确认（供父登记，不在本页擅自扩需求）

1. **待确认（Q-94 相关）**：本人职位字段只读、管理员是否可任意改派职位，仍未由需求方定稿。
   本页按「人员管理页的写动作仅管理员可用」实现，职位下拉对管理员开放、不做额外假限制；
   服务端 `user` 资源 `edit` 准则仍是唯一授权结论。若后续要求「职位变更单独授权」，需要新增字段级服务端校验，
   页面只需在表单上禁用该字段（`PersonnelFormController` 已把字段与提交形状分离，改动点明确）。
2. **Q-97 已登记为本轮口径**（见上表）：姓名/年龄/电话的长度与数值上限、可空规则、密码策略均未确认；
   本页只做结构检查，服务端拒绝如实呈现。若需求方后续确认具体边界，改 `PersonnelValidation` 一处即可，
   不需要改控制器、视图或端口。
3. **列表查询条件**：关键字（姓名/电话/编号）与状态筛选属于可用性设施，规格未禁止；它们是查询条件而非业务规则，
   关键字在前后端都不得改变权限判定。
4. **复职**：规格只定义「离职 = `DISABLED` 且记录保留」，未定义复职；本页不提供复职入口，已离职记录仍可查看与变更资料。
5. **详情承载方式**：`frontend--admin-shell` 的规格路由只含 `/personnel`，故详情以页内浮层呈现、不新增路由；
   若 admin-shell 后续公布 `/personnel/:id`，可将 `_openDetail` 换成路由跳转，控制器与视图无需改动。
6. **`task_detail` 构造参数**：本 capability 不含任务详情页，`AdminPersonnelPage` 没有 `taskId`；
   `required String taskId` 属于 `frontend--field-task-detail` owner 的主类。
7. **产品文案**：面向使用者的提示不出现「契约」「适配器」「OpenAPI」「DISABLED」等实现细节
   （失败提示统一为用户可读文字，离职确认说明「记录仍会保留，不会从系统中删除」）。

## 父集成阶段的命令（本 capability 自检已完成，见上）

本页自检（analyze + 定向 test）**已由我真实执行并通过**；下面是父在集成阶段需要跑的、超出本 capability 范围的验证：

```powershell
cd E:\AI\pandora-actions\pandora_actions
flutter analyze                 # 全库
flutter test                    # 全库（含本 capability 的 125 例）
flutter build web -t lib/main_admin.dart --base-href=/admins/ --no-web-resources-cdn
```

浏览器/设备级验证（本页部分）：管理端 `/admins/personnel` 深链（admin-shell 已完成路由绑定）、
浅深主题、文字缩放、窄屏卡片与宽屏表格、下拉刷新、分页到底、
长姓名/长电话悬停与键盘焦点读全文、Escape 关闭、新建/变更/离职/重置的确认与失败态。
注意：默认端口未接入真实数据源，列表会如实显示「暂时无法访问人员数据，请稍后重试。」——这是预期失败，不是页面缺陷；
真实联调需等服务端派生契约（未完成项 1）。

若 `core/ui` 或 `admin/shell` 的公开签名在本页写完之后发生变更，请先运行 `flutter analyze` 定位到具体调用点——
本页只使用 `.cache/frontend-implementation/contracts/frontend--design-language.md`、
`.cache/frontend-implementation/contracts/frontend--admin-shell.md` 与实际文件中公布的成员，
没有平行实现可回退；`widgets/personnel_full_text.dart` 已是空壳再导出，可直接删除。
