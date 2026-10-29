# frontend--field-home 测试覆盖

规格：[spec.md](spec.md)

本台账合并 `feat-tag-n-comment` 的四宫格固定预览、全屏展开入口、任务标签着色与溢出计数修改，以及 dev 的独立铃铛入口与日志全文（近三天可修改）增量；未涉及的既有四格读取状态保留原状。覆盖状态表示断言覆盖，运行结果单列。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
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
| 公司目标条目使用仅描边圆角框 | 长目标与放大字号 | 已覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图<br>::390x844 / 1.3 / light：目标圆角描边框截图 | 三条长目标在 360 宽显示 `+3`、390 宽显示 `+2`，四格不溢出；截图验证仅描边视觉。 |
| 公司目标条目使用仅描边圆角框 | 仅描边且无新入口 | 部分覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图 | 截图验证描边、`+n` 与固定高度；点击目标预览进入展开页的端到端断言未单独建立。 |
| 四格分别呈现读取状态且不互相替代 | 单格失败与其他格成功 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四格读取状态互不替代 一格失败、一格空、两格成功：四种呈现同时在场<br>::四格读取状态互不替代 单格重试只重读该格，其他格内容不变 | 失败格保留重试，其他格内容不变；重试只重读本格。 |
| 四格分别呈现读取状态且不互相替代 | 空结果与失败可区分 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四格读取状态互不替代 一格失败、一格空、两格成功：四种呈现同时在场 | 空态无可见重试，失败有说明与重试，两者不同文案。 |
| 首页独立待审核入口 | 注入回调后进入 | 已覆盖 | [home_review_entry_test.dart](../../../pandora_actions/test/field/home/home_review_entry_test.dart)::授权总数>0：轻量探针启用铃铛，进入总表只预选待审核 | bell core 53 通过；探针/总表预选在真实 FieldApp 路由。 |
| 首页独立待审核入口 | 未注入回调时禁用 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::bell_disabledWithoutProbeOrAction | 实际测试在 home_page_test；bell 报告。 |

## Current Mapping

### Requirement: 今天的日志摘要

#### Scenario: 今天有日志

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::todaySummaryOpensFullTextWithTodayOnlyEdit
- Assertion scope: 右下只显示今天一条；点击进全文，只有目标日是今天时可修改；D-1/D-2 不显示为可编辑。

#### Scenario: 今天没有日志

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::missingTodayJournalShowsFriendlyEmptyWithoutRetry
- Assertion scope: 显示“今天还没有写日志”和写日志提示；无读取失败式重试；真实导航入口仅在注入时出现。

#### Scenario: 跨天与刷新

- Test/check:
  - [X] pandora_actions/test/field/home/home_controller_test.dart::crossDayAndRefreshReloadNewToday
- Assertion scope: 跨业务日/下拉刷新读取新的今天，不沿用昨天；旧日志按历史只读。

### Requirement: 主页摘要允许详情阅读

#### Scenario: 日志摘要阅读

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::summaryReadKeepsDraftAndLimitsEditToToday
- Assertion scope: 进入全屏今天全文；只有今天可修改，历史无修改入口；返回四宫格不覆盖日志页草稿。

#### Scenario: 新四格保持

- Test/check:
  - [X] pandora_actions/test/field/home/home_page_test.dart::fourQuadrantTitlesAndPositionsRemain
- Assertion scope: 四标题、位置、取数口径不变，不恢复旧分类。

### Requirement: 首页内容密度与自然换行

#### Scenario: 长标题与长正文

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::longTextShowsPreviewAndExactOverflow
- Assertion scope: 四格只显示适量预览和准确溢出提示，全文在展开层可达，不格内滚动。

#### Scenario: 日期

- Test/check:
  - [X] pandora_actions/test/field/home/home_density_test.dart::taskDateFullyVisibleWithoutOverlap
- Assertion scope: 日期完整显示，计数/标题不覆盖日期。

#### Scenario: 四区同时可见

- Test/check:
  - [X] pandora_actions/test/field/home/home_narrow_layout_test.dart::fourAreasRemainTwoByTwoAcrossStates
- Assertion scope: 两行两列保持，预览/溢出重算，不改变其他格位置。

## 2026-10-29 关闭审批补充验证

- 关闭申请进入 TO_BE_CLOSED，不记录完成时间；上级通过进入 CLOSED，驳回恢复 IN_PROGRESS。
- 待关闭不可编辑、替换关联人、修改标签、逻辑删除或重复申请；内容、关联和完成率口径保持一致。
- 首页审核提醒与总表筛选包含待关闭，前端 API 能解析新状态；统计网格支持五状态。
- 证据与运行限制见 `openspec/changes/add-task-close-review/verification.md`；MySQL 迁移与并发用例须在可用测试库执行，不以本地 SQLite 代替。
