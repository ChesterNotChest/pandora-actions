# Design

## Context

### A1 当前交互

`FieldTaskCreatePage._loadCreationContext()` 已经能拿到 `TaskCreationContext`，但页面把“正在读取”“读取失败”“普通员工没有有效部门”都折叠成 `_creationContext == null` 或 `mayCreate == false`：

- 普通员工部门为空时，`loadCreationContext()` 返回 `chooseDepartment=false, departmentId=null`，页面显示“请先分配部门后再创建任务”；
- `_submit()` 与提交按钮都读取同一个 `mayCreate`，按钮被禁用且没有说明；
- 创始人/管理员 `chooseDepartment=true` 时 `mayCreate` 恒为真，即使候选部门为空，按钮仍可点，提交后才显示“请选择所属部门”。

`backend--task` 已经对无部门普通人员返回 `VALIDATION_FAILED(departmentId)`，服务端授权不需要改；本 change 只改前端交互，并继续把服务端拒绝作为最终结论。

### A2 当前客户能力

`TaskCustomerSection` 只服务已有任务，候选来自 `CustomerRepository.listTaskCandidates(taskId)`，后端 `GET /api/customers/task-candidates?taskId=` 会先要求 task edit；创建前没有 taskId，现有接口不可复用。`TaskCreateRequest` 没有客户字段，`TaskOperations.create()` 已在同一个 `TaskService.create()` 事务内写任务、关联人和初始标签，但没有客户关系。`CustomerTaskOperations.bind()` 已具备本人 `customer_user` 复核、任务 edit 复核、审计和幂等唯一行复用，创建路径使用 `bindForNewTask`，与详情 `bind` 共用客户资格检查和锁后 `upsertRelation`，不复制关系写入。

### A3 当前主题能力

`ProfileThemeSwitch` 是单个 `ProfileActionRow` + Material `Switch`，只切换 `FieldVisualStyleController`。`SecureFieldVisualStyleStore` 只保存一个字符串键 `pandora.field.visual_style.v1`，没有明暗值；`MaterialApp` 未设置 `themeMode`，因此明暗只跟随系统。管理端 `AdminApp` 直接使用 `AppTheme` 的 adminLight，无法复用员工端的共享能力。

## Goals / Non-Goals

**Goals:**

- A1：普通员工无部门时保留可点击创建按钮，点击后显示原文；创始人/管理员显式选部门保留；读取中、失败、无部门和可创建互不冒充，不清草稿。
- A2：创建页可选客户；候选只取本人有效 `customer_user`；任务、关联人、初始标签和客户关系同事务；任一客户无权整单回滚；不增加创建后的绑定补写。
- A3：“我的”页两个并排共享按钮分别控制风格和明暗；两组偏好独立持久化；切换不重建路由/业务状态；把共享明暗 controller/store 放在 `core/` 供 C 直接复用。
- 测试可定位到真实文件、方法、测试名和断言范围；所有新工作保持待办，不把未创建/未运行的测试写成已确认。

**Non-Goals:**

- 不实现 B 的客户权益/会员重构，不修改 UUID 链路；不替 B/UUID 作者写任何 artifact。
- 不修改 `pubspec.lock`、主 specs、`QUESTIONS.md`、其他 change，不新增依赖、CI、检查脚本或 PNG。
- 不改变服务端无部门创建授权、客户授权边界、任务审核/通知规则，不把客户关系变成审批或通知事件。
- 不把明暗偏好做成第二套主题工厂；不复制一份管理端专用亮度 store/controller。
- 不修改 `optimize-admin-web-loading` 的 active change 内容；C 只复用 A 的共享亮度 API。

## Decisions

### D1：A1 保留可点击创建按钮，在点击时提示

打开 `/task/new` 的入口（`FieldPageActions.openTaskCreate`）保持原样，不做入口预读或整页屏蔽。创建页继续以既有 `_creationContext`、`_contextError`、`_submitting` 为主，只增加一个简单布尔 `_contextLoading`，不新增 gate 枚举，也不把表单藏起来：

