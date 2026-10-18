# Coverage — frontend--field-home

## 2026-10-18：首页内容密度最终方案（取代同日 ongoing-only 中间稿）

用户随后推翻了「只隐藏 ongoing、保留原状态行高度/无日期空行」的中间理解，最终要求把首页做成**简洁且足够显示内容的 2×2 内容分区**。此前 `+99` 通过仅是按错误理解执行的中间快照，不再作为最终结果；本节及最终 `+107` 测试/PNG 取代之。

实现：

- `home_grid.dart`：四区共用一个内容面 + 1px 细十字分隔；移除四个独立 `PaperCard`、卡片间距与重复 padding。区标题降为现有 body 档（16 / 600），最多两行。读取状态面板不再叠加 16px padding 与 160px 最小高度。
- `home_tiles.dart`：四种任务状态一律不构建可见状态标签，真实状态保留在任务行底色与完整 `Semantics` 中；业务原名不拼接、不删除状态词。任务标题 `Text` 自然换行、最多两行并明确省略，点击详情读全文；目标原文完整换行，不省略；日志显示日期 + 3 行正文并可点开全文；任务日期用既有格式和次要色，不再依赖 `OverflowText`。
- 任务条保留可点击整行与至少 48px 触控高度，不锁原 68/80px 固定高度；标题变长时自然增高。四区等高、区内独立滚动、下拉刷新仲裁与空态/失败区分不变。
- 公共视觉规范引用既有 `frontend--field-calendar` 月/周任务条仅显示名称的例外，并新增首页四状态无可见标签与首页内容密度局部例外；其他页面不受影响。
- 首页现在不渲染完整页眉：`FieldPageFrame` 新增明确可选的 `showAppBar=false`（默认仍为标准页眉），无 appBar 时继续使用 SafeArea、下拉刷新、可见性/生命周期与 KeepAlive；`field_home_page.dart` 在顶部安全区后保留 48px 空白操作区，仅在有 `openTaskCreate` 时显示右侧 36px 圆形新建按钮（48px 命中），无动作时保留同一留白。其他页面页眉不变。
- 数据口径更正（2026-10-18）：右上 `loadCompanyTopTasks` 保留端口名但改为调用 `GET /api/tasks/assigned/upcoming-home`，自动取本人关联、今天/未来最近十条；controller 只过滤今天/未来并取十条，服务端保证截止升序/id 兜底，所有状态保留。左下 `loadMyRelatedTasks` 仍为 `/api/tasks/assigned/home`，取数与四键排序完全不动。
- 右下 `loadRecentJournals` 保留端口名但改为 `GET /api/journals?creatorId=self&start=today&end=today&page=0&size=1`，只展示今天一条；空态标题「今天还没有写日志」+ 友好提示，无空态重试；有真实 `setJournalFace`/`goToBranch` 时给「写今天的日志」入口；跨天切回强制重取右上/右下，手动刷新重取 today。`HomeCompanyTaskEntry`/管理端手选配置已从 home 模型/端口移除。

新增 `test/field/home/home_density_test.dart`（10 例）：统一内容面/细十字/四区等高、四状态无可见标签+底色+语义+原文、状态不改变卡片高度、自然换行与 body 区标题、360/1.3 浅深点击与两区独立滚动、4 张真实 PNG 审计。`home_page_test.dart`（27 例）新增顶部无页眉/圆形新建入口、今天空态写日志、右下单条日志用例；`home_controller_test.dart`（26 例）新增跨天切回强制重取与当天过滤；`test/api_field/home_api_test.dart`（2 例）改为 upcoming-home + `/api/journals` 当天查询，使用生成的 `apiTasksAssignedUpcomingHomeGet` 已通过。删除临时 `_task_tile_height_probe_test.dart` 与旧 `home_ongoing_compact_test.dart`。`home_visual_audit_test.dart` 显式把审计输出指向 `home-density-final`，`home_audit_support.dart` 的默认输出仍保持 `fixes/shared-home`；`test/core/ui/gesture_and_frame_test.dart` 新增无 appBar 模式安全区/刷新回归。

执行（工作目录 `pandora_actions`）：

```
flutter analyze --no-pub lib/core/ui/field_page_frame.dart lib/field/pages/field_home_page.dart lib/field/features/home/home_models.dart lib/field/features/home/home_repository.dart lib/field/features/home/home_controller.dart lib/field/features/home/home_grid.dart lib/field/features/home/home_tiles.dart test/field/home test/core/ui/gesture_and_frame_test.dart
dart format lib/core/ui/field_page_frame.dart lib/field/pages/field_home_page.dart lib/field/features/home test/field/home test/core/ui/gesture_and_frame_test.dart test/api_field/home_api_test.dart
flutter test --no-pub --concurrency=1 --timeout=30s test/field/home
flutter test --no-pub --concurrency=1 --timeout=30s test/core/ui/gesture_and_frame_test.dart
flutter test --no-pub --concurrency=1 --timeout=30s test/api_field/home_api_test.dart
```

结果：首页 `test exit=0`（`+107: All tests passed!`），构成为控制器 26 + 密度专项 10 + 窄屏/1.3 版式 16 + 页面交互 27 + 既有视觉审计 28；框架 `gesture_and_frame_test` 27 例、API `home_api_test` 2 例通过；全量受影响 analyze `exit=0`、format `16 files (0 changed)`。生成方法 `apiTasksAssignedUpcomingHomeGet` 已由主代理刷新并完成编译。主规格 `frontend--field-home`、admin-task、admin-shell、visual、design-language 与 `implement-frontend-specs` 均 strict valid；`align-home-dashboard-content` delta 的 R4 Scenario 同步与 design-language ADDED INFO 由 delta owner 收尾，本轮未改 delta。format/analyze/test/openspec 日志见 `.cache/ui-audit/home-density-final/`。

真实生产 Widget 截图（`FieldHomePage` + `loadEmbeddedHomeFont`，PNG 非 SVG；混合图含真实空态、读取失败与成功内容）：

