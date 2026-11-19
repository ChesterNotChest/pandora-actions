# Test Plan

## standard--frontend-visual-style

### Requirement: 标签着色面的前景对比统一适配

#### Scenario: 深浅标签跨页面可读
- Test/check:
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::任务卡普通态按首标签最终底色取可读标题、日期和图标
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::首页compact预览条遇到深色标签仍保留tag底色并取可读前景
  - [X] pandora_actions/test/field/task_detail/task_detail_tag_contrast_test.dart::任务详情标题卡按首标签最终底色取可读标题与创建者 浅/深
  - [X] pandora_actions/test/field/personal_top_tasks/personal_top_tasks_tag_contrast_test.dart::候选任务复选框在深色标签底上仍可辨未选框与已选勾
  - [X] rg -n 'AppColors.readableInk' pandora_actions/lib/field/features/calendar/calendar_month_view.dart pandora_actions/lib/field/features/calendar/calendar_week_view.dart pandora_actions/lib/field/features/calendar/calendar_day_view.dart pandora_actions/lib/field/features/person_calendar/field_person_calendar_page.dart
- Assertion scope: 验证公共前景保留/回退规则，深浅标签及无标签在各着色面上文字与底色对比；标题、日期和必要图标取公共计算结果。
- Coverage note: 日历各着色面的接入由源码检查确认，共用算法与实际标题/辅助信息的对比由定向widget测试断言；并非逐一渲染全部日历记录。

#### Scenario: 嵌套标签与状态胶囊
- Test/check:
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::任务看板展开条目标签胶囊按父级标签底色实际alphaBlend取字色
  - [X] pandora_actions/test/field/annotations/tag_labels_test.dart::父级标签底色上按实际12%合成胶囊色取可读文字，圆点保留原色
- Assertion scope: 展开卡片和半透明标签合成底色、独立状态胶囊的前景分别计算且可读。

## frontend--field-home-expanded

### Requirement: 两个公司板块展开列表留白与信息分层

#### Scenario: 任务展开后更宽松
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: 页面及条目内边距16，相邻卡片间距12。

#### Scenario: 目标只描边且完整换行
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司目标展开按序编号并使用主题表面70%半透明底，超两行默认可展开收起
  - [X] pandora_actions/test/field/home/tag_event_readability_test.dart::事件纪每条使用主题表面70%半透明底，正文与展开动作可读
- Assertion scope: 条目以主题卡面原色70%不透明度填充、主题可读正文，长文本默认两行且可展开/收起，顺序编号不变，无编辑入口。

#### Scenario: 展开任务信息分层
- Test/check:
  - [X] pandora_actions/test/field/home/home_expansion_test.dart::公司任务展开列表留白与任务信息分层
- Assertion scope: 首行状态图标/名称/详情箭头，下方真实状态与截止日期，无伪造人员。

## frontend--field-task-overview

### Requirement: 置顶操作在表格左侧独立呈现

#### Scenario: 长短任务行与置顶对齐
- Test/check:
  - [X] E:/flutter/bin/flutter.bat test test/field/task_overview
- Assertion scope: 操作区在表格左侧且逐行对齐，名称格无按钮，五列表头、横滚和长文本布局保留。

#### Scenario: 置顶动作与忙碌态
- Test/check:
  - [X] E:/flutter/bin/flutter.bat test test/field/task_overview
- Assertion scope: 置顶回调对象正确，按钮不触发详情、保存中不重复调用，已置顶及无回调布局正确。
