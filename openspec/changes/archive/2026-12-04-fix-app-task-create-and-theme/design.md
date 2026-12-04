# Design

## Context

### A1 当前交互与入口

实际入口只有视图页眉的“新建任务”：`field_calendar_page.dart` 用 `HeaderAction(tooltip: '新建任务')` 调用 `FieldPageActions.openTaskCreate`；该动作由 `FieldShell` 提供，当前直接 `context.push(FieldRoutes.taskCreate)`，不读部门事实。直接路由在 `field_app.dart` 的 `GoRoute(path: FieldRoutes.taskCreate)` 构建 `FieldTaskCreatePage`。

`FieldTaskCreatePage._loadCreationContext()` 能拿到 `TaskCreationContext`，但页面把“正在读取”“读取失败”“普通员工没有有效部门”都留在创建页内处理：无部门时只显示“所属部门：未分配”，点击提交才提示原文。这正是本次裁定要纠正的路径——无部门用户不应进入 `/task/new`。

`backend--task` 已经对无部门普通人员返回 `VALIDATION_FAILED(departmentId)`，服务端授权不需要改；本 change 只改前端入口/路由判断，并继续把服务端拒绝作为最终结论。

### A2 当前客户能力

`TaskCustomerSection` 只服务已有任务，候选来自 `CustomerRepository.listTaskCandidates(taskId)`，后端 `GET /api/customers/task-candidates?taskId=` 会先要求 task edit；创建前没有 taskId，现有接口不可复用。`TaskCreateRequest` 没有客户字段，`TaskOperations.create()` 已在同一个 `TaskService.create()` 事务内写任务、关联人和初始标签，但没有客户关系。`CustomerTaskOperations.bind()` 已具备本人 `customer_user` 复核、任务 edit 复核、审计和幂等唯一行复用，创建路径使用 `bindForNewTask`，与详情 `bind` 共用客户资格检查和锁后 `upsertRelation`，不复制关系写入。

### A3 当前主题能力

`ProfileThemeSwitch` 是单个 `ProfileActionRow` + Material `Switch`，只切换 `FieldVisualStyleController`。`SecureFieldVisualStyleStore` 只保存一个字符串键 `pandora.field.visual_style.v1`，没有明暗值；`MaterialApp` 未设置 `themeMode`，因此明暗只跟随系统。管理端 `AdminApp` 直接使用 `AppTheme` 的 adminLight，无法复用员工端的共享能力。

## Goals / Non-Goals

**Goals:**

- A1：无部门普通员工在点击实际入口时即被拦截并显示原文，不进入创建/详情页；直接访问创建路由复用同一资格判断。读取中、失败、无部门和可创建互不冒充；创始人/管理员显式选择、普通有部门员工正常创建保持不变。
- A1b：任务详情移除“所属部门”及裸部门 ID 展示，服务端可见性锚点与只读边界不变。
- A2：创建页可选客户；候选只取本人有效 `customer_user`；任务、关联人、初始标签和客户关系同事务；任一客户无权整单回滚；不增加创建后的绑定补写。
- A3：“我的”页两个并排共享按钮分别控制风格和明暗；两组偏好独立持久化；切换不重建路由/业务状态；把共享明暗 controller/store 放在 `core/` 供 C 直接复用。
- 测试可定位到真实文件、方法、测试名和断言范围；所有新工作保持待办，不把未创建/未运行的测试写成已确认。

**Non-Goals:**

- 不实现 B 的客户权益/会员重构，不修改 UUID 链路；不替 B/UUID 作者写任何 artifact。
- 不修改 `pubspec.lock`、`QUESTIONS.md` 或其他 change；主规格只在本 change 实施通过后定向同步本 delta 的受影响 Requirement，不做全量 sync、不归档。不新增依赖、CI、检查脚本或 PNG。
- 不改变服务端无部门创建授权、客户授权边界、任务审核/通知规则，不把客户关系变成审批或通知事件。
- 不把明暗偏好做成第二套主题工厂；不复制一份管理端专用亮度 store/controller。
- 不修改 `optimize-admin-web-loading` 的 active change 内容；C 只复用 A 的共享亮度 API。

## Decisions

### D1：无部门在入口判定，直接路由复用同一判断

**入口与源码映射（本次范围）：**

| 路径 | 现有源码 | 计划改动 |
| --- | --- | --- |
| 唯一实际 UI 入口（视图页眉“新建任务”） | `field/pages/field_calendar_page.dart` `HeaderAction(tooltip: '新建任务')` → `FieldPageActions.openTaskCreate` | 不改按钮，继续调用同一动作 |
| 动作装配 | `field/navigation/field_shell.dart` 构造 `FieldPageActions` 并直接 `context.push(taskCreate)` | 改为调用 `FieldApp` 必需注入的入口回调；删除未注入时的运行时回退，测试显式注入 |
| 入口资格 | 无 | 直接复用 `TaskCreationContextRepository.loadCreationContext()` 与既有 `TaskCreationContext.ordinaryWithoutDepartment`，不新增解析器/枚举 |
| 入口执行 | 无 | `field/field_app.dart` 的 `_openTaskCreate(context)`：读取、按既有派生判断、提示或带上下文跳转 |
| 直接路由 | `field_app.dart` `GoRoute(path: FieldRoutes.taskCreate)` 直接构建 `FieldTaskCreatePage` | 外层增加路由门；有入口传入的上下文则直接复用，否则调用同一 repo 与同一派生判断 |
| 创建页 | `field/pages/field_task_create_page.dart` 自己读取并承担无部门提交提示 | 接收 `initialCreationContext`，不再把无部门提示放在提交阶段 |

