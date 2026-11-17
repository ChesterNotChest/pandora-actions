# frontend--field-ai Test Plan

Spec: [spec.md](spec.md)

Mapping only. `[X]` 表示对应测试文件已核对存在且覆盖该场景；`[ ]` 表示尚无确认覆盖。命令均在 `pandora_actions` 目录执行。

## Current Mapping

### Requirement: 呈现客观数据

#### Scenario: 客观数据呈现

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 截止任务、完成率等客观字段按记录计算并展示。

#### Scenario: 客观数据来自既有记录

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 统计取自任务记录，不按报告文本推测。

#### Scenario: 截止任务计数排版

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 截止任务计数排版稳定，不为零时也保留结构。

#### Scenario: 按所选自然月呈现完成率

- Test/check:
  - [X] `flutter test test/field/ai/completion_percent_test.dart`
- Assertion scope: 完成率按所选自然月计算，月边界正确。

#### Scenario: 本人关联任务才计入

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 只统计本人关联任务。

#### Scenario: 不以来源或工作量替代关联归属

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 创建人等来源字段不参与归属判定。

#### Scenario: 重复关联不重计

- Test/check:
  - [X] `flutter test test/field/ai/ai_objective_stats_test.dart`
- Assertion scope: 同一任务多条关联只计一次。

#### Scenario: 切换任务统计月份

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 切换月份重算统计，旧月份数据不残留。

#### Scenario: 历史空月份

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 历史空月份显示零值而非报错。

#### Scenario: 月份选择控件

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 月份控件可选并即时生效。

#### Scenario: 切换期间的迟到结果

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 旧月份的迟到响应被判过期，不覆盖当前月份。

### Requirement: 分析结果分为三个独立板块

#### Scenario: 三个板块

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 分析结果按三个板块独立呈现，各有自己的展开状态。

### Requirement: 默认摘要并独立展开全文

#### Scenario: 初始摘要

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 默认显示摘要，不直接铺开全文。

#### Scenario: 摘要取完整首个要点

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 摘要取首条完整要点，不截断成半句。

#### Scenario: 摘要首条可换行展开

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 首条可换行展开并再次收起。

#### Scenario: 单条要点与单行内容

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 单条要点与单行内容不产生多余展开入口。

#### Scenario: 纯段落摘要不伪造条目

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 纯文本报告不伪造条目结构。

#### Scenario: 同时展开

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 多个板块可同时展开。

#### Scenario: 独立收起

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 收起一个板块不影响其它板块。

### Requirement: 折叠条目与段落摘要的滚动、换行及溢出

#### Scenario: 单行、段落与溢出沿用既有呈现规则

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 长文本沿用 overflow_text/overflow_blocks 的既有规则。

### Requirement: 全文采用统一且可完整阅读的层级

#### Scenario: 已有条目内容

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 条目层级统一，标题与正文可区分。

#### Scenario: 纯文本与长内容

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 纯文本与长内容都能完整阅读。

#### Scenario: 条目换行后完整可读

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 条目换行后不截断、不水平溢出。

### Requirement: 条目可换行展开并再次收起

#### Scenario: 摘要与全文首条共享展开状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 同一首条在摘要与全文共享展开状态。

#### Scenario: 段落先于条目时仍共享正确条目

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 段落存在时仍定位到正确的首条。

#### Scenario: 全文多个条目同时独立展开

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 多个条目可同时展开，互不影响。

#### Scenario: 条目操作不改变板块级状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 条目展开不触发板块展开/收起。

#### Scenario: 板块收起再展开保留条目状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 板块收起再展开保留条目状态。

#### Scenario: 折叠条目仍可横向拖动

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 折叠条目仍可横向拖动查看完整文字。

#### Scenario: 大字号与窄宽下换行不水平溢出

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 1.3 倍字号与窄宽下不出现水平溢出。

#### Scenario: 激活条目不触发请求

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 展开条目只改本地状态，不发起请求。

### Requirement: 条目展开状态重置与无障碍

#### Scenario: 报告内容变更不继承条目状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 报告内容变化时清空条目展开状态。

#### Scenario: 仅报告日期变化也清空条目状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 仅日期变化也重置条目状态。

#### Scenario: 报告缺席后重现不继承旧条目状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 缺席后重现不继承旧状态。

#### Scenario: 内容未变刷新保留条目状态

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 内容未变时刷新保留展开状态。

#### Scenario: 屏幕阅读器获得 expanded 语义

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 展开控件暴露 expanded 语义。

#### Scenario: 键盘激活条目

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_item_render_test.dart`
- Assertion scope: 键盘可激活条目展开。

### Requirement: 预览与排版不编造分析内容

#### Scenario: 摘要来源

- Test/check:
  - [X] `flutter test test/field/ai/ai_report_text_test.dart`
- Assertion scope: 摘要取自报告原文，不额外生成。

#### Scenario: 字段缺失不补内容

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_repository_test.dart`
- Assertion scope: 字段缺失时留空，不补默认文案。

### Requirement: 报告日期与异步生成状态如实呈现

#### Scenario: 注明报告日期

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 页面注明报告日期。

#### Scenario: 跨午夜落库不改归属日

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_repository_test.dart`
- Assertion scope: 跨午夜落库仍按归属业务日读取。

#### Scenario: 生成中

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 生成中显示进行态，不显示空报告。

#### Scenario: 无内容

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 无内容时显示明确的空态。

#### Scenario: 生成失败如实呈现

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 失败显示失败状态与原因，不伪装成无内容。

#### Scenario: 当天没有报告

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 当天没有报告时给出明确提示。

### Requirement: 仅本人当日失败生成可按服务端资格重试

#### Scenario: 失败且服务端允许时出现入口

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 仅失败且服务端允许时显示重试入口。

#### Scenario: 非可重试状态无入口

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 非可重试状态不显示入口。

#### Scenario: 重试进行中

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 重试进行中禁用重复点击。

#### Scenario: 重试受理但不是已生成

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 受理后进入生成中，不直接显示成功。

#### Scenario: 后台完成后读取成功

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 后台完成后再读取得到报告。

#### Scenario: 重试失败

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 重试失败如实呈现，可再次重试。

#### Scenario: 服务端拒绝

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 服务端拒绝时不显示成功提示。

#### Scenario: 不轮询

- Test/check:
  - [X] `flutter test test/field/ai/ai_analysis_controller_test.dart`
- Assertion scope: 不主动轮询生成状态。

#### Scenario: 普通刷新只读

- Test/check:
  - [X] `flutter test test/field/ai/field_ai_page_test.dart`
- Assertion scope: 普通刷新只读取，不触发重新生成。
