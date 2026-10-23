# frontend--field-home 测试覆盖

规格：[spec.md](spec.md)

本台账合并 `feat-tag-n-comment` 的四宫格固定预览、全屏展开入口、任务标签着色与溢出计数修改，以及 dev 的独立铃铛入口与日志全文（近三天可修改）增量；未涉及的既有四格读取状态保留原状。覆盖状态表示断言覆盖，运行结果单列。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 主页摘要允许详情阅读 | 日志摘要阅读 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击日志摘要进入只读全文（复用日志子路由动作）<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::真实路由下的进入与返回 点击日志摘要进入日志只读全文路由<br>[journal_recent_edit_test.dart](../../../pandora_actions/test/field/journal/journal_recent_edit_test.dart)::今天可修改并保存 | 首页摘要走既有 `openJournalDetail` 路由并返回；全文页对本人今天日志提供修改/保存。窗口外只读由 journal 台账的窗口用例覆盖。 |
| 主页摘要允许详情阅读 | 新四格保持 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四宫格版式 四格使用固定大标题与位置，不出现旧口径标题 | 四标题、位置和旧分类消失均有断言。 |
| 主页只读，点击任务进入完整详情 | 点击任务进入详情 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击任务项打开完整详情：整块可点、不弹窗、不就地展开<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>[home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表 | 四格任务预览先打开 `HomeExpandedPage`；生产同构嵌套路由下再点任务，断言详情 `ModalRoute.isCurrent`、可命中，并保留展开列表滚动位置后逐级返回。旧简单路由用例只验证回调/页面存在，不能发现根 GoRoute 被原生展开路由遮盖。 |
| 主页只读，点击任务进入完整详情 | 不用弹窗呈现详情 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 点击任务项打开完整详情：整块可点、不弹窗、不就地展开 | 断言不出现 `Dialog`，详情为独立页面。 |
| 主页只读，点击任务进入完整详情 | 返回仍是四宫格 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 连续返回后四格仍存在，未改格数/位置。 |
| 主页只读，点击任务进入完整详情 | 主页上不可编辑 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 主页不提供编辑与「全部」入口 | 不出现编辑、保存、新增、删除入口。 |
| 首页严格保持四宫格 | 任何状态下都是四宫格 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四宫格版式 加载中仍是四宫格，四个标题都在<br>::四宫格版式 全部失败时四格原位显示失败与重试，其他格不被顶掉<br>::四宫格版式 小屏下仍是四宫格且四格等大 | 加载、失败、空态与小屏均断言四格等大；仅代表本地 widget 环境。 |
| 首页严格保持四宫格 | 交互不改变格高 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::刷新与重试 格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 四格内不出现可滚动预览；点击/返回不改变格高。 |
| 首页严格保持四宫格 | 内容多不撑高格 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::十条仅容纳三条时显示+7且不能格内滚动 | 固定高 200、条目高 48 时显示 `+7`，无 `Scrollable`，拖动后仍显示 `+7`。 |
| 首页严格保持四宫格 | 格内回滚不拖动整页 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::刷新与重试 格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新 | 格内无滚动容器，手势不改变其他格与整页刷新计数。 |
| 条目沿用既有名称或正文 | 不合成条目名称 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::自然换行与内容密度 任务两行省略、目标与今天日志完整换行，区标题用 body 档 | 长任务名保留原文两行省略；目标与日志原文不被合成序号或状态前缀。 |
| 首页任务格不显示可见状态文字 | 四种状态 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::任务状态只保留语义与底色 四种状态在两个任务区都无可见标签，原文/底色/语义保留<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 已关闭任务保留真实状态：无可见状态字，底色与语义仍是已关闭 | 四种状态无可见状态文字、读屏语义保留；**未**针对四种形状图标逐一断言图标 glyph，只断言状态语义与标签取色。 |
| 首页内容密度与自然换行 | 长标题与长正文 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::自然换行与内容密度 任务两行省略、目标与今天日志完整换行，区标题用 body 档<br>[home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::独立滚动与点击可达 今天的长日志可在本区读到末句且仍可打开全文 | 任务两行、目标/日志可换行；日志溢出显示“展开全文”而非 `+1`，格内无滚动。 |
| 首页内容密度与自然换行 | 日期 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::自然换行与内容密度 任务两行省略、目标与今天日志完整换行，区标题用 body 档 | 断言截止日期按 `AppDate.day` 与次要文字色呈现，计数/标题不覆盖日期。 |
| 首页内容密度与自然换行 | 四区同时可见 | 已覆盖 | [home_narrow_layout_test.dart](../../../pandora_actions/test/field/home/home_narrow_layout_test.dart)::360x800 / 390x844 · 1.3 · 有内容 360x800 light：四格等大，标题与条目完整呈现 | 360/390 宽、1.3 字号下四格等大、标题不截断；未覆盖所有系统字号与极端设备。 |
| 公司目标条目使用仅描边圆角框 | 长目标与放大字号 | 已覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图<br>::390x844 / 1.3 / light：目标圆角描边框截图 | 三条长目标在 360 宽显示 `+3`、390 宽显示 `+2`，四格不溢出；截图验证仅描边视觉。 |
| 公司目标条目使用仅描边圆角框 | 仅描边且无新入口 | 部分覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图 | 截图验证描边、`+n` 与固定高度；点击目标预览进入展开页的端到端断言未单独建立。 |
| 四格分别呈现读取状态且不互相替代 | 单格失败与其他格成功 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四格读取状态互不替代 一格失败、一格空、两格成功：四种呈现同时在场<br>::四格读取状态互不替代 单格重试只重读该格，其他格内容不变 | 失败格保留重试，其他格内容不变；重试只重读本格。 |
| 四格分别呈现读取状态且不互相替代 | 空结果与失败可区分 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四格读取状态互不替代 一格失败、一格空、两格成功：四种呈现同时在场 | 空态无可见重试，失败有说明与重试，两者不同文案。 |
| 首页独立待审核入口 | 注入回调后进入 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | bell core 53 通过；探针/总表预选在真实 FieldApp 路由。 |
| 首页独立待审核入口 | 未注入回调时禁用 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::bell_disabledWithoutProbeOrAction | 实际测试在 home_page_test；bell 报告。 |
| 今天的日志摘要 | 今天有日志 | 部分覆盖 | [home_controller_test.dart](../../../pandora_actions/test/field/home/home_controller_test.dart)::每格数据口径 右下只展示今天的一条日志，历史与未来都不补位<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::只读与详情跳转 右下只展示今天的一条日志，历史不入格 | 首页只展示今天一条日志并进入全文；本页不承担编辑，近三天可修改由全文页测试覆盖，见 [frontend--field-journal test-plan](../frontend--field-journal/test-plan.md)。 |
| 今天的日志摘要 | 跨天与刷新 | 已覆盖 | [home_controller_test.dart](../../../pandora_actions/test/field/home/home_controller_test.dart)::可见性 跨天后切回只强制重读右上/右下，左上/左下保持<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::刷新与重试 空态也能下拉刷新，四格分别重新读取且仍是四宫格 | 跨业务日切回按新「今天」重读右上/右下；手动刷新四格分别重读且保持四宫格。 |

## 最近验证

### 2026-10-23 PR34 重建定向验证（当前）

- 时间：2026-10-23 18:30 +08:00（Asia/Shanghai，本地定向）。
- 版本：`fix/rebuild-better-front-user` 工作树；前端修复 `9d4ada4`，主 spec 同步 `b38438b` 后。
- 主 spec SHA256：`176189DB7FA41FB82A80301EACAADBBBE187A4348FA01B72B2B8FE8A2F24A0C7`。
- 命令与环境：`flutter test --no-pub test/field/navigation test/field/personal_top_tasks test/field/journal test/field/home test/field/calendar test/api_field/profile_api_test.dart`；Windows 10，Flutter 3.47.5。
- 结果：744 通过、0 失败、0 跳过；本能力文件包含在该批次内。
- 限制：不是 home 单独全套；未运行真实后端端到端。

## 本轮实现证据（2026-10-23）

- 主 spec SHA256：`c7b074ce8b0b01c0bb31bf1d67496aeda928cdcba06fef66142a1ec231e6d932`
- 版本/证据：home worktree `fix/home-calendar-navigation`（`ecc9c46` + 未提交 home/bell/nav auth）；bell core **53 通过 / 0 失败**，nav/API **60 通过**，home/navigation **229 通过**；报告 `.cache/fix-home-review-bell-report.md`。
- 旧历史 SHA256 只适用于当时版本。

| Requirement | Scenario | 状态 | 测试位置与 nodeid | 证据/限制 |
|---|---|---|---|---|
| 首页独立待审核入口 | 有授权待审核任务时启用并进入带筛选总表 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | probe total>0 可点；进入总表 PENDING_REVIEW 初始筛选；不显示数量。 |
| 首页独立待审核入口 | 无授权待审核任务时保持禁用 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::加载中、真实空结果、失败三种状态可区分且失败不当成 0 | total=0/空态禁用，语义为暂无而非失败；失败不当 0。 |
| 首页独立待审核入口 | 注入回调后进入 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | 注入动作后点击进入，四宫格/铃铛原位。 |
| 首页顶部无完整页眉且不提供新建入口 | 首页不出现加号 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::首页不再提供新建任务入口，传入动作也不渲染加号 | 顶部无加号、无「新建任务」语义；24px 留白仍保留。 |
| 首页顶部无完整页眉且不提供新建入口 | 外壳注入动作也不渲染 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::首页不再提供新建任务入口，传入动作也不渲染加号 | 注入 `openTaskCreate` 仍不渲染、不触发。 |
| 首页顶部无完整页眉且不提供新建入口 | 四区起点不变 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::首页无完整页眉：无动作仍保留 24 高顶部空白，四区从其下开始<br>::首页不再提供新建任务入口，传入动作也不渲染加号 | 四区紧接 24px 留白，安全区不挤压四区。 |
| 首页独立待审核入口 | 未注入回调时禁用 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::bell_disabledWithoutProbeOrAction | 实际在 home_page_test，不在 bell 文件。 |
| 首页独立待审核入口 | 加载中与读取失败不伪装成空 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::加载中、真实空结果、失败三种状态可区分且失败不当成 0 | loading/failed 禁用；失败不显示暂无；刷新可重试。 |
| 首页独立待审核入口 | 返回或刷新后重算资格 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::下拉刷新重算，旧请求迟到不能覆盖新结果 | 下拉刷新与总表返回重读；total 变 0 禁用。 |
| 首页独立待审核入口 | 会话切换不继承旧资格 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::账号切换后旧账号迟到响应不能启用新账号铃铛 | 切换会话清旧状态；迟到响应不能启用新账号。 |
| 首页独立待审核入口 | 资格与列表竞态为空仍显示空态 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::预选待审核后真实为空仍显示空态，失败可重试且保留筛选 | total>0 后列表空显示真实空态，不显示失败/成功审核。 |
| 首页独立待审核入口 | 只可见不等于有审核资格 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::bell_visibleButNotReviewable_doesNotGrantReviewActions | 实际 pass。 |

- 路径更正：`pendingPreset_visibleList_returnsHome`、`pendingPreset_unknownStatusFallsBackToAll` 实际在 `home_review_entry_test.dart`，不在 overview；`bell_disabledWithoutProbeOrAction` 在 `home_page_test.dart`。
- 限制：未运行全项目 Flutter；真实后端未联调；bell 页面 401/403 UI 未逐状态复制。



## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 版本：合并 `feat-tag-n-comment@74b967f` 与 `origin/dev@88f1b5e` 的工作树；合并提交见 git 历史。
- 主 spec SHA256：`11f8cf95ab3c03ec405330277fd4a8895baf9dd9ea50c15dbc4d49c29c528cd5`（历史版本，仅适用于当时验证）。
- 命令与环境：Windows 10，Flutter 3.47.5，在 `pandora_actions` 下执行 `flutter test --no-pub -r expanded test/field/home test/field/journal/journal_read_page_test.dart test/field/journal/journal_recent_edit_test.dart test/field/journal/journal_history_page_test.dart test/field/annotations test/api_field/annotation_api_test.dart test/api_field/journal_api_test.dart test/api_field/task_overview_api_test.dart test/field/task_overview`。
- 结果：本次定向 Flutter 套件 202 项通过、0 失败、0 跳过；日志见 `E:/AI/pandora-actions/.cache/integrate-pr32-pr35-20261023/tag-targeted-flutter.log`。
- 限制：本地结果不替代真机触摸、系统读屏器、浅深主题真机截图或远程构建；未运行全量 Flutter，父代理统一做最终回归。服务端近三天窗口与 MySQL 事务边界由后端测试覆盖，本台账不重复。

## 本修复增量（2026-10-23）

- 主 spec SHA256：`951126c84c3db0ca4119111f6675674afc405ad62a347a9a361b7b6bab09bc8d`（历史版本，仅适用于当时验证）。
- 修复：四格展开页不再使用外壳的 `GoRouter.context.push` 打开任务详情，统一使用展开页已有的根 Navigator 详情 push；返回顺序仍为详情→展开列表→首页。
- 基线：`home_expanded_navigation_test.dart` 在未修复工作树中两任务格均失败（详情不 current/不可见）。
- 修复后：同一命令 **2 通过、0 失败**；`test/field/home` 现有四文件 **63 通过、0 失败**，含公司/个人任务两格、滚动位置保留与四格恢复。
- 限制：未做真机触摸/系统返回；日志见 `.cache/fix-home-tile-task-navigation-test-after.log` 与 `.cache/fix-home-tile-task-navigation-home-tests.log`。


## 最终整合验证（2026-10-23）

- 受测源码：`2d664e96d0ba7dd2a2d6ea52907ab4a5cc278d80`，包含本能力；此后文档提交不改变 Dart 树。
- 完整前端：`flutter test --no-pub -r expanded`，2479 通过、0 失败、0 跳过；`flutter analyze --no-pub` 无问题；受影响 38 个 Dart 文件格式检查 0 changed。
- 前述聚焦计数/历史 SHA 仅适用于各自标注的运行；最终范围与限制见 [verify.md](../../changes/fix-calendar-overlap-and-navigation/verify.md)。
