# Design

## Context

### C1 当前提醒链路

`EmployeeContractOperations.reminders()` 只查询本批人员未停用合同，按生效中合同计算 0–30 天，返回 `ReminderItem(userId, contractId, daysRemaining)`；没有合同、已到期、未生效、仅停用历史、无固定期限和已离职都不会出现在 `items` 里，前端只能把“没有 item”呈现成没有提醒。`EmployeeContractReminderController` 只缓存命中的 `_reminders`，没有公开“该 id 正在读取/读取失败/已明确无合同”的状态；`personnel_list_view.dart` 的 `_ContractReminderChip` 只在有 reminder 时显示“合同 N 天后到期”。

### C2 当前右栏布局

`personnel_detail_pane.dart` 的读态 `_DetailLine` 用 `_labelWidth = 72 * textScaler` 的标签列加 `text.body` 值；编辑态 `_editableLine` 直接换成带浮动 `label` 的 `PaperTextField`，标签、基线、行高和值列起点都变化。`employee_contract_pane.dart` 的新建表单使用纵向浮动标签字段，`_FactRow` 又使用固定 96 标签列，合同详情/新建/历史三套行结构不一致。已提交合同目前只有下载/停用，没有编辑入口，本 change 必须保持并加测试锁住。

### C3 当前管理端主题与外壳

`AdminApp` 用 `AppTheme.of(light, palette: AppColors.adminLight)` 和 `AppTheme.dark()`，没有 `themeMode`；`AdminNavRail` 的 logo 是 44 高图标加 24/10 字列，实际行高约 44；`AdminShell` 页面标题字号 36；`AdminSessionFooter` 只有默认高度 48 的登出按钮。员工端和管理端没有共享明暗偏好，A 会提供 `core/theme` 的 controller/store/scope。

### C4 当前首页与绿墙

`AdminHomeView` 自带 36 页标题；指标数字使用 56、卡图标容器 44；首页在 `>=960`、`>=700` 高且字号 `<=1.3` 时 `fillHeight=true`，绿墙用 `Expanded` + `FittedBox(width: 960)` 随卡片放大。`JournalWallCard` 有 320 宽的“统计范围”块、日期和“最近 N 周”文字；`JournalWallGrid.cellSize=27`、`cellGap=8`，默认 12 周/84 天。`JournalWallRead` 由请求起止日期声明覆盖并校验越界/重复；`JournalReader.greenWall` 仅要求 start/end 非空且 start≤end，没有上限。8 个自然月最多约 244 天（闰年 1 月 1 日–8 月 31 日），现有后端窗口允许。

## Goals / Non-Goals

**Goals:**

- C1：对每个合法在职人员派生是否需要提示，响应只包含需要提示的稀疏条目（即将到期、已到期、无合同、无有效合同）；0/1/30 天生效中合同显示到期，生效中但不在窗口、未生效、无固定期限、已离职不占位；加载与失败不冒充无合同。
- C2：合同提醒与原位编辑设计全部保留；人员右栏、合同新建共用稳定网格，常规操作控件高度 28，读态切输入/错误只扩展当前行，已提交合同只读。
- C3：全 Web 保留现有 `adminLight`/深色视觉与共享 `PaperButton`/`PaperIconButton`，不启用 cartoon、不引入新主题/平行组件；通过一个共享密度 scope/token 覆盖首页、人员/合同、组织、目标/归档、任务历史、审计、登录、加载/准备和弹窗；侧栏登出同行右侧常驻 A 共享 brightness 的日夜切换；加载/登录/准备/工作区同一主题源。
- C4：首页全量紧凑，页面标题基准不被抬高，操作控件常规 28；绿墙改为连续 8 个自然月、整体缩小、删除卡面统计范围；不用全局缩放，不压缩表格/图表/内容容器；大字可滚动可达。
- 不新增主题、按钮、检查脚本或 PNG；不改 `optimize-admin-web-loading` active change。

**Non-Goals:**

- 不扩展工资、通知、合同审批或合同编辑能力；不把提醒写库或新增合同状态列。
- 不实现 B 的客户权益重构，不实现 UUID 链路；不修改 `pubspec.lock`、主 specs、QUESTIONS、其他 change。
- 不修改员工端合同入口或 APP 模型；不把 APP 关联到合同能力。
- 不改变人员表分页、筛选、键盘选择、长文本完整阅读和一次性凭据流程；不压缩表格/历史表/分页行高。
- 不更换管理端主题、不新增 Web 卡通要求、不改变 `optimize-admin-web-loading` 的传输优化。