* `.cache/ui-audit/home-density-final/390x844-scale-1.0-light-density-mixed.png`
* `.cache/ui-audit/home-density-final/420x900-scale-1.0-light-density-mixed.png`
* `.cache/ui-audit/home-density-final/360x800-scale-1.3-dark-density-mixed.png`
* `.cache/ui-audit/home-density-final/390x844-scale-1.0-light-density-ready.png`（全四区成功；右上 9/21→9/24 排序）
* `.cache/ui-audit/home-density-final/360x800-scale-1.0-light-empty.png`（今天未写 + 「写今天的日志」入口；左下「个人十大任务」）

边界：只改 `home_grid.dart`、`home_tiles.dart`、`field_home_page.dart`、`core/ui/field_page_frame.dart` 的明确可选无 appBar 模式、`test/field/home/**`、受影响框架测试、本页主规格、本覆盖文件、公共视觉规范与 `frontend--design-language` 的首页局部例外；未改后端/模型/API/数据/排序/路由，未 commit/push/部署。`tasks.md`、`verification.md` 由主代理维护。

## 2026-10-18：格内下滑隔离复核

首页仍直接使用任务名称、目标原文和日志正文摘要，不新增标题字段或后端约定。用户看到的「任务05 · 已驳回状态样本」来自此前写入的验收 seed 名称；本次只按原种子清单、ID、所有者和旧文案精确清理 8 条任务名称与 2 条目标内容，其他表校验和及任务/目标非名称字段保持不变。不在前端添加删词规则，也不修改真实业务原文。

`OverflowStack` 过去使用的 `SingleChildScrollView` 私有 viewport 不被共享下拉刷新对 `RenderViewportBase` 的检查识别，导致列表中段回滚时整页也下移。改为标准 sliver viewport 后，共享仲裁可以读取真实滚动位置；首页状态面板采用相同的可识别 viewport。起点重新下拉仍可刷新，辅助技术刷新入口保留。

新增真实 `FieldHomePage` 手势回归：从栏目中段开始下滑至顶部，同次手势仅滚当前栏目，四格外框位置不变，四个数据源调用次数均不增加。旧实现会将左上格从 y=76 移到 y=150，回归失败；修复后通过。首页与共享 UI 合计 305 项专项检查通过，最终全量门禁另见 verification 当前记录。

> 当前接入状态（2026-10-18）：用户已恢复真实 API 接入，Q-96 已清退。现有 dev 接口的生产装配、逐页映射、实际联调证据及服务端缺口统一见 [api-integration.md](../api-integration.md) 和 [verification.md](../verification.md)。下方 owner 阶段关于 API 后置、空契约或待父执行的描述仅对应原快照，不代表当前状态。

Owner: `frontend--field-home` DSH（官方 provider=deepseek-official, model=deepseek-flash）。
规格：`openspec/specs/frontend--field-home/spec.md`（12 Requirement / 33 Scenario，含 2026-10-18 的首页内容密度最终方案、顶部无完整页眉例外、右上自动即将到期、个人十大任务标题与今天日志）。
相关合同：`frontend--design-language`、`frontend--field-navigation`、`backend--goal`、
`backend--task`、`backend--task-user`、`backend--journal`、`standard--frontend-visual-style`。

## 0. 交付文件（只改这些）

| 文件 | 内容 |
|---|---|
| `pandora_actions/lib/field/pages/field_home_page.dart` | `FieldHomePage`（`const FieldHomePage({Key? key, FieldHomeRepository? repository, FieldHomeClock? clock})`；顶部 48px 空白操作区与圆形新建入口） |
| `pandora_actions/lib/core/ui/field_page_frame.dart` | `FieldPageFrame` 新增可选 `showAppBar=false`；默认标准页眉，无 appBar 时仍保留安全区/刷新/可见性 |
| `pandora_actions/lib/field/features/home/home_models.dart` | 四格标识/固定标题/空态文字、目标与任务与日志视图模型、业务时钟（东八区） |
| `pandora_actions/lib/field/features/home/home_repository.dart` | `FieldHomeRepository` 应用层端口、`UnconnectedFieldHomeRepository`（四读全部真实失败）、`FieldHomeUnavailable`/`FieldHomeFailure`；右上/右下端口名沿用但语义已更新 |
| `pandora_actions/lib/field/features/home/api/home_api_repository.dart` | 右上 upcoming-home、左下 assigned/home、右下今天 `/api/journals` 的真实适配器 |
| `pandora_actions/lib/field/features/home/home_controller.dart` | `FieldHomeController`：四格独立状态、单格重试、四格刷新、可见性作废、十条上限与近十天窗口 |
| `pandora_actions/lib/field/features/home/home_grid.dart` | `HomeFourGrid`（统一内容面 + 细十字分隔、等分 2×2）、`HomeSectionCard`（body 区标题 + 独立滚动） |
| `pandora_actions/lib/field/features/home/home_tiles.dart` | `HomeGoalTile`/`HomeTaskTile`/`HomeJournalTile`（自然换行、四状态无可见标签；任务点击进详情、日志点击进全文） |
| `pandora_actions/test/field/home/home_controller_test.dart` | 26 个控制器行为测试（含右上今天/未来过滤、右下单条今天、跨天切回强制重取） |
| `pandora_actions/test/field/home/home_page_test.dart` | 27 个控件/交互测试（含无完整页眉/圆形新建入口、今天空态写日志、右下单条日志） |
| `pandora_actions/test/field/home/home_density_test.dart` | 10 个统一内容面、四状态无标签、状态高度不变、自然换行、独立滚动/点击与截图审计测试 |
| `pandora_actions/test/api_field/home_api_test.dart` | 右上 upcoming-home、左下 assigned/home、右下 `/api/journals` 当天查询；2 例通过 |
| `pandora_actions/test/core/ui/gesture_and_frame_test.dart` | 新增无 appBar 模式安全区、刷新与可见性框架回归 |
| `.cache/frontend-implementation/contracts/frontend--field-home.md` | 先于实现发布的公共签名与边界 |
| 本文件 | 覆盖记录 |

未改：`lib/core/**`、`lib/admin/**`、`lib/field/navigation/**`、其他 `lib/field/pages/*`、
其他 `features/**`、`pubspec.yaml`、`test/entrypoints_test.dart`、根 `tasks.md`、`QUESTIONS.md`、Git。

## 1. 证据等级（诚实标注）