当前实际入口只有上表这一处；`field/features/task_detail`、首页、日志、个人十大任务和通知中均不存在第二个“新建任务”动作。直接路由与入口都覆盖，未来页面复用 `FieldPageActions.openTaskCreate` 时自动经过同一入口。

**判定与交互：**

1. 不新增 `TaskCreateAccess` 枚举或解析器；入口与路由门都直接调用既有 `TaskCreationContextRepository.loadCreationContext()`，并只用现有 `TaskCreationContext.ordinaryWithoutDepartment` 作为无部门判断。读取成功但无部门才是无部门；读取异常保留为失败，不转成无部门。
2. 入口点击时先等待既有仓库读取：读取成功且 `ordinaryWithoutDepartment` 为真时，用 `ScaffoldMessenger` 显示原文“当前不属于任何部门”，MUST NOT push；读取异常时显示“所属部门读取失败，请重试。”，MUST NOT push；其余情况 `context.push(FieldRoutes.taskCreate, extra: creationContext)`。解析中不显示无部门原文、不导航；重复点击由入口布尔闸门忽略。
3. 直接访问 `/task/new` 时由路由门执行同一读取与判断：入口已带 `extra` 上下文则不重复读取；读取中只显示“正在读取所属部门……”的非表单门页；读取异常显示失败与“重新读取所属部门”重试；`ordinaryWithoutDepartment` 为真时只显示原文与返回动作，MUST NOT 构建 `FieldTaskCreatePage`；其余情况才以 `initialCreationContext` 构建创建页。
4. `FieldTaskCreatePage` 新增可选 `initialCreationContext`：提供时在 `initState` 直接采用，跳过第二次读取；未提供时保留现有读取/重试行为供独立页面测试。删除 `_submit()` 中“进入页面后点击提交才提示无部门”的主路径；无部门在入口/路由门已被阻断，创建页只处理有部门或顶层选择。
5. 创始人/管理员 `chooseDepartment=true` 时仍在创建页显示必填部门选择器，未选择时提交显示“请选择所属部门”，不自动选中第一项；普通有部门员工仍只读显示本人部门并以该值创建。服务端 `VALIDATION_FAILED(departmentId)` 继续映射到既有部门字段错误。
6. 任务详情 `task_detail_body.dart` 的 `_nameCard` 删除 `所属部门：<departmentId>` 文本，不显示字段名，也不以其他形式显示裸部门 ID；`departmentId` 仍保留在视图模型/服务端可见性判断中，只从界面投影移除。

**Alternatives considered:** 仅在创建页内做无部门提示会把触发时机留在提交阶段，正是本次要纠正的行为；只在日历入口判断会漏掉直接路由和未来复用同一动作的入口；先进入创建页再立即重定向会短暂构建表单并造成请求/草稿闪烁。入口读取 + 路由门 + `extra` 复用上下文改动集中，不新增类型或接口。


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

1. **入口先读取部门会带来一次短等待**：入口在读取完成前不导航，也不把读取中误判为无部门；重复点击被忽略。若读取持续失败，用户停留在原页并收到“所属部门读取失败，请重试。”，不会被错误告知无部门。这是有意的失败关闭，不改成先进入创建页再判断。
2. **创建请求新增 `customerIds` 是契约扩展**：两份 OpenAPI 快照、生成客户端、严格 JSON 测试和全部构造器调用点都要同步；未更新生成物会导致前端无法发送客户字段。
3. **事务内调用 `bindForNewTask` 并共用锁后 `upsertRelation`**：会在创建事务中逐客户加锁并写审计；客户多时锁数量线性增长，但页面多选和批处理上限有限。任一客户失效会整单回滚，这是有意的“全有或全无”。
4. **明暗 store 迁移**：`FieldVisualStyleStore` 从 `field/` 移到 `core/` 需要保持 re-export 和旧测试导入不变；若遗漏，`main_field`/测试会编译失败。风格键不变，明暗键首次写入，无旧数据迁移。
5. **系统默认与显式覆盖**：无显式偏好时仍跟随系统，显式值才持久化；测试必须区分“系统变深”和“用户切换”，不能把系统变化写成用户偏好。
6. **C 依赖未实现的 A API**：C 只能按本 design 的类名/键名接入；A 合入前 C 不应假设这些类型已存在。

**跨 change 合并边界：** A 的 `standard--frontend-visual-style` delta 只修改“员工端风格由程序统一配置”并新增“两端明暗偏好可显式覆盖系统并独立保存”；C 的同一 capability delta 只修改“两端共用视觉语言并适应各自操作环境”。A 不修改 C 的 `frontend--admin-personnel`/`frontend--admin-shell`/`backend--employee-contract`，C 不重复 A 的两个 Requirement 头；两份 delta 可按 A → C 顺序 sync，不互相覆盖。A 的 `customerIds` 只对应 `customer_task`，与 B 的会员多对多独立。