## Decisions

### D1：C1 用明确分类替代“只返回到期项”

**后端 DTO 与分类：**

- 新增 `EmployeeContractReminderKind`，只保留必要分类：`EXPIRING, EXPIRED, NO_CONTRACT, NO_VALID_CONTRACT`。
- `ReminderItem` 改为 `(long userId, EmployeeContractReminderKind kind, Long contractId, Integer daysRemaining)`；`contractId` 只在有具体合同时返回，`daysRemaining` 仅 `EXPIRING` 返回 0–30；`ReminderResponse(asOfDate, items)` 保持。
- 新增 **public** 纯分类器 `EmployeeContractReminderClassifier`（`EmployeeContractModule` 包内、声明 `public`，供 `tests/EmployeeContractTest` 直接调用），只输入单个合法在职员工的全部合同和业务今天，返回可空分类；不接收账号状态或请求 id。`EmployeeContractOperations.reminders()` 先过滤合法在职人员，再对每人调用分类器。
- 分类顺序固定：
  1. 无合同行 → `NO_CONTRACT`；
  2. 有未停用且生效中的合同（按 `startsOn ASC, id ASC` 取当前合同）→ 固定期限且 `daysUntilExpiry` 为 0–30 → `EXPIRING`；其余（超过 30 天、无固定期限）→ 不返回提醒项；
  3. 无生效中但有未停用未生效合同 → 不返回提醒项；
  4. 无生效中且无未生效、但有未停用已到期合同 → `EXPIRED`（最近 `endsOn, id`）；
  5. 无未停用合同、但有已停用历史 → `NO_VALID_CONTRACT`；
  6. 无合同行已在前一步返回 `NO_CONTRACT`。
- 合同查询从“只取未停用”改为对合法在职 id 执行一次 `findByUserIdIn`，用于区分无合同、仅停用历史和已到期；合法集合由一次 `UserRepository.findByIdInAndStatus(ids, ENABLED)` 得出。已离职、未知和非法 id 不进入分类，也不读取其合同；不新增已离职类别，不伪造无合同，不泄露存在性。不逐人查询，不新增列、不写提醒。
- 多合同仍遵守既有“未停用合同互斥”规则；分类器取生效中最早、已到期最近。已停用合同不参与当前合同，只用于判断“仅停用历史”。

**前端模型与行末：**

- `EmployeeContractReminderKind` 对应前端 enum；`EmployeeContractReminder` 增加 `kind`，`contractId`/`daysRemaining` 可空；解析未知 kind 失败，不默认成 `NO_CONTRACT`。
- `EmployeeContractReminderController` 暴露 `stateFor(userId)`：已查 → `ready`；本批在途且未查 → `loading`；失败且未查 → `failed`；非管理员不请求。`ready` 下没有条目表示生效中但不在 0–30 天窗口、未生效、无固定期限、离职等无需提示状态，正常不占位。保留现有批次代数、跨业务日、旧页丢弃和失权重试。
- `_ContractReminderChip` 按分类显示：
  - `EXPIRING` + 0 → “合同今天到期”；1–30 → “合同将在X天后到期”；
  - `EXPIRED` → “合同已到期”；
  - `NO_CONTRACT` → “无合同”；
  - `NO_VALID_CONTRACT` → “无有效合同”；
  - `ready` 且无条目 → 不占位；
  - `loading` → “合同信息读取中”；`failed` → “合同信息读取失败”；不得显示“无合同/无有效合同”。
- 页面保留现有独立失败横幅与重试；行末失败 chip 与横幅共享同一重试。颜色只用主题角色，文字承担语义，不新增状态色板。
- 停用到期合同后只移除“即将到期”事实；若该员工没有其他未停用合同，按 D1 分类转为 `NO_VALID_CONTRACT`（“无有效合同”），而不是显示成没有提醒；若还有其他未停用合同，按其他合同事实显示或无需提示。

### D2：C2 用共享网格和 28 高 dense 字段稳定读/写态