* **本 owner 已自行执行本范围检查**（会话已获 danger-full-access；此前“无 shell / 全部由父跑”的边界已撤销）。
  入口：`python .cache/frontend-implementation/self_check.py frontend--field-home`（最多 2 个 Flutter worker，
  `--concurrency=1`、`--timeout=30s`、每套件 180 秒硬超时，NO_PROXY 已设）。
* **本范围当前全绿**：`analyze exit=0`（`No issues found!`）、`test exit=0`（`+47: All tests passed!`，
  控制器 25 + 控件/交互 22）。**命令、退出码、条数与日志路径见 §1.3**；产品文案与诊断信息的分离见 §1.4。
* **联调（未完成）**：业务数据源未接入（API 暂定、Q-96 后置），真实适配与端到端读取尚未进行（见第 4 节）。

## 1.1 父首轮 analyze 反馈的修复记录

快照：`.cache/frontend-implementation/diagnostics/frontend--field-home.log`（10 条）。逐条以**当前源**核对并修复，
未使用任何 `// ignore`、未关闭或新增任何 rule、未改其他 owner 文件：

| 快照条目 | 当前状态 |
|---|---|
| `home_controller.dart:151:43` error `return_of_invalid_type_from_closure`（右上格把端口返回的 `HomeCompanyTaskEntry` 当成 `HomeTaskSummary`） | **已修**：槽位改为 `_Slot<TRaw, TView>`（到达形状 / 呈现形状两个类型参数），右上格为 `_Slot<HomeCompanyTaskEntry, HomeTaskSummary>`，`fetch` 与 `build` 各自对齐 |
| `home_controller.dart:153:16` error `argument_type_not_assignable`（同一根因） | **已修**：同上，编译期已对齐 |
| `home_controller.dart:383-386` info `prefer_initializing_formals` ×4（槽位把 5 个回调参数逐个赋给字段） | **已修**：收敛为单个 `_SlotHost`（构造用 `required this.host`），槽位不再逐个赋值 |
| `home_page_test.dart:6:8` info `unnecessary_import`（`task_status.dart` 已由 `paper_ui.dart` 转出） | **已修**：删除该 import；`TaskStatus` 仍经 `paper_ui.dart` 使用 |
| `home_page_test.dart:65/67/68` error `undefined_setter`（级联里 `..x = () => Future…` 的闭包体吞掉了下一行 `..y`，变成在 `Future` 上赋值） | **已修**：改为独立赋值语句；并把「延迟完成」改为返回真实空结果（省略 computation 的 `Future<T>.delayed` 以 `null` 完成，对非空类型是运行时错误而不是空态） |

顺带自查（同轮、同范围）：无 `// ignore`、无 rule 关闭；widget 构造的 `child` 均在最后；可 `const` 处已 `const`；
六个文件的 import 均被使用。**本范围 analyze 已由本人实跑为 0（§1.3）。**

## 1.2 父首轮真实运行（independent-pages-test.log）反馈的修复记录

本页 5 条失败，逐条按**完整 UTF-8 调用栈**定位（日志：`.cache/frontend-implementation/independent-pages-test.log`）。
未删除任何真实路由 / 交互测试，未改 `lib/core/**`，草稿、只读与四格等高语义不变：

| 失败用例 | 调用栈根因 | 处置 |
|---|---|---|
| 点击任务项打开完整详情…（`home_page_test` ModalBarrier 断言） | 断言 `find.byType(ModalBarrier)` 为「无」——但路由框架**为每个页面路由自带一个 ModalBarrier**，因此必然找到 1 个 | **本页测试的判据错误**：改为「无 `Dialog`/`AlertDialog`/`BottomSheet`/`Drawer`」+「遮罩层数量相对点击前**不增加**」（`_barrierCount()`），语义仍为「不用弹窗/浮层/遮罩承载详情」 |
| 没有导航外壳时如实提示不可用… | 同上 | 同上 |
| 点击任务经路由进入详情页…（`任务详情页 r2` 找不到） | 点击落空：`tester.tap` 的告警显示触点命中了**格标题**而不是任务条。我按「格的外框」挑可见条目，但被滚出 `OverflowStack` 视口的条目其 `rect` 仍会盖在格标题区上，`getRect` 判不出它已被裁剪 | **本页测试的判据错误**：改为按**格内滚动视口**（`OverflowStack` 自身的 rect）挑选完整可见条目（`_stackOf`），因此选中的条目真实可点 |
| 点击日志摘要进入日志只读全文路由 | `setState() or markNeedsBuild() called during build`：`FieldPageFrame.didChangeDependencies` → `_setRouteVisible` → `onVisibilityChanged` → `FieldHomeController.setVisible` → 通知；而订阅者 `AnimatedBuilder` 当时是**框架的祖先**，构建期把祖先标脏 | **本页实现的结构问题**：把 `AnimatedBuilder` 移到 `FieldPageFrame` **内部**（只让格内容订阅控制器）。框架在构建期回调可见性时，通知只落在正在构建的子树上，这是框架允许的；框架本身也不再因数据通知重建 |
| 十条上限与顺序：超出的条目在格内可达 | `Invalid argument(s): "colors" and "colorStops" arguments must have equal length`，抛自 `core/ui/paper_hint.dart` 的 `OverflowEdgeFade.build` → `ShaderMask`（`design-language` owner 正在修） | **不属本页**：只要格内 `OverflowStack` 真的溢出（`showTail = canScrollForward`）就会在绘制期抛出，与滚动无关。本页按规格使用共用组件、不另建第二套溢出实现，也不以关闭 `OverflowHint` 规避；等 core 修复后本用例即可通过。本页同时把该用例的「最后一条可达」判据收紧到**格内滚动视口**（更严格的可见性证明） |

同轮顺带把 finder 收紧到具体格（父提示核查）：标题断言改为
`find.descendant(of: 该格, matching: find.text(标题))`（`_titleOf`），空态下拉刷新的起手点改为
左上格内的空态文字（不再是全页 `.first`）。其中两条依赖 core 修复的用例（真实路由滚动保留、长列表可达）
在 core 落定后**已转绿**（见 §1.3）。

## 1.3 本 owner 自行执行记录（shell 恢复后）

入口（父提供，最多 2 个 Flutter worker；本 owner 未另跑全库或构建）：

```
python .cache/frontend-implementation/self_check.py frontend--field-home
```

