# standard--frontend-visual-style 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录 `feat-tag-n-comment` 对任务首标签着色、独立状态表达和首页密度的修改；覆盖状态表示断言覆盖，运行结果单列。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 任务着色沿用既有低饱和半透明约定 | 同一任务跨视图出现 | 部分覆盖 | [tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比<br>[home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::状态只影响底色，不改变同一任务卡的高度<br>[calendar_week_grid_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_grid_test.dart)::weekBlock_usesLowSaturationTint | 首页、任务卡与日历周条分别断言 `tagTint`/固定 HEX 派生；**未**把同一真实任务同时经首页、月、周、日、详情截图逐项比对。 |
| 任务着色沿用既有低饱和半透明约定 | 同色任务条重叠 | 部分覆盖 | [calendar_week_time_layout_test.dart](../../../pandora_actions/test/field/calendar/calendar_week_time_layout_test.dart)::weekOverlapBlocks_keepVisibleBoundaries | 重叠条保留可见边界；本轮未新增“同标签色”重叠的专项断言，标为部分覆盖。 |
| 柔和配色不得牺牲文字与操作辨识 | 粉彩任务底色上显示正文 | 已覆盖 | [tag_color_test.dart](../../../pandora_actions/test/field/annotations/tag_color_test.dart)::标签决定颜色，任务状态不再决定主体底色，极端HEX仍有文字对比 | 浅/深主题极端 HEX 下正文对比度 ≥4.5；首页任务卡文字用主文字色。 |
| 柔和配色不得牺牲文字与操作辨识 | 不依赖色相判断状态 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四种状态在两个任务区都无可见标签，原文/底色/语义保留<br>[home_page_test.dart](../../../pandora_actions/test/field/home/home_page_test.dart)::已关闭任务保留真实状态：无可见状态字，底色与语义仍是已关闭 | 首页四种状态有语义/图标，详情保留状态文字；**未**逐一断言四种图标形状及所有页面的语义名称。 |

## 最近验证

- 时间：2026-10-23（Asia/Shanghai）。
- 主 spec SHA256：`523c6a9e46be380737a88f550dc6b174b3ace953ab25ba16ecf9be53a1dce7f3`。
- 本地定向命令包含 `test/field/annotations`、`test/field/home`、`test/core/theme/app_theme_test.dart`、`test/core/ui/design_language_coverage_test.dart`；同一命令共 296 项通过、0 失败（日志：`.cache/pr-review-20261023/reports/tag-targeted-flutter.log`）。
- 初始远程 CI：`Regression` run [39786446084](https://github.com/ChesterNotChest/pandora-actions/actions/runs/39786446084)（`e697052`）frontend job 成功；最终 head CI 以 PR 页面为准。
- 限制：未在真机浅深主题、系统字号或读屏器下逐项复核；未运行全量 Flutter。
