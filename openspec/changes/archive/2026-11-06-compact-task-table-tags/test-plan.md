# Test Plan

## frontend--field-task-overview

### Requirement: 飞书字段数据表

#### Scenario: 五列表头与字段映射

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::表头与数据行共用同一组列宽令牌
- Assertion scope: 五个表头各出现一次，旧字段「名字」「标签」「关联人」「紧急程度」不出现；两行日期均为 `2026.11.12 周四`；详情正文出现两次，首条进度文本 `maxLines=2` 且 `overflow=ellipsis`；负责人「设计组」「采购组」各出现一次；点击任务名把 id `1` 交给详情回调；表格宽度等于 `TaskTableColumn.totalWidth` 且无异常。表格用例逐列断言表头与数据行左边界相同、单元格宽度等于列令牌；表头底色等于 `TaskTableSkin.headerFill`，行底色不等于标签原色且亮度大于 `0.6`，存在横向网格线，名称单元格高度不低于 `cellMinHeight`。
- Coverage note: 本场景未直接断言任务名称文本与完成情况文字；完成情况由「完成情况显示真实状态」用例覆盖，标签名称由「补充信息失败保留名字和标签并明确提示」的富文本断言覆盖，名称入口仅以 Key 点击和回调断言。

#### Scenario: 左右滑动访问负责人列

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::飞书五列表格：表头、字段映射与左右滑动，输出审核截图
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::窄屏下表格保持固定列宽并可横向滚动
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::窄屏放大字体不横向溢出，刷新旧响应和销毁后响应不回填
- Assertion scope: 390 宽下表宽等于令牌总宽；横滑前负责人「设计组」在 390 之外，横滑后其右边界不大于 390；页面不出现「左右滑动」提示。320 宽下令牌总宽大于 320，横滑前「负责人」表头右边界大于 320，横滑后表头与「陈默」右边界均不大于 320，且无异常。320 宽、1.6 倍字体下表宽仍等于令牌总宽且无异常。
- Coverage note: 1.6 倍字体用例未实际执行横滑；表头与数据行同步由二者处于同一 Table 和横向滚动容器、且横滑前后分别断言表头与负责人姓名进入视口间接覆盖，未比较两者位移差值。

#### Scenario: 完成情况显示真实状态

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::完成情况显示真实状态，待关闭不被显示为已完成
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::完成情况复用统一状态胶囊并显示完整状态名称
- Assertion scope: 页面为五种状态各渲染一条任务，`TaskStatusChip` 共 5 个，每个 `status.label` 出现一次，「已完成」不出现；表格用例在 1.6 倍字体下同样得到 5 个胶囊、五种 `status.label` 各一次，首个胶囊 `dense=true`，且无异常。
- Coverage note: 未断言「未完成」不出现；`find.text(status.label)` 即使字形被省略或裁切也可能匹配，因此也未单独验证 1.6 倍字体下状态文字不截断。

#### Scenario: 补充信息失败与空值

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
- Assertion scope: 详情失败行保留任务名，「补充信息读取失败」出现一次，「读取未完成」全局共两次。含「产品」的富文本出现一次。无正文显示「未填写」一次；无关联人显示「未设置」，全局仅一次。表格用例进一步断言：空标签任务的名称单元格内没有 `TagLabels` 且没有「未设置」，任务名顶部与单元格顶部差值等于 `cellPaddingV`，即不保留标签占位或标签区与任务名之间的间距；有标签行仍渲染 `TagLabels`，详情失败行仍提示失败与两次「读取未完成」，且无异常。
- Coverage note: 「读取未完成」只断言全局两次，未按进度备注/负责人单元格限定查找，列归属未验证。

#### Scenario: 标签与负责人余量准确

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签与负责人余量准确显示 +n
- Assertion scope: 构造 3 个标签与 3 个负责人时，`+1` 出现两次；第三个标签「隐藏标签三」不出现；第三位负责人「第三位成员」不出现；负责人「林晓」出现；无异常。
- Coverage note: 规格要求 5 个标签、3 个负责人显示 `+3`/`+1`，并有另一条各 1 个且无余量的对照；当前用例只覆盖 3 个标签、3 个负责人和两个 `+1`，未断言 `+3`、各 1 个时无余量、前两个标签与负责人文本及原顺序。

#### Scenario: 标签紧凑展示

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::补充信息失败保留名字和标签并明确提示
  - [X] pandora_actions/test/field/task_overview/task_overview_page_test.dart::标签与负责人余量准确显示 +n
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::默认标签保持原字号、内边距和间距
- Assertion scope: 表格内 `TagLabels.compact=true`，标签文字 `fontSize=12`、`height=1.3`，标签容器内边距为水平 6、垂直 1，单个标签区高度小于 24；有标签行仍渲染标签组件（共 2 个 `TagLabels`），含「产品」的标签富文本仍出现一次；3 个标签场景仍显示两个 `+1` 且第三个标签不显示。默认 `TagLabels` 仍保持 `Wrap.spacing=8`、`runSpacing=6`、`Text.style=null`、容器内边距水平 8、垂直 4、圆角 `AppRadius.chipBorder`、圆点大小 10，高度大于 24。
- Coverage note: 未断言标签胶囊实际背景色或边框色；名称由富文本「产品」断言覆盖，专用紧凑用例只按 `Text` 类型取样样式，未断言文本内容；余量仅由现有 `+1` 用例覆盖；紧凑 `4 / 2` 标签间距与圆角 `8` 未在任务表用例中断言；其他页面以共享组件的默认参数断言作为回归护栏，未逐页渲染首页、日历、日志与详情。

