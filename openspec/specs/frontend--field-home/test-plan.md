# frontend--field-home 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：覆盖 `feat-tag-n-comment` 对四宫格固定预览、全屏展开入口、任务标签着色和溢出计数的修改；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 主页摘要允许详情阅读 | 日志摘要阅读 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::点击日志摘要进入只读全文（复用日志子路由动作）<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::点击日志摘要进入日志只读全文路由 | 主页摘要点击后进入日志只读路由；主页无编辑控件。 |
| 主页摘要允许详情阅读 | 新四格保持 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::四格使用固定大标题与位置，不出现旧口径标题 | 四标题、位置和旧分类消失均有断言。 |
| 主页只读，点击任务进入完整详情 | 点击任务进入详情 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::点击任务项打开完整详情：整块可点、路径正确、不弹窗、不就地展开<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 四格任务预览先打开 `HomeExpandedPage`，在展开列表点击才进入详情；返回路径为详情→展开→四格。 |
| 主页只读，点击任务进入完整详情 | 不用弹窗呈现详情 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::点击任务项打开完整详情：整块可点、路径正确、不弹窗、不就地展开 | 断言不出现 `Dialog`，详情为独立页面。 |
| 主页只读，点击任务进入完整详情 | 返回仍是四宫格 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 连续返回后四格仍存在，未改格数/位置。 |
| 主页只读，点击任务进入完整详情 | 主页上不可编辑 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::主页不提供编辑与「全部」入口 | 不出现编辑、保存、新增、删除入口。 |
| 首页严格保持四宫格 | 任何状态下都是四宫格 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::加载中仍是四宫格，四个标题都在<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::全部失败时四格原位显示失败与重试，其他格不被顶掉<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::小屏下仍是四宫格且四格等大 | 加载、失败、空态与小屏均断言四格等大；仅代表本地 widget 环境。 |
| 首页严格保持四宫格 | 交互不改变格高 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::主页点击先进入展开列表，详情返回展开层再回四格 | 四格内不出现 `Scrollable`；点击/返回不改变格高。 |
| 首页严格保持四宫格 | 内容多不撑高格 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::十条仅容纳三条时显示+7且不能格内滚动 | 固定高 200、条目高 48 时显示 `+7`，无 `Scrollable`，拖动后仍显示 `+7`。 |
| 首页严格保持四宫格 | 格内回滚不拖动整页 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::格内从中段下滑到顶仅滚当前栏目，不拖动整页或触发刷新 | 格内无滚动容器，手势不改变其他格与整页刷新计数。 |
| 条目沿用既有名称或正文 | 不合成条目名称 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::任务两行省略、目标与今天日志完整换行，区标题用 body 档 | 长任务名保留原文两行省略；目标与日志原文不被合成序号或状态前缀。 |
| 首页任务格不显示可见状态文字 | 四种状态 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四种状态在两个任务区都无可见标签，原文/底色/语义保留<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::已关闭任务保留真实状态：无可见状态字，底色与语义仍是已关闭 | 四种状态无可见状态文字、读屏语义保留；**未**针对四种形状图标逐一断言图标 glyph，只断言状态语义与标签取色。 |
| 首页内容密度与自然换行 | 长标题与长正文 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::任务两行省略、目标与今天日志完整换行，区标题用 body 档<br>[home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::今天的长日志可在本区读到末句且仍可打开全文 | 任务两行、目标/日志可换行；日志溢出显示“展开全文”而非 `+1`，格内无滚动。 |
| 首页内容密度与自然换行 | 日期 | 已覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::任务两行省略、目标与今天日志完整换行，区标题用 body 档 | 断言截止日期按 `AppDate.day` 与次要文字色呈现，计数/标题不覆盖日期。 |
| 首页内容密度与自然换行 | 四区同时可见 | 已覆盖 | [home_narrow_layout_test.dart](../../../pandora_actions/test/field/home/home_narrow_layout_test.dart)::360x800 / 390x844 · 1.3 · 有内容：四格等大，标题与条目完整呈现 | 360/390 宽、1.3 字号下四格等大、标题不截断；未覆盖所有系统字号与极端设备。 |
| 公司目标条目使用仅描边圆角框 | 长目标与放大字号 | 已覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图<br>[home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::390x844 / 1.3 / light：目标圆角描边框截图 | 三条长目标在 360 宽显示 `+3`、390 宽显示 `+2`，四格不溢出；截图验证仅描边视觉。 |
| 公司目标条目使用仅描边圆角框 | 仅描边且无新入口 | 部分覆盖 | [home_visual_audit_test.dart](../../../pandora_actions/test/field/home/home_visual_audit_test.dart)::360x800 / 1.3 / light：目标圆角描边框截图 | 截图验证描边、`+n` 与固定高度；点击目标预览进入展开页的端到端断言未单独建立。 |
| 四格分别呈现读取状态且不互相替代 | 单格失败与其他格成功 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::一格失败、一格空、两格成功：四种呈现同时在场<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::单格重试只重读该格，其他格内容不变 | 失败格保留重试，其他格内容不变；重试只重读本格。 |
| 四格分别呈现读取状态且不互相替代 | 空结果与失败可区分 | 已覆盖 | [home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::一格失败、一格空、两格成功：四种呈现同时在场 | 空态无可见重试，失败有说明与重试，两者不同文案。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`9d72695a1abe3cf18f8f494ceb7eaae3d238bd8481b88495b7f2ecf47c0dd305`。
- 本地定向（未提交修复工作树，含删除分页回归）：`flutter test --no-pub -r expanded test/field/annotations test/api_field/annotation_api_test.dart test/field/home test/field/journal/field_journal_page_test.dart test/field/task_detail/task_detail_page_test.dart test/core/theme/app_theme_test.dart test/core/ui/design_language_coverage_test.dart` → 296 通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；本分支修复后的精确 head CI 以 PR 页面为准。
- 限制：本地结果不替代真机触摸、系统读屏器、浅深主题真机截图或远程构建；未运行全量 Flutter，父代理统一做最终回归。