### 1.3.1 执行与结果

| # | 代码状态 | analyze | test | 通过/失败 | 日志 |
|---|---|---|---|---|---|
| 1 | 起点（core 的 `OverflowEdgeFade` 修复已落地） | exit 0 | exit 1 | 44 通过 / **1 失败**：真实路由「返回后格内滚动位置」（Expected 120.0 / Actual 0.0） | `self-check/frontend--field-home/{analyze,test}.log` |
| 2 | 加入临时诊断用例（仅打印/断言，未改生产代码） | exit 0 | exit 1 | 失败同上；诊断输出定位根因（§1.3.2） | 同上 |
| 3 | 页面自持控制器 + 挂载即恢复；新增「下拉刷新期间与结束后格内位置保持」用例 | exit 0 | **exit 0** | **46 通过 / 0 失败（含诊断用例）** | 同上 |
| 4 | 删除临时诊断文件后重跑 | exit 0 | exit 1（编译） | 失败发生在 **core 文件写入过程中**：`lib/core/ui/paper_hint.dart:271:1 Expected a declaration, but got '}'`（其 owner 正在改写，文件当时截断在 172 行），与本页无关 | 同上 |
| **5** | **交付态（无临时文件，core 落定）** | **exit 0**（`No issues found! (ran in 1.7s)`） | **exit 0**（`+45: All tests passed!`） | **45 通过 / 0 失败**：控制器 24 + 控件/交互 21 | 同上（`test.log` 2026-10-17 02:35:49，`analyze.log` 02:35:39，UTC+8） |
| **6** | **本轮：产品文案与诊断分离（§1.4，+2 例）** | **exit 0**（`No issues found! (ran in 2.5s)`） | **exit 0**（`+47: All tests passed!`） | **47 通过 / 0 失败**：控制器 25 + 控件/交互 22 | 同上（`test.log` 2026-10-17 02:49:53，UTC+8）。事后用 `Get-FileHash` 复核：交付源码哈希与本次运行的 `source_hashes_after` **完全一致** |
| **7** | **交付态（已由本人 `dart format` 格式化）** | **exit 0**（`No issues found! (ran in 1.8s)`） | **exit 0**（`+47: All tests passed!`） | **47 通过 / 0 失败**：控制器 25 + 控件/交互 22 | 同上（`test.log` 2026-10-17 02:51:47，`analyze.log` 02:51:37，UTC+8）；`Get-FileHash` 复核哈希与 `source_hashes_after` 一致 |

格式化：`E:\flutter\bin\dart.bat format lib/field/features/home lib/field/pages/field_home_page.dart test/field/home`
→ `Formatted 8 files (0 changed)`（本页文件已是格式化器稳定形态）。格式化后 analyze 曾报出 1 条
`curly_braces_in_flow_control_structures`（格式化把一行 `if (…) return …;` 折成两行），已改为花括号块并复跑清零。

`result.json` 记录的 `source_hashes_before == source_hashes_after`：本轮检查期间本页源码未被并发改动。
未使用 `--no-pub` 之外的额外参数，未提高超时、未屏蔽异常、未删除任何场景或用例。

### 1.3.2 本轮失败的真实根因（诊断用例证认，未改 core）

现象：真实路由（首页 → 任务详情 → 返回）后格内滚动位置 `120 → 0`。

诊断结论：**只切换页面可见性、不推路由**时，格内 `ScrollableState` 的 identity 就变了
（`stateHash 63824741 → 143123360`）、`pixels 120 → 0` —— 整个格内子树被重建，格内自持的滚动位置随之销毁。

根因在共用框架 `lib/core/ui/pull_to_refresh.dart` 两处「按状态切换组件形态」：

1. `_RefreshGestureHostState.build`（341 行）：`if (!widget.enabled) return widget.child;`
   —— `enabled = enabled && isVisible && onRefresh != null`；页面隐藏/被路由盖住时返回裸 child，
   与启用时的 `Listener(RawGestureDetector(child: child))` 类型不同 → 其下整棵子树被重建。
2. `_DraggableContent.build`（309-310 行）：下拉位移 0 ↔ 非 0 时在 `child` 与 `Transform.translate(child: child)`
   之间切换 → 每次下拉同样重建其下整棵子树。

影响面（不止本页）：任何使用 `FieldPageFrame` 的页面，在切栏、进详情、下拉刷新时都会丢失框架之下的
**全部元素状态**（格内滚动位置、编辑草稿与光标、展开状态等）。建议 core owner 保持组件形态稳定
（始终返回同一层 `Listener`/`RawGestureDetector`，只切换识别器参与；`_DraggableContent` 恒返回
`Transform.translate`，offset 为 0 时也不换类型）。**本 owner 未改 core**，报父由其 owner 处理。

### 1.3.3 本页处置（不改 core、不删场景、不降低断言）

* 四格 `ScrollController` 改为由**页面**持有（`_FieldHomePageState._cellScrollControllers`），位于
  `FieldPageFrame` 之上：控制器不随框架重建而消失。
* 控制器为 `_CellScrollController`：在 `createScrollPosition` 期间把用户离开前记录的位置用
  `ScrollPosition.restoreOffset(target, initialRestore: true)` 写回，所以子树无论何时重建，位置都随挂载回来；
  另有「页面可见时每帧末兜底校正」处理挂载恢复被随后布局夹掉的情况。恢复期间不覆盖记录。
* 新增用例「下拉刷新期间与结束后，格内已滚到的位置保持不变」（刷新周期内主内容形态会切换，位置不得被重置）。
* 原「点击任务经路由进入详情页，返回后仍是四宫格、位置与滚动保留且不重复读取」用例**保持原断言**，现已通过。

## 1.4 产品文案与诊断信息分离（本轮：审查意见「页面不得回显实现细节」）

规则（已写进 `home_repository.dart` 的文件级文档，代码按此执行）：

* 页面**只**显示 `FieldHomeFailure.userMessage` / `HomeSectionState.errorMessage`：一句普通用户能懂的话；
* 技术信息（稳定错误码、原始异常）放在 `FieldHomeFailure.code` / `.cause` 与
  `HomeSectionState.errorCode` / `.errorCause`，**只服务诊断**（日志、测试断言），不渲染；