- 新增 `lib/admin/features/personnel/widgets/personnel_field_grid.dart` 的 `PersonnelFieldGridRow`：
  - 标签列宽度 `96 * textScaler.clamp(1.0, 2.0)`（覆盖身份证四字标签），标签在左、值在右，`crossAxisAlignment.start`；
  - 常规行最小高度 28，读值和输入都使用 `text.body`，顶部内边距一致；标签 `text.nav` 与值第一行基线一致；
  - `label` 可见；子字段默认保留自己的可见 `label`/`semanticLabel`。仅 `PersonnelFieldGridRow` 已把标签外置显示时，字段传 `label: null` 并**必须**传同一个 `semanticLabel`，避免重复视觉标签但不丢字段语义；
  - 错误文字在值列下方扩展，只增加当前行高度；大字时行高自然增加，不设 `maxHeight`。
- 给 `PaperTextField`、`PaperDateField`、`PaperDropdownField` 增加可选 `dense`/`semanticLabel`：
  - `dense` 只收紧 `isDense`/`contentPadding` 和常规视觉高度 28；SHALL NOT 默认清除 `labelText`、辅助/错误文字或语义。默认 false，不影响其他页面；
  - `PersonnelFieldGridRow` 才显式传 `label: null` + 外置可见标签 + `semanticLabel`；其他页面迁移保留原可见 label 或补独立外置标签，并继续提供 `semanticLabel`；
  - `PersonnelFieldGridRow` 统一包裹字段；键盘焦点、错误文字、`PaperButton` 的契约不变。
- `PaperButton` 增加可选 `autoHeight`（默认 false）与 `minTouchTarget`（默认等于视觉高度）：C 范围使用 `height: 28, autoHeight: true, minTouchTarget: 44`，正常字号视觉 28，大字时去掉固定高度并允许文字换行/按钮自然增高；命中区只扩大、不改变视觉。`PaperIconButton` 已有 `hitSize`，使用 44/48。
- `personnel_detail_pane.dart` 的 `_DetailLine`、`_editableLine`、状态/归属行改用 `PersonnelFieldGridRow`；`_openEdit` 的字段控制器保持不变，仍原位替换、不新开表单。
- `employee_contract_pane.dart` 的 `_FactRow` 和新合同表单改用同一网格；合同编号、期限类型、签订/开始/结束日期、附件按钮都落在值列，常规控件高度 28。历史表保持独立小表和原行高，不被表单重排。
- `_buildContractDetail` 不增加编辑按钮/可写字段/保存动作；仅 `mode == create` 渲染表单。测试扫描 ready 合同无 `PaperTextField`/保存按钮，且不调用 create/update/客户绑定。
- 人员表列宽、行高、筛选、分页、历史表滚动和长文本完整阅读不压缩；只有页头/操作区和表单字段使用 28 常规高度。

### D3：C3 全 Web 共享密度，保留现有视觉并接共享 brightness

- **共享装配点**：新增 `lib/core/ui/paper_density.dart`，只放通用 `PaperDensity`（`controlHeight=28`、`minTouchTarget=44`、`denseFields=true`、`labelLineHeight=13` 等纯数据）和 `PaperDensityScope`（`InheritedWidget`）。`core/ui` 的 `PaperButton`/`PaperIconButton`/`PaperTextField`/`PaperDateField`/`PaperDropdownField` 只 import 这个 core 文件，**不得反向 import** `admin/shell` 或任何 admin 模块。`AdminApp` 在 `MaterialApp.router`/字体加载/登录/准备/工作区之外构造并注入 `PaperDensity(...)`，使页面、弹窗、加载和登录继承；APP 不注入，保持既有默认高度/label 行为。不新增整套 theme，不保留额外 `AdminDenseTokens` 文件（如需 admin 常量，只放 `admin/shell` 作构造参数）。
- **实际覆盖页面**：`admin_home_page`、`admin_personnel_page`、`admin_organization_page`、`admin_goal_page`、`admin_goal_archive_page`、`admin_task_history_page`、`admin_audit_page`；`admin_login_gate`/共享登录页、`AdminFontManifestBootstrap`、`AdminWorkspacePreparationGate`；以及这些页面的 `personnel_form_dialog`/`personnel_credential_dialog`、`organization_*` 面板与弹窗、`goal_*` 列与弹窗、`audit_*` 面板、`employee_contract_pane`。所有 `Scaffold`/`Dialog` 都不另建壳，继承同一个 scope。
- **共享组件读取**：
  - `PaperButton` 增加 `autoHeight`/`minTouchTarget`；scope 下默认 `height: 28, autoHeight: true, minTouchTarget: 44`，不传 `cartoon`。登出仍 `Expanded(PaperButton(expand: true, ...))`，`expand: true` 保留。
  - `PaperIconButton` 新增 `visualSize`（默认 null，保持现有 `hitSize` 兼容）；`hitSize` 只作外层命中，`visualSize` 作可见容器/图形/短标签。Web scope 下 `visualSize: 28, hitSize: 44/48`，不传 cartoon。无可见短标签的图标动作只用语义/tooltip，不把标签塞进 28。
  - `PaperTextField`/`PaperDateField`/`PaperDropdownField` 在 scope 下默认 `denseFields=true` 仅收紧密度/视觉高度，**保留原 label、helper/error 与 semanticLabel**；只有 `PersonnelFieldGridRow` 因已有外置可见标签才显式 `label: null` 并补 `semanticLabel`。大字时字段自然增高。`PaperListFooter` 的 `PaperButton` 也由 scope 收紧，分页行为/键盘不变。
  - 现有 `AsyncRegion` 不全局缩，只按 C4 调整指标/绿墙最小高度；加载、失败、重试仍原样。