1. `TaskCreationContext` 只增加一个只读派生 `ordinaryWithoutDepartment => !chooseDepartment && departmentId == null`；保留既有 `chooseDepartment/departmentId/departments/mayCreate` 语义。不新增 `hasSelectableDepartment` 或第二种“空候选”状态。
2. `_loadCreationContext()` 在每次初次/重试开始时置 `_contextLoading=true`、清空 `_contextError` 并置 `_creationContext=null`（不使用旧上下文），按钮立即禁用；成功置上下文并结束 loading，失败保留 `_contextError` 并结束 loading。页面在 loading 期间显示“正在读取所属部门……”（`Key('task-create-context-loading')`），失败显示失败文案与“重新读取所属部门”（`Key('task-create-context-error')`），不渲染无部门原文。
3. 普通员工有部门：仍只读显示“所属部门：<name>”；普通员工无部门：仍显示只读部门事实“所属部门：未分配”，不显示旧的“请先分配部门后再创建任务”，按钮也不灰。
4. 创建/派发按钮仅在 `_contextLoading` 或 `_submitting` 时禁用；必须删除现有 `!_creationContext!.mayCreate` 的按钮禁用条件。读取失败时按钮恢复可点击，点击提示“所属部门读取失败，请重试。”，MUST NOT 显示无部门原文、MUST NOT 发送创建请求。
5. `_submit()` 的顺序固定为：先 `_submitting` 防重（删除 `_creationContext == null || !mayCreate` 的早退）；`_contextLoading` 时返回；`_contextError != null` 时提示失败并返回；上下文可用后 **首先** 检查 `_creationContext!.ordinaryWithoutDepartment`。命中时用 `ScaffoldMessenger` 的 SnackBar（或既有页面消息反馈）显示原文“你现在不属于任何部门，不能创建任务”，随后直接返回：不发送 create、不要求手选部门、不改 `_departmentId`、不清名称/详情/关联人/标签/客户草稿。
6. 未命中无部门后，才走既有 `_departmentId == null`（创始人/管理员未选部门）字段错误、`TaskDetailDraft.validate()`、提交与失败映射。服务端 `VALIDATION_FAILED(departmentId)` 继续映射到既有部门字段错误。
7. 创始人/管理员的显式部门选择逻辑不变：`chooseDepartment=true` 时显示选择器，未选择时提交显示“请选择所属部门”，不自动选中第一项。

**Alternatives considered:** 在页面初始渲染时直接显示原文或以阻断态隐藏表单，都会把“点按创建任务”的触发时机提前，且用户无法继续填写草稿；入口预读还需要给外壳注入任务 repository。按本设计保留页面可填写、按钮可点击，只在点击提交时给出原文，符合“创建任务点按后”的交互，改动也最小。


### D2：A2 新建创建前候选接口，创建请求带可选 customerIds

**接口：**

- 新增 `GET /api/customers/task-create-candidates`，放在 `CustomerTaskController`，不接收 `taskId`，operationId 建议 `taskCreateCustomerCandidates`。
- 查询参数 `keyword/page/size`；继续用 `CustomerOperations.likePattern` 的 trim、128 码点、`!`/`%`/`_` 字面转义和 `Paging.requireValid`。
- 服务层在 `CustomerTaskOperations` 新增 `creationCandidates(actorId, keyword, page, size)`：先 `taskPermission.canCreate(actorId)`，再始终以 `actorId` 调 `CustomerRepository.countAuthorizedCandidates` / `findAuthorizedCandidates`；创始人/管理员也不把 `visibleUserId` 设为 null。
- 返回 `PageResult<CustomerDtos.Summary>`，排序客户名称 ASC、id ASC，不写任何事实。

**请求与事务：**

- `TaskCreateRequest` 增加可选 `List<Long> customerIds`，位置放在 `initialTagIds` 之后，JSON 缺省为 null/空；每项正数，按首次出现保序去重。空数组/缺省为 0 条关系；仅重复的 `[5,5]` 去重为 `[5]` 并建立 1 条关系；混合重复按首次顺序建立对应关系。
- `TaskDetailDraft` 增加 `customerIds`（默认空）和 `TaskDraftField.customers`；仅 `createTask` 发送，编辑/重提不发送。
- `TaskOperations.create()` 继续由 `TaskService.create()` 的 `@Transactional(READ_COMMITTED)` 包裹。顺序：
  1. 现有部门、人员、时间、标签校验后，调用 `CustomerTaskOperations.requireCreationCandidates(actorId, customerIds)` 做一次当前授权批量预检：归一化、去重，并用 `findActiveGrantSnapshots(actorId, ids)` 一次查询；任一缺失/无权统一抛 `BusinessException.invalid("customerIds", …)`。
  2. 保存 task、写关联人、写初始标签。
  3. 调用创建专用 `CustomerTaskOperations.bindForNewTask(actorId, taskId, ids)`，内部按固定锁序完成，不直接复用会抛 403/404 的 `bind` 后再笼统 catch：
     - 先按当前 task 快照复核 `isCurrentResponsible`/`canEdit`；失败抛既有状态冲突/权限错误，绝不能转成 `customerIds` 字段错误；
     - 对排序后的每个客户 `customers.lockById`，客户不存在抛 `BusinessException.invalid("customerIds", "所选客户不存在或已失效")`；
     - 再 `findActiveGrantSnapshotForUpdate(customerId, actorId)`，授权失效抛 `BusinessException.invalid("customerIds", "所选客户已失去授权")`；
     - 最后调用从现有 `writeRelationship` 抽出的锁后 `upsertRelation(...)` 写唯一关系/审计。`bindForNewTask` 自己区分客户错误与任务 edit 错误，不 catch `bind` 的 403。
  4. 全部客户写入成功后才发既有通知、审计和 `afterTaskWrite`。任一步失败由同一事务回滚，不提交任务、关联、标签或客户关系。