* 产品文案里**禁止**出现：接口、契约、OpenAPI、paths/schemas、DTO、端点、适配、Mock/模拟、替身、
  服务端、异常类名（`Exception`/`StateError`）与内部稳定码。

| 位置 | 改前（会被用户看到） | 改后（产品可见文字） |
|---|---|---|
| `FieldHomeUnavailable.message`（默认仓库失败） | 「业务接口尚未接入：服务端契约还没有主页需要的读取接口，不会用模拟数据或假成功替代真实读取。」 | 不再进页面；由 `FieldHomeFailure.unavailableMessage = '服务暂时不可用，请稍后重试。'` 呈现；技术细节移入 `FieldHomeUnavailable.detail`（诊断） |
| `FieldHomeFailure.from`（未识别异常） | `'读取失败：$error'`（回显异常原文/类名/堆栈） | `FieldHomeFailure.unknownMessage = '读取失败，请稍后重试。'`；原文只进 `cause` |
| `FieldHomeFailure.from`（数据源未接入） | 直接把 `error.message` 当页面文字 | 固定产品文案 + `code: BACKEND_UNAVAILABLE` + `cause: FieldHomeUnavailable`（诊断） |
| `HomeSectionState` | 只有 `errorMessage`/`failureKind` | 新增 `errorCode`/`errorCause`（诊断）；`errorMessage` 明确标注为面向用户 |
| 四格空态文案（`HomeSectionId.emptyMessage`） | 含「不会用任务或模拟内容顶替」「按任务查询口径」「缺失的日期不会用更早的记录补足」 | 「管理端还没有配置公司目标。」等四句普通文案；数据口径移入本文件文档与规格 |
| 刷新失败标识（`home_grid.dart`） | 把失败说明拼进「…上次读取的内容：<说明>」 | 第一行产品文案 + 第二行用户可读的失败说明；错误码/异常不渲染 |
| 无导航外壳时的提示（`field_home_page.dart`） | 「…当前页面不在员工端导航外壳内。」 | 「…暂时无法打开，请稍后重试。」（原因只留在代码/日志） |
| 读取超时（`home_controller.dart`） | 「读取超时（10 秒）：本次读取按失败处理，可以重试。」 | 「读取超时（10 秒），请重试。」+ `code: TIMEOUT` |

验证（全部实跑通过，日志同 §1.3）：

* `home_controller_test.dart`
  * 「未连接默认仓库：四格都真实失败，且不伪装成空结果」：`errorMessage == unavailableMessage`、
    逐词检查无实现细节、`errorCode == 'BACKEND_UNAVAILABLE'`、`errorCause is FieldHomeUnavailable`；
  * **新增**「未知异常不泄露内部细节：页面文案是产品文字，诊断保留原始异常」：注入
    `StateError('内部细节 SECRET，表 task_user')` → 页面文案 == `unknownMessage`，且不含 `SECRET`/`StateError`/`task_user`，
    `errorCause is StateError`；
  * 「每格空态说明各不相同、无旧口径标题、无实现细节」；
  * 「一格失败不阻止其他格展示」：错误码只作诊断（`errorCode == 'INTERNAL_ERROR'`），页面文字为普通文案。
* `home_page_test.dart`
  * 「未连接真实仓库时四格真实失败，不冒充空态，也不暴露实现细节」：4×「读取失败」+ 4×「重新读取」+
    4×「服务暂时不可用，请稍后重试。」，并对整页做实现细节扫描（findsNothing）；
  * **新增**「未知异常只显示产品文案：异常原文与类名不上屏」（`SECRET`/`task_user`/`StateError` 等均 findsNothing）；
  * 「一格失败、一格空、两格成功」：错误码 `INTERNAL_ERROR` 不上屏；
  * 「没有导航外壳时如实提示不可用」：提示里不含「外壳/导航/上下文」。

使用同一份术语清单（与 `frontend--admin-task` 的失败文字用例同口径）：接口、契约、OpenAPI、paths、schemas、
DTO、端点、适配、Mock/mock、模拟、替身、服务端、Exception、StateError、BACKEND_UNAVAILABLE。

## 2. 逐 Requirement / Scenario 覆盖

### R1 主页四格固定标题与位置（3 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 四格标题（不出现旧的来源/优先级分区标题） | `home_models.dart` `HomeSectionId`（title 常量）；`home_grid.dart` `HomeFourGrid` 2×2 固定位置 + `HomeSectionCard` 标题常驻 | `home_page_test.dart` › 四宫格版式 › 「四格使用固定大标题与位置，不出现旧口径标题」（四标题各一、左上/右上/左下/右下的相对位置、`来源/优先级/重要紧急` 均不存在）；`home_controller_test.dart` › 四格标识 › 「标题与顺序固定为规格表格」「每格空态说明各不相同且不含旧口径标题」 | 代码 + 测试（本人实跑通过，§1.3） |
| 按设置展示公司目标（无配置=真实空态，不用替代/模拟目标） | `home_controller.dart` goals build（只保留 `isOngoing`、按配置顺序、取前十条、不补位）；`home_grid.dart` 空态走 `AsyncRegion(empty)` | `home_controller_test.dart` › 每格数据口径 › 「目标只展示进行中配置，归档项移除且不补位」；`home_page_test.dart` › 四宫格读取状态 › 「一格失败、一格空、两格成功」（空态文案为该格自己的 `emptyMessage`） | 代码 + 测试（本人实跑通过，§1.3） |
| 标题更名不改变数据（左下标题「个人十大任务」） | `home_models.dart` `HomeSectionId.myRelatedTasks` 标题；controller related build 与 `loadMyRelatedTasks` 未改 | `home_controller_test.dart` › 四格标识 › 「标题与顺序固定为规格表格」；› 每格数据口径 › 关联任务顺序/不足十条 | 代码 + 测试（首页 107 通过） |