## standard--frontend-visual-style

### Requirement: 圆角与间距使用有限的统一档位

#### Scenario: 两端文字动作按钮采用胶囊外形

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::文字动作按钮为胶囊：圆角随高度取一半
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::主要按钮为胶囊，圆角随高度取一半
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::危险按钮：失败色实心 + 明确动作文字
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::次要按钮：纸面底色 + 1 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::禁用：不接受操作
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::异步动作：显示进度并禁止重复提交，完成后恢复
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::失败不产生未处理异常，按钮回到可用状态（错误文字由调用方给出）
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::键盘焦点有清晰轮廓
- Assertion scope: 主题层断言 filled、outlined、text 三种 `ButtonStyle` 的圆角均为 `24`；主要 `PaperButton` 使用主文字色实心、圆角为 `24`、高度 `48`；次要 `PaperButton` 使用纸面底色和 `1` 像素主文字色轮廓；危险 `PaperButton` 使用失败色实心、显示明确动作文字且圆角为 `24`；禁用按钮 `semantics.enabled=false`；异步动作显示进度、重复点击不产生第二次提交并在完成后恢复；失败用例断言无未处理异常且动作文字「保存」仍在，未断言 `Semantics.enabled`、`onPressed` 或 `busy`；焦点用例断言 `FocusNode` 可获焦、`FocusableActionDetector.enabled=true` 且存在 `DecoratedBox`。
- Coverage note: 颜色角色由主要/次要/危险行覆盖；缺口为次要按钮动作文字「取消」未显式 `find.text`，失败后是否恢复可用/可点击未断言（只断言无异常与动作文字），按下反馈未断言，焦点用例只断言 `FocusNode`/`enabled`/`DecoratedBox` 而未断言轮廓颜色/粗细，员工端/管理端页面实例未分别渲染。

#### Scenario: 多个页面并排检查

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::间距 / 圆角 / 轮廓 / 图标
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::输入框圆角 12，聚焦用 2 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::内容表面、圆角 20；重点容器用 2 像素主文字色轮廓
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::所有状态含待关闭都显示完整名称，底色为低饱和半透明合成色
  - [X] pandora_actions/test/core/ui/paper_components_test.dart::主要按钮为胶囊，圆角随高度取一半
- Assertion scope: 共享间距档位为 `4 / 8 / 12 / 16 / 24 / 32`，圆角档位为 `8 / 12 / 20`，按钮胶囊半径 `24`；输入框圆角 `12`，卡片圆角 `20`，状态胶囊圆角 `8`，主要按钮胶囊半径 `24`。
- Coverage note: 未并排渲染多个真实页面，也未断言页面间差异可由组件用途或信息密度解释；当前只验证共享档位与代表性组件取值。

#### Scenario: 任务表格标签使用有界紧凑尺寸

- Test/check:
  - [X] pandora_actions/test/field/task_overview/task_table_test.dart::空标签不占位，负责人空值与详情失败保留，已有标签收紧
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::默认标签保持原字号、内边距和间距
- Assertion scope: 任务表格标签 `TagLabels.compact=true`，标签文字 `fontSize=12`、`height=1.3`，容器内边距为水平 6、垂直 1，单个标签区高度小于 24；默认 `TagLabels` 仍保持 `Wrap.spacing=8`、`runSpacing=6`、容器内边距 `8×4`、圆角 `AppRadius.chipBorder`、圆点大小 10，高度大于 24。
- Coverage note: 未断言紧凑标签间距 `4 / 2` 或紧凑圆角仍为 `8`；默认用例只以组件参数证明其他页面默认档位未变，未逐页渲染首页、日历、日志与详情。

### Requirement: 字体具有中文层次并优先保证信息可读

#### Scenario: 标题与正文同时呈现

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::字号/字重/行高逐档与规格一致
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题
- Assertion scope: 页面标题 `28 / 700 / 1.25`、区块标题 `20 / 600 / 1.3`、正文 `16 / 400 / 1.5`、密集数据字号 `14` 与行高 `1.5`、导航与标签 `14 / 600 / 1.4`；两套主题的所有 Material 文本槽位使用 `NotoSansSC` 且字号落在 `14 / 16 / 20 / 28`。
- Coverage note: `AppTextStyles.dense.fontWeight` 未被断言，密集数据 `400` 字重仍为缺口；列出的测试也未渲染真实页面并排检查标题、正文和辅助说明，未断言辅助说明浅色/小字号可读性及具体页面层级。

#### Scenario: 两主题与两端的标题字体一致

- Test/check:
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::两主题的字级完全相同，只有颜色不同
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::主题带出内嵌中文字体与纸面底色
  - [X] pandora_actions/test/core/theme/app_theme_test.dart::所有 Material 文字槽位使用内嵌字体与规定字号，包含登录标题
- Assertion scope: 浅色与深色主题的正文 `body` 字号/字重/行高相同而颜色不同；页面标题仅字号相同被断言；两主题的 `bodyMedium`/`bodyLarge` 均使用 `NotoSansSC`；所有 Material 文本槽位使用内嵌字体且字号在 `14 / 16 / 20 / 28`。
- Coverage note: 页面标题的 `fontWeight`、`height` 与颜色未被断言；`两主题的字级完全相同，只有颜色不同` 只针对页面标题断言了 `fontSize`，并断言正文尺寸/字重/行高/颜色及字体族。未分别实例化员工端与管理端页面；未验证运行时不会请求在线字体，也未断言标题不是图片。