- **剩余原生控件迁移**：`AdminFontManifestBootstrap`/`AdminWorkspacePreparationGate` 的 `TextButton` 重试、`admin_task_history_page` 的页内动作/筛选、`audit_filter_bar` 的搜索/动作、organization/goal/personnel 弹窗中的 `TextButton`/`TextField` 改为既有 `PaperButton`/`PaperIconButton`/`PaperTextField`/`PaperDropdownField`；表格列排序/筛选、分页内容、拖拽把手、图表/表格内容容器保持现有控件与行为，作为明确例外。
- **标题基准**：不统一抬高/压低页面标题；`AdminShell` 非首页页面与首页实际标题 36，登录页用现有 `headlineMedium`，加载/准备页用现有正文层级，弹窗标题不超过所在页面标题。任何页面不得新增更大字号，也不得调大标题规避上限；所有页面正文/控件文字不超过本页实际标题。
- **现有视觉/主题**：`AdminApp` 继续 `AppTheme.of(light, palette: AppColors.adminLight)` 与 `AppTheme.dark()`，仅创建 A 的 `VisualBrightnessController` 设置 `themeMode`；`AdminNavRail`/`AdminWorkArea` 的颜色、选中标记、渐变保持不变。加载/登录/准备/工作区同一主题源，恢复后只重建主题，不重建 router/页面。
- `AdminSessionFooter`：登出与明暗切换同一 `Row`；登出 `Expanded(PaperButton(expand: true, ...))`，右侧 `PaperButton` 显示“夜间/白天”，两者 `height: 28, autoHeight: true, minTouchTarget: 44`，不启用 cartoon；窄栏 200 下右侧固定、登出占剩余宽度。
- `AdminApp` 不读取 `FieldVisualStyle`/风格键；管理端没有办公/卡通切换，不出现新主题或 `cartoon: true`。不修改 `optimize-admin-web-loading` 的 spec、tasks 或传输优化实现。

### D4：C4 首页全量紧凑与八个月绿墙

- **实测基线**：`AdminShell` 页面标题 36；`AdminHomeView` 首页标题 36、指标数字 56、卡图标容器 44；`AdminNavRail` logo 图标 44、文字列 24/10，实际 logo 行高约 44；2/3≈29.3，常规控件目标 28（不读 logo 源图尺寸，不放大 logo）。任何常规字号不超过标题 36。
- **首页全量缩小**：
  - 首页标题 36 不变；指标数字 56→32；卡图标容器 44→28、图标 22→16；卡标题 14；卡片 padding 16→12、区块间距 24→12；
  - 绿墙卡 padding 20→12，标题 22→18，口径 16→14；日格 27→16，格间距 8→4；月份/星期标签 16→13，且显式 `height: 1.0`；`labelLineHeight = max(16, 13 * textScaler.scale(1))`，每个日格/星期标签行槽取 `max(16, labelLineHeight)`，月份标签带单独取 `labelLineHeight`；字级放大时行槽增高、卡片/页面纵向滚动，不把 13px 文字塞进 16px 格导致裁切或重叠。
  - 只移除 `AdminHomeView.fillHeight` 的纵向 `Expanded` 分支和 `JournalWallCard` 的 `FittedBox(width:960)`；标题行的 `Expanded`、指标卡在整行内的横向 `Expanded`、等宽布局保留。`AdminHomePage` 不再按宽高切换 `fillHeight`，统一 `SingleChildScrollView`；内容超出视口滚动，不撑满、不全局缩放。
  - 指标卡 `AsyncRegion.minHeight: 56→32`；绿墙 `AsyncRegion.minHeight: 200→128`，就绪态改由内容自然高度、不做额外填充；加载、失败、无权限和重试仍正常显示，`AsyncRegion` 不得在 ready 态强撑空白。
  - 操作控件（如“重新读取指标”）视觉高度 28、命中 44；指标卡/绿墙卡/表格/历史表等内容容器不按控件上限压扁。登出按钮继续 `PaperButton(expand: true, ...)`。