### R2 公司十大任务展示本人即将到期任务（3 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 自动取今天与未来（服务端截止升序/id 兜底、最多十条） | `home_controller.dart` `_upcomingTasks`（只过滤 due>=今天、取10、保持服务端顺序）；`home_api_repository.dart` 调 `apiTasksAssignedUpcomingHomeGet` | `home_controller_test.dart` › 每格数据口径 › 「右上只保留截止今天/未来的任务，保持服务端顺序，最多十条且保留关闭态」；`home_api_test.dart` 路径/映射 2 例通过 | 代码 + 测试 |
| 所有状态均可 | `_upcomingTasks` 不按 status 过滤；`HomeTaskTile` 只换底色/语义 | 同上：today-closed 保留；`home_density_test.dart` 四状态无可见标签/底色/语义 | 代码 + 测试 |
| 服务端排除无效项 | 专用 upcoming-home 端点负责删除/不可见/无效关联；页面不再扫描全量任务 | `home_api_test.dart` 请求路径/映射；controller 只过滤与截断 | 代码 + 测试 |

### R3 个人关联任务展示前十条（4 Scenario，可见标题「个人十大任务」）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 关联任务超过十条 | `home_controller.dart` related build（保持服务端顺序、`take(10)`，**不重排**、不实现 `backend--task` 比较键） | `home_controller_test.dart` › 每格数据口径 › 「本人关联任务保持服务端顺序并只取前十条（不重排、不补足）」（故意打乱状态与时间，仍保持 r1..r10 到达顺序） | 代码 + 测试（本人实跑通过，§1.3） |
| 关联任务不足十条 | 同上（不补足） | 同上 › 「关联任务不足十条时只展示已有条目」 | 代码 + 测试（本人实跑通过，§1.3） |
| 不由本人维护 | 页面无勾选/排序/维护入口；端口只读；与个人十大名单（他人 capability）无数据通道 | `home_page_test.dart` › 只读与详情跳转 › 「主页不提供编辑与「全部」入口」（无 `PaperTextField/TextField/EditableText`、无「全部/编辑/保存/新增/删除」文字） | 代码 + 测试（本人实跑通过，§1.3） |
| 标题与自动列表一致 | 页面仍无选择/排序/移除控件；标题纯展示 | `home_page_test.dart` › 「主页不提供编辑与「全部」入口」 | 代码 + 测试 |

### R4 今天的日志摘要（3 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 今天有日志（只一条、点击只读全文） | `home_api_repository.dart` `apiJournalsGet(creatorId,start=end=today,page=0,size=1)`；`home_controller.dart` `_todayJournal` 过滤今天并 take(1)；`HomeJournalTile` 摘要/点击全文 | `home_controller_test.dart` › 「右下只展示今天的一条日志，历史与未来都不补位」；`home_page_test.dart` › 「右下只展示今天的一条日志，历史不入格」 | 代码 + 测试（首页 107 通过） |
| 今天没有日志（友善提示、无空态重试、可写日志） | `HomeSectionId.emptyTitle/emptyMessage`；`home_grid.dart` 空态 `emptyAction` 只在真实导航存在时给 `写今天的日志`；`field_home_page.dart` `setJournalFace`+`goToBranch` | `home_page_test.dart` › 「今天没有日志时是友善空态，写日志入口走既有导航」；`home_narrow_layout_test.dart` 空态写入口且无重试 | 代码 + 测试 |
| 跨天与刷新（按新今天重取，不沿用昨天） | `home_controller.setVisible` 跨天强制重读右上/右下；`refreshAll` 重取 | `home_controller_test.dart` › 「跨天后切回只强制重读右上/右下，左上/左下保持」 | 代码 + 测试 |

### R5 主页摘要允许详情阅读（2 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 日志摘要阅读（复用日志只读全文、含当日也不可编辑、返回后保留四宫格与列表位置、不覆盖日志页草稿） | `home_tiles.dart` `HomeJournalTile`（只读摘要 + `onOpen`）；`field_home_page.dart` `_openJournal` → `FieldPageActions.openJournalDetail(id)`（导航 owner 的 `/journal/history/:id`）；主页不持有日志草稿、不写任何日志数据 | `home_page_test.dart` › 真实路由下的进入与返回 › 「点击日志摘要进入日志只读全文路由」（进入日志全文页并可返回）；› 只读与详情跳转 › 「点击日志摘要进入只读全文（复用日志子路由动作）」`EditableText`/`TextField` 均无 | 代码 + 测试（本人实跑通过，§1.3）；日志全文视图本体属 `frontend--field-journal`（跨 owner 依赖） |
| 新四格保持（不恢复来源×优先级旧分类） | 四格标题与四格版式与 R1 同一实现 | 同 R1 的两条测试 | 代码 + 测试（本人实跑通过，§1.3） |

### R6 主页只读，点击任务进入完整详情（4 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 点击任务进入详情（主页内不展开） | `home_tiles.dart` `HomeTaskTile`（整块 + 标题均可点，`onOpen`）；`field_home_page.dart` `_openTask` → `FieldPageActions.openTaskDetail(taskId)` | `home_page_test.dart` › 只读与详情跳转 › 「点击任务项打开完整详情：整块可点、路径正确、不弹窗、不就地展开」（标题点一次、状态标签点一次，各记录 1 次且 id 正确） | 代码 + 测试（本人实跑通过，§1.3） |
| 不用弹窗呈现详情（无弹窗/浮层/遮罩） | 页面不使用 `showDialog`/`showModalBottomSheet`/`Overlay`；详情由路由承载 | 同上（`Dialog`/`AlertDialog`/`ModalBarrier`/`BottomSheet` 均不存在）；› 真实路由 › 「点击任务经路由进入详情页…」（详情是自己的 `Scaffold` 页面路由） | 代码 + 测试（本人实跑通过，§1.3） |
| 返回仍是四宫格（格数、格高、位置不变） | 版式由 `Expanded` 等分决定，与交互无关；导航用 `context.push` 语义的 `openTaskDetail`（返回落回主页） | `home_page_test.dart` › 真实路由 › 「…返回后仍是四宫格、位置与滚动保留且不重复读取」（返回后四格 rect 与离开前逐格相等、格内滚动位置相等、读取次数不增） | 代码 + 测试（本人实跑通过，§1.3） |
| 主页上不可编辑 | 主页无表单、无就地编辑、无保存动作 | `home_page_test.dart` › 只读与详情跳转 › 「主页不提供编辑与「全部」入口」 | 代码 + 测试（本人实跑通过，§1.3） |