- `CustomerTaskOperations.bind` 保持现有详情单客户行为；其内部客户/任务检查与创建专用 `bindForNewTask` 共用锁后 `upsertRelation`，避免复制关系写入。H2/MySQL 下唯一行复用、幂等和审计保持。
- 不新增客户端可见的“创建后批量绑定”接口，也不让页面先创建再补写；内部创建事务不是外部两步写入。A 的客户选择只写 `customer_task`，与 B 最终的多对多当前会员/权益模型相互独立；B 未合入也不阻塞 A。
- 锁序沿用现有 `用户 → 部门 → 任务 → 客户`；创建路径在任务保存后按客户 id 升序取客户行锁。

**前端：**

- 抽出 `task_customer_section.dart` 内的候选分页/搜索/失权逻辑为 `task_customer_picker.dart` 的共享选择器；详情继续单选，新建页用多选模式，复用 `CustomerPagedController` 和同一分页/128 码点规则。
- 创建页新增 `TaskCustomerSelection`：标题“客户（可选）”、已选客户 chip（名称 + 企业/普通）、移除动作、“选择客户”按钮；0 个候选显示空状态，不阻塞提交；候选读取失败显示独立重试，不把空候选说成没有客户。
- `CustomerRepository` 增加 `listTaskCreateCandidates`，`CustomerApiRepository` 调新生成方法；`TaskDetailApiRepository.createTask` 把 `draft.customerIds` 映射到 `TaskCreateRequest.customerIds`，`_failure` 只把服务端真实 `customerIds` 字段错误映射到 `TaskDraftField.customers`；任务 edit 的 403/409 保持原失败类别与提示，不转成客户字段错误。服务端拒绝时页面保留所有草稿和已选客户，在客户区显示字段错误。
- `TaskCustomerSection` 的详情单选行为、分页、失权刷新保持不变；不扩大任务审核人的客户可见范围。

### D3：A3 共享亮度 controller/store 放 core，风格 store 原位迁移

- 把 `FieldVisualStyleStore`/`SecureFieldVisualStyleStore` 的实现移到 `lib/core/theme/field_visual_style_store.dart`，原 `lib/field/style/field_visual_style_store.dart` 只做 re-export，保持现有导入和 `SecureFieldVisualStyleStore.key` 不变。接口增加 `readBrightness()`/`writeBrightness(String)`；风格键保持 `pandora.field.visual_style.v1`，明暗键新增 `pandora.visual.brightness.v1`，两个键独立读写。
- 新增 `lib/core/theme/visual_brightness.dart`：
  - `enum VisualBrightness { system, light, dark }`，`parse` 只接受 `system/light/dark`，`themeMode` 映射到 `ThemeMode`，`resolve(systemBrightness)` 给 UI 当前值；
  - `VisualBrightnessController extends ValueNotifier<VisualBrightness>`，带 `restore/select/toggle/save`、`isSaving`、`storageWarning`、revision 防迟到覆盖；默认 `system`；
  - `VisualBrightnessScope` 为 `InheritedNotifier`，供员工端和管理端读取；
  - 不复制 `SecureFieldVisualStyleStore`，`VisualBrightnessController` 接收同一个 store 实例，只调用明暗方法。
