# frontend--field-home-expanded 测试覆盖

规格：[spec.md](spec.md)

本台账为本分支增量：只记录从首页四宫格进入的全屏板块、三级返回、留白与附属操作复用；覆盖状态表示断言覆盖，运行结果单列。

> 当前主 spec 已在本轮更新。下方历史运行记录与 SHA256 仅适用于当时版本；本轮新增/变更场景的真实证据见「本轮实现证据」，未运行的全项目 Flutter/analyze 仍待父侧整合。

## 当前场景映射

| Requirement | Scenario | 覆盖状态 | 测试位置与 nodeid/参数 | 验证范围或缺口 |
|---|---|---|---|---|
| 展开页允许滚动并遵循三级返回 | 逐级返回 | 已覆盖 | [home_expanded_navigation_test.dart](../../../pandora_actions/test/field/home/home_expanded_navigation_test.dart)::HomeSectionId.companyTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::HomeSectionId.myRelatedTasks 展开列表打开任务详情时，详情是最上层路由且返回保留列表<br>::homeExpanded_detailReturn_removedTaskNotShown<br>::homeExpanded_detailReturn_deniedClearsOldItems<br>::homeExpanded_sessionInvalidated_detailHidden | nav 5 通过 + controller 26（F1/F2）；same repo/真实标题正文/isCurrent + removed/denied/sessionInvalidated。 |
| 展开列表保留页面与条目留白 | 任务展开后更宽松 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.myRelatedTasks 展开卡片留白、间距、真实信息和点击 | 列表四周 16、卡片内 16、卡片间距 ≥12，点击任务回调一次。 |
| 展开列表保留页面与条目留白 | 四格密度保持 | 部分覆盖 | [home_density_test.dart](../../../pandora_actions/test/field/home/home_density_test.dart)::四区共享一个内容面，细十字分隔，仍两行两列等高<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 四格预览与展开卡分别断言；未对“展开后返回四格内容内边距与离开前完全一致”做逐像素比较。 |
| 展开列表保留页面与条目留白 | 展开任务信息分层 | 已覆盖 | [home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::HomeSectionId.companyTasks 展开卡片留白、间距、真实信息和点击<br>[home_expansion_test.dart](../../../pandora_actions/test/field/home/home_expansion_test.dart)::窄屏大字展开卡片不溢出，预览不显示展开状态标签 | 首行图标/名称/箭头，下方真实状态文字与截止日期；预览不显示展开状态标签，窄屏无溢出。 |

## Current Mapping

### Requirement: 四类板块提供全屏展开页

#### Scenario: 十条仍是十条

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::personalTopTasksRemainTenNotAll
- Assertion scope: 只显示原查询前十条，可纵向查看，不扩展为全部任务。

#### Scenario: 目标与日志阅读

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::todayLogEditableHistoryReadOnlyInExpanded
- Assertion scope: 目标全文可读；今天日志按当天规则可修改，历史/他人只读；不新增编辑入口或历史列表。

### Requirement: 展开层只复用已实现的附属操作

#### Scenario: 附属能力独立

- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::commentsIndependentAndOnlyTodayTagsEditable
- Assertion scope: 评论按查看权开放；仅今天日志可增删标签，历史只读；正文只读不封评论；无虚假入口。