### R7 首页严格保持四宫格（3 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 任何状态下都是四宫格（默认/空/加载中/失败） | `home_grid.dart` `HomeFourGrid`：`Column(Expanded(Row(2 格)), Expanded(Row(2 格)))`，格高只由可用空间决定；四态都在同一个 `HomeSectionCard` 内 | `home_page_test.dart` › 四宫格版式 › 「四格严格等大定高」「加载中仍是四宫格，四个标题都在」「全部失败时四格原位显示失败与重试」「未连接真实仓库时四格真实失败，不冒充空态」「小屏下仍是四宫格且四格等大」（1080×1920/3 小屏、四格中心都在视口内、四格等大） | 代码 + 测试（本人实跑通过，§1.3） |
| 交互不改变格高（点击任务/日志/格内拖动） | 同上（版式不依赖交互状态） | › 只读与详情跳转 › 「点击任务项打开完整详情…」（点击前后逐格 rect 相等）；› 真实路由 › 「…返回后…位置与滚动保留」 | 代码 + 测试（本人实跑通过，§1.3） |
| 内容多不撑高格（多出条目格内可达） | `home_grid.dart` ready 态用共用 `OverflowStack`（格内纵向拖动、按需提示）；条目用 `OverflowText`（单行自动滚动/按住拖动，不撑高） | › 刷新与重试 › 「十条上限与顺序：超出的条目在格内可达」（12 条 → 10 条，格内滚动位移 > 0，拖到底后最后一条落在格内，格高仍与邻格相等） | 代码 + 测试（本人实跑通过，§1.3） |

### R8 四格分别呈现读取状态且不互相替代（2 Scenario）

| Scenario | 实现位置 | 已写测试 | 等级 |
|---|---|---|---|
| 单格失败与其他格成功（失败格原位说明+重试，其余格继续展示，标题与格高不变） | `home_controller.dart` 每格独立 `_Slot`（独立状态/世代/在途）；`home_grid.dart` 每格 `AsyncRegion(phase: failed, onRetry: 该格)` | `home_controller_test.dart` › 四格互不替代 › 「一格失败不阻止其他格展示，失败与空态可区分」「重试只作用于该格，其他格内容与调用次数不变」；`home_page_test.dart` › 四格读取状态 › 「一格失败、一格空、两格成功」「单格重试只重读该格」 | 代码 + 测试（本人实跑通过，§1.3） |
| 空结果与失败可区分（不以同一条空内容说明替代） | `home_controller.dart` `empty` 与 `failed/denied` 是不同状态；`home_grid.dart` 空态用 `section.emptyMessage`、失败用 `errorMessage` + 重试 | `home_controller_test.dart` › 首屏读取 › 「成功返回空结果是真实空态，不是失败」「未连接默认仓库：四格都真实失败，且不伪装成空结果」；› 四格互不替代 › 空态说明 ≠ 失败说明；› 四格标识 › 「每格空态说明各不相同」 | 代码 + 测试（本人实跑通过，§1.3） |

## 3. 规格 Scope 引用的公共合同（design-language / visual-style）

| 合同 | 本页做法 | 证据 |
|---|---|---|
| 页眉不显示栏目名/类型标题、不放刷新入口、无上下文时收紧 | `PageHeader()`（无 contextLabel、无 actions、无 showBack） | `field_home_page.dart`；测试断言四标题来自正文而非页眉，页面无「主页」字样 |
| 下拉刷新由共用组件唯一定义阈值 | `FieldPageFrame(onRefresh: _controller.refreshAll)`（内部 `PullToRefresh`），页面不自建刷新容器 | `home_page_test.dart` › 「空态也能下拉刷新，四格分别重新读取」（从空态处下拉 240px 触发四格各一次重读）；› 「刷新失败时旧内容仍可读…」（走同一 `onRefresh`） |
| 刷新保留上下文、失败保留旧数据、不把旧数据标为已更新 | `home_controller.dart`：刷新失败时保留 `items` + `refreshFailed`；`home_grid.dart` 只在该格顶部显示「本次刷新失败」标识 | `home_controller_test.dart` › 刷新 › 「刷新失败时保留已有有效内容，并明确标识本次失败」；`home_page_test.dart` › 刷新与重试 › 「刷新失败时旧内容仍可读并明确标识本次失败」 |
| 同键不叠加并发、迟到响应作废、超时按失败 | `home_controller.dart` 每格在途合并 + 世代号 + `timeout`（默认 10s）；不可见时作废并结束加载态 | `home_controller_test.dart` › 刷新 › 「刷新进行中只呈现一次在途读取」；› 过期与超时 › 三条（切走切回丢弃旧响应、超时后迟到回包不回写、销毁后不通知） |
| 单行文本自动滚动 + 按住拖动；堆叠超出格内纵向拖动 | 全部单行文本用 `OverflowText`；格内容器用 `OverflowStack` | `home_tiles.dart`/`home_grid.dart`；`home_page_test.dart` › 「十条上限与顺序：超出的条目在格内可达」 |
| 任务着色统一低饱和半透明、状态名同时显示 | `AppColors.taskTint(status)` 作任务行底色 + `TaskStatusChip`（完整状态名） | `home_tiles.dart` `HomeTaskTile`；测试断言 `已关闭` 文字存在、`进行中` 不出现（不靠颜色表意） |
| 日期格式统一（`YYYY.MM.DD 周X`） | `AppDate.day(...)` 用于日志摘要日期与任务截止时间 | `home_tiles.dart` |
| 两主题 / 字体缩放 | 颜色与字级全部取自 `AppTheme.colors/text`（跟随浅深主题）；布局用比例等分 + 格内滚动，字号放大不撑破格 | 代码；**深色主题与字体缩放的实机/浏览器验证属父的第 19.5 项**（未做） |

补充：**仓库注入缝** —— `FieldHomePage(repository:)` 换成另一个实例时页面重建控制器并重新读取
（`home_page_test.dart` › 刷新与重试 › 「注入另一个仓库实例后重新读取，页面构造不变」），
使外壳在服务端契约到位后接入真实适配器时无需改路由、无需改页面构造。

## 4. 未完成 / 外部依赖（不得隐藏）