- **绿墙窗口**：
  - `AdminHomeController` 以 `greenWallMonths=8` 取代 `greenWallWeeks`（默认 8，测试可配置 1–12）；`greenWallWindowStart()` 用 `DateTime(today.year, today.month - 7, 1)`，`_readJournalWall` 的 end=`businessToday()`；`AdminHomePage`/`AdminHomeView`/`JournalWallCard` 传月份数，不传周数。
  - 不固定 84 天/12 周；8 个自然月最多约 244 天，`JournalWallData.fromRead` 仍按请求起止补零、按周对齐，`isData=false` 的未来占位不计数；最后真实数据日为今天。
  - 移除 `JournalWallCard` 右侧 `range` 容器及“统计范围”“最近X周”文字，只留读图说明、绿墙、图例、空窗口提示；`from/to` 请求、`JournalWallData` 覆盖/重复/负数/越界校验、`JournalReader.range`/数据库日期查询全部保留。
  - 后端 `JournalReader.range` 只校验非空和 start≤end，无上限；`JournalRepository.greenWall` 按 [start,end] 聚合，8 个月约 244 天可直接接受；本 change 不新增后端上限、不改 count/schema。
- **测试定位**：`admin_home_controller_test.dart` 验证 8 个月起止/不造未来；`journal_wall_test.dart` 验证按周对齐与未来占位；`admin_home_page_test.dart` 验证紧凑尺寸、无 FittedBox、无“统计范围”、8 个月请求；`JournalReaderBoundaryTest` 验证 8 个月合法与逆序拒绝。

**跨 change 合并顺序：** A 的 `standard--frontend-visual-style` delta 只修改“员工端风格由程序统一配置”并新增“两端明暗偏好可显式覆盖系统并独立保存”；C **不再修改** `standard--frontend-visual-style`，只新增 `frontend--admin-home`/`frontend--admin-shell` 与人员/合同 delta，因此不存在同名 Requirement 覆盖。C 的 AdminApp 引用 A 已落地的共享明暗 API；实施与 sync 顺序 A → C。A 及 eda68f3b 已提交内容不动。

## Risks / Trade-offs

1. **提醒响应仍是稀疏条目，但新增 kind 字段**：只对即将到期、已到期、无合同、仅停用历史返回条目，响应体不会为每个请求 id 膨胀；旧生成客户端必须同步，否则解析丢 kind 或把新条目当旧字段。
2. **合同查询包含已停用历史**：一次查询取本批全部合同，数据量略增；不逐人查询，仍满足批量。分类器必须只使用当前规则，不能把停用合同当当前合同。
3. **28 高控件较紧**：按钮/输入/选择常规视觉变小，但通过 `minTouchTarget`/`hitSize` 44 保留命中，表格与内容容器不压缩；大字级允许自然增高和滚动，不裁切。若实测 28 仍不可用，应先调整布局而不是放大 logo 或违规缩小网页。
4. **8 个月绿墙较宽**：35 列左右，紧凑 16+4 后约 700 宽，窄屏横向滚动；不通过 FittedBox 缩放整格文字，不生成未来格计数。
5. **删除卡面“统计范围”只改展示**：`from/to` 请求、适配器覆盖校验、`JournalWallData` 校验和后台日期查询/逆序校验全部保留；不能因删 UI 删数据校验。
6. **C 依赖 A**：`VisualBrightnessScope`/controller/store 由 A 落地；A 未合入时 C 的 AdminApp 不能假定这些类型已存在，实施顺序 A 先于 C。