- `main_field.dart` 的 `_FieldVisualStyleRoot` 创建同一个 `SecureFieldVisualStyleStore` 实例，同时构造 `FieldVisualStyleController` 与 `VisualBrightnessController`，`restore()` 两者都完成后再进入 `FieldApp`；开屏 `MaterialApp` 也使用该 `themeMode`，避免登录/工作区闪回系统主题。
- `FieldApp` 增加可选 `VisualBrightnessController`；默认自建；`MaterialApp` 设置 `themeMode: brightness.themeMode`，`theme`/`darkTheme` 仍是 `style.theme(light/dark)`，并用 `VisualBrightnessScope` 包住路由。控制器只通知 `MaterialApp` 重绘，`GoRouter`、`FieldShell`、业务 controller 不重建。
- `ProfileThemeSwitch` 改为 `Row` 内两个 `Expanded(child: PaperButton(...))`；每个按钮 `expand: true`，避免 `PaperButton.expand` 在 `Row` 内直接使用 `double.infinity` 造成无界宽度。
  - `PaperButton` 的卡通外观 MUST 由显式 `cartoon` 参数启用，不能只切 `CheerfulTheme`：`cartoon: FieldVisualStyleScope.maybeOf(context)!.value == FieldVisualStyle.cheerful`。`height: 40` 只作为 classic 紧凑高度和卡通最小高度，不在外层再包 `SizedBox(height/maxHeight: 40)`；正常字号不加高，大字级允许按钮/所在行自然增高以保持文字可达。
  - 风格按钮 `key: ProfileThemeSwitch.styleKey`，label 显示当前“办公主题/卡通主题”，`semanticHint` 动态为“切换到卡通主题”或“切换到办公主题”，点击 `FieldVisualStyleController.select` 另一风格；
  - 明暗按钮 `key: ProfileThemeSwitch.brightnessKey`，label 显示当前“白天/夜间”，`semanticHint` 动态为“切换到夜间模式”或“切换到白天模式”，点击按 `Theme.of(context).brightness` 的相反值 `VisualBrightnessController.select`，并保存；
  - 保存中对应按钮 `onPressed=null`，但上方/旁边有“正在保存…”或失败提示；失败分别显示 `ProfileNotice`，重试键 `styleRetryKey`/`brightnessRetryKey`，互不清除另一项。
  - `ProfileThemeSwitch.rowKey` 保留给整行定位；删除 `switchKey`（Material `Switch` 不再存在）。320 宽、大字下两个按钮不溢出，文字放大时由 `PaperButton` 的卡通换行/minHeight 与行布局保证可达。
- C 的 `AdminApp` 直接 import `core/theme` 的 store/controller/scope，创建自己的实例并保存/恢复；不新建 `AdminBrightnessStore` 或第二份枚举。

### D4：测试与文档边界

- 计划中的测试文件/名称见 `test-plan.md`；新测试未创建前一律 `[ ]`，不得用旧测试通过代替新行为。
- 规格只描述可观察行为；具体实现文件/方法写在本 design，不写进 spec。
- 本 change 只覆盖 A；B/UUID 的 contract/spec 不引用、不预实现。C 依赖 A 的共享亮度 API，合并顺序 A 先于 C。

## Risks / Trade-offs

1. **无部门时保留可提交外观**：按钮可点击但点击只提示、不发请求，用户可能重复点击；这是为了符合“创建任务点按后提示”的交互，同时不清草稿。若担心误触，可在提示后保持按钮可用但不进入提交态；不得改成整页阻断。
2. **创建请求新增 `customerIds` 是契约扩展**：两份 OpenAPI 快照、生成客户端、严格 JSON 测试和全部构造器调用点都要同步；未更新生成物会导致前端无法发送客户字段。
3. **事务内调用 `bindForNewTask` 并共用锁后 `upsertRelation`**：会在创建事务中逐客户加锁并写审计；客户多时锁数量线性增长，但页面多选和批处理上限有限。任一客户失效会整单回滚，这是有意的“全有或全无”。
4. **明暗 store 迁移**：`FieldVisualStyleStore` 从 `field/` 移到 `core/` 需要保持 re-export 和旧测试导入不变；若遗漏，`main_field`/测试会编译失败。风格键不变，明暗键首次写入，无旧数据迁移。
5. **系统默认与显式覆盖**：无显式偏好时仍跟随系统，显式值才持久化；测试必须区分“系统变深”和“用户切换”，不能把系统变化写成用户偏好。
6. **C 依赖未实现的 A API**：C 只能按本 design 的类名/键名接入；A 合入前 C 不应假设这些类型已存在。

**跨 change 合并边界：** A 的 `standard--frontend-visual-style` delta 只修改“员工端风格由程序统一配置”并新增“两端明暗偏好可显式覆盖系统并独立保存”；C 的同一 capability delta 只修改“两端共用视觉语言并适应各自操作环境”。A 不修改 C 的 `frontend--admin-personnel`/`frontend--admin-shell`/`backend--employee-contract`，C 不重复 A 的两个 Requirement 头；两份 delta 可按 A → C 顺序 sync，不互相覆盖。A 的 `customerIds` 只对应 `customer_task`，与 B 的会员多对多独立。