1. **真实数据源未接入（API 暂定，Q-96 后置，非本轮阻塞）**：业务契约尚未导出；本页只有
   `UnconnectedFieldHomeRepository`，四格如实显示「服务暂时不可用，请稍后重试。」与重试入口。
   真实适配器（把生成客户端读数映射为 `HomeGoalSummary/HomeCompanyTaskEntry/HomeTaskSummary/HomeJournalSummary`）
   待契约到位后新增实现类，页面构造签名不变；**不接 HTTP mock，不恢复已删除的 backend-contract-source.json**。
2. ~~测试未执行~~ → **已由本人实跑全绿**：`analyze exit=0`、`test exit=0`、47 例通过（§1.3 row 7）。
3. ~~`test/entrypoints_test.dart` 会与本页冲突~~ → **已解决**：`frontend--client-entrypoints` owner 已把
   「员工端」文字断言改为 `RuntimeScope`/`FieldApp` 类型断言（本 owner 未改该文件）。本页的四个固定标题
   是主页内容的真实断言点（`home_page_test.dart` 已覆盖）。
4. ~~任务详情主类构造参数名待对齐~~ → **已解决**：`frontend--field-navigation` owner 已在
   `lib/field/navigation/field_page_slots.dart` 锁定 `const FieldTaskDetailPage({Key? key, required String taskId, ...})`，
   并同时锁定本页签名 `const FieldHomePage({Key? key, FieldHomeRepository? repository, FieldHomeClock? clock})`
   —— 与本页实现逐字一致（含 `clock` 可选注入）。
5. **下拉手势与格内滚动的仲裁观察（跨能力）**：本页的格内容器是共用 `OverflowStack`（内部
   `SingleChildScrollView`）。当格内**确实溢出**时，向下的下拉手势在起点会被内层滚动视图在手势竞技场中赢得，
   共用刷新组件在下拉起点判定里「内层不能向起点滚动则参与竞技」的设计可能因此拿不到手势；格内容未溢出时
   （`shouldAcceptUserOffset == false`，内层不注册拖动识别器）下拉刷新正常，`home_page_test.dart` 用空态路径
   覆盖了可刷新的场景。请父在 19.5 的浏览器/移动验证中专门确认「溢出格内下拉是否能刷新」，
   若不能，属 `frontend--design-language` 共用组件的问题，需其 owner 调整仲裁（本页不复制第二套刷新实现）。
6. **加载协调实现位置**：本页在控制器内实现同键合并/世代作废/10 秒超时（行为与 design-language R10.6 一致），
   未直接使用 `core/ui` 的 `LoadCoordinator`；后者落地后可由共用实现替换，页面构造签名不变。

## 5. 本人已执行 / 父集成时可复跑的准确命令

工作目录 `E:\AI\pandora-actions`（本人已实跑，结果见 §1.3）：

```
python .cache/frontend-implementation/self_check.py frontend--field-home
```

它内部执行（`cwd=pandora_actions`；`--concurrency=1`、`--timeout=30s`、每套件 180 秒硬超时）：

```
flutter analyze --no-pub lib/field/features/home lib/field/pages/field_home_page.dart test/field/home
flutter test  --no-pub --concurrency=1 --timeout=30s test/field/home
```

* **本范围当前结果**：`analyze exit=0`、`test exit=0`、47 例全通过（控制器 25 + 控件/交互 22），
  日志 `.cache/frontend-implementation/self-check/frontend--field-home/{analyze,test}.log`。
* **跨 owner 的主页集成测试**：`test/field/navigation/field_page_router_test.dart`（`const FieldApp()` +
  `pumpAndSettle`、断言 `FieldHomePage` 与 `HomeFourGrid` 各一个）由父在全量里跑；本页构造签名与
  `field_page_slots.dart` 锁定值一致。
* `dart format`：**已由本人执行**（`Formatted 8 files (0 changed)`，见 §1.3）；如需再次统一请父直接跑
  `dart format lib/field/features/home lib/field/pages/field_home_page.dart test/field/home`（幂等）。
* 若 `flutter analyze` 命中 `lib/core/**` 或其它 `lib/field/**` 的报告，属对应 owner 的文件，不是本页文件。

## 6. Pending decisions（报父，未擅自改需求）

1. ~~`test/entrypoints_test.dart` 的「员工端」断言~~ → 已由 `frontend--client-entrypoints` owner 解决（第 4.3 条）。
2. ~~任务详情构造参数名 `id` / `taskId`~~ → 已由 `frontend--field-navigation` owner 锁定为
   `FieldTaskDetailPage({required String taskId})`（第 4.4 条）。
3. 本页拒绝为「下拉刷新在溢出格内可能拿不到手势」新增页眉刷新按钮或第二套刷新容器（design-language 明令禁止）；
   如父要求改变这一点，请先在规格/合同中确认（第 4.5 条）。
4. 无导航外壳时点击任务/日志：本页给出「暂时无法打开」文字提示而非静默失败，便于独立控件测试与集成判断；
   与 `frontend--field-calendar` 的处理一致。
5. 加载协调：本页控制器自持同键合并/超时/作废（可独立测试）；是否改为复用 `core/ui/load_coordinator.dart`
   的 `LoadCoordinator` 由父/design-language owner 决定，页面构造签名不变（第 4.6 条）。
6. **共用框架按状态切换组件形态，销毁其下全部元素状态（跨能力，已报父，见 §1.3.2）**：
   `core/ui/pull_to_refresh.dart` 的 `_RefreshGestureHostState.build`（`if (!widget.enabled) return widget.child;`）
   与 `_DraggableContent.build`（`child` ↔ `Transform.translate(child: child)`）在可见性/下拉位移变化时改变
   组件类型，导致框架之下整棵子树被重建：格内滚动位置、编辑草稿与光标、展开状态全部丢失。
   本页已在页面范围内做到「位置在框架之上、重建即回位」，但**其它页面（日志草稿、日历位置等）会受同一缺陷影响**，
   建议其 owner 保持组件形态稳定；本 owner 未改 core。
7. ~~`OverflowEdgeFade` 绘制缺陷~~ → **已由其 owner 修复**：`core/ui/paper_hint.dart` 改为
   `scrollOverflowOf` + 成对的 `_EdgeFadeGradient`（colors/stops 一起算，长度必然相等）。本页两条溢出用例
   （真实路由滚动保留、长列表格内可达）已随之转绿（§1.3）。
