# frontend--field-ai Specification

## Purpose

员工端 AI 分析页面保留任务与日志客观数据，分别展示个人画像、近期建议和职业规划建议；各板块默认以对应原文的完整首个要点作摘要，独立展开或收起，全文采用统一阅读层级且不截断用户文本，并注明报告日期、如实呈现生成失败。三个板块与摘要直接取自后端固定的三个报告字段，页面不新增字段、不编造分析内容。分析内容、报告归属和权限仍由既有后端规格承载。

## Scope

- 规格类型：单页面。
- 对应对象：员工端 AI 分析页（客观数据及三个可独立展开的分析板块）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

本规格的视觉呈现 SHALL 采用 `standard--frontend-visual-style` 定义的色彩角色、文字层级、尺寸档位、图标系列及组件状态；本规格负责页面内容、业务动作与页面布局，公共视觉定义由该标准集中维护。页眉与可刷新数据区域 SHALL 同时遵循 `frontend--design-language` 的统一交互合同：不设置页眉刷新入口，刷新使用下拉手势，并保留本规格已确认的业务动作和布局。

## Requirements

### Requirement: 呈现客观数据
AI 分析页面 SHALL 呈现客观数据，其中 SHALL 包含任务的时间与状态、以及日志的记录情况。

> 需求材料提到「待办完成率」。页面 SHALL 使用 `backend--task` 的当前自然月口径：任务按截止日期归属月份，分子为当月已关闭任务，分母为当月已进入执行阶段的进行中与已关闭任务；待审核与已驳回不计入分子或分母。分母为零时显示「暂无可统计任务」，不显示 0%。
>
> 「本月截止任务」的四种状态计数 SHALL 使用等宽单元排列：窄屏手机宽度按 2×2 两行，可用宽度足够时改为单行 4 列；状态名称与计数 SHALL 完整呈现，SHALL NOT 截断、缩小字号或留下 3+1 的孤立行。

#### Scenario: 客观数据呈现
- **WHEN** 用户进入 AI 分析页面
- **THEN** 页面以卡片或图表呈现任务的时间与状态、日志记录等客观数据

#### Scenario: 客观数据来自既有记录
- **WHEN** 呈现客观数据
- **THEN** 数据由系统中的任务与日志计算得出，不需要用户另行录入

#### Scenario: 按自然月呈现完成率
- **WHEN** 页面呈现当前自然月的任务完成率
- **THEN** 按 `backend--task` 的当月截止日期、状态分子与分母口径计算，不纳入待审核或已驳回任务

### Requirement: 分析结果分为三个独立板块
AI 分析页面 SHALL 使用“个人画像”“近期建议”“职业规划建议”三个板块分别呈现对应的真实分析内容，不混为同一段正文。三个板块 SHALL 分别对应 `backend--ai-report` 固定的 `portrait`、`recentAdvice`、`careerAdvice` 三个字段，SHALL NOT 合并、拆分或另立板块。既有客观数据展示、报告归属和可见权限 SHALL 保留。

#### Scenario: 三个板块
- **WHEN** 页面呈现已有 AI 报告
- **THEN** 三个分析部分各有上述标题和各自内容，且内容分别来自三个固定字段，客观数据区域继续按原要求展示

### Requirement: 默认摘要并独立展开全文
每个板块初始 SHALL 显示摘要预览，点击后 SHALL 在当前页面展开全文，并提供本板块独立的展开／收起操作。多个板块 SHALL 可同时保持展开，操作一个板块 SHALL NOT 自动收起其他板块。

摘要预览 SHALL 取该板块原文中的完整首个要点（`- ` 开头的首行及其全部文本），SHALL NOT 截断这条文本、SHALL NOT 以省略号或限制行数裁切，也 SHALL NOT 另行调用模型生成摘要；内容只有一条要点时摘要即该条完整文本。预览与展开全文各自的溢出 SHALL 按 `frontend--design-language` 的多行文本块规则处理（独立纵向滚动、隐藏滚动条外观、不截断），单行内容按该规格的自动滚动与手动拖动规则处理。本要求 SHALL NOT 规定硬行数，也 SHALL NOT 要求新增后端字段或额外摘要调用。

#### Scenario: 初始摘要
- **WHEN** 三个分析板块首次呈现
- **THEN** 各自以摘要预览展示，并能通过明确的操作查看全文

#### Scenario: 摘要取完整首个要点
- **WHEN** 板块处于摘要状态
- **THEN** 预览为该板块原文首个要点的完整文本，未被省略号或限行截断；展开后可读到其余全部要点

#### Scenario: 单条要点与单行内容
- **WHEN** 该板块原文只有一条要点，或某行文本超出可用宽度
- **THEN** 摘要显示该条完整文本；超宽单行按 `frontend--design-language` 的自动滚动与手动拖动规则完整可读，不截断

#### Scenario: 同时展开
- **WHEN** 用户展开个人画像后，再展开近期建议
- **THEN** 两个板块均保持展开，职业规划建议的状态不被自动改变

#### Scenario: 独立收起
- **WHEN** 用户收起其中一个已展开板块
- **THEN** 仅该板块回到摘要，其他板块的状态保持不变

### Requirement: 全文采用统一且可完整阅读的层级
全文 SHALL 以板块标题、正文段落及条目组织阅读，采用统一的文字层级和间距。报告字段取值是按要点组织的文本时，每个以 `- ` 开头的行 SHALL 呈现为一个条目，编号与顺序保持内容原顺序；无可识别的条目结构时 SHALL 保留原文段落，不生成新的语义小节。

关键词强调 SHALL 适量，不改变原文结论或含义；超出可用高度的内容 SHALL 按 `frontend--design-language` 放在独立纵向可滚动区域内完整可读并隐藏滚动条外观，SHALL NOT 以省略号或限制行数截断；单行内容 SHALL 按该规格的自动滚动与手动拖动规则完整可读。

#### Scenario: 已有条目内容
- **WHEN** 报告字段内容包含 `- ` 开头的条目行或普通段落
- **THEN** 以清晰条目或短段落呈现，样式和间距在三个板块间一致，顺序与含义不变

#### Scenario: 纯文本与长内容
- **WHEN** 内容只有普通段落，或展开全文超过页面可用高度
- **THEN** 保留段落并在独立纵向滚动区域内读完，滚动条外观隐藏且内容不被截断，不伪造小节

### Requirement: 预览与排版不编造分析内容
摘要预览 SHALL 取对应字段原文的完整首个要点，前端 SHALL NOT 截断该要点文本，SHALL NOT 添加模型未返回的结论、行动、发展阶段或评分。展示层级 SHALL NOT 新增后端字段或额外 AI 摘要调用；后端输出已固定为 `portrait`、`recentAdvice`、`careerAdvice` 三个字符串字段（见 `backend--ai-report`），页面 SHALL 以其原始文本承载三个板块与摘要。

#### Scenario: 摘要来源
- **WHEN** 板块处于摘要状态
- **THEN** 预览为对应字段原文的完整首个要点，展开后可阅读原始完整内容，不出现前端新增的分析结论

#### Scenario: 字段缺失不补内容
- **WHEN** 读取到的报告缺少某个板块字段或该字段取值为空
- **THEN** 如实呈现该板块内容缺失，不自行新增字段或编造内容，也不以其他板块内容顶替

### Requirement: 报告日期与生成失败如实呈现
AI 分析页面 SHALL 呈现所展示报告对应的报告日期，使该内容对应的生成时事实可见；报告日期 SHALL 按 `frontend--design-language` 的日粒度格式 `YYYY.MM.DD 周X` 呈现，星期 SHALL 与该日真实星期一致。报告生成失败时页面 SHALL 明确呈现失败，SHALL NOT 把旧报告标为本次生成的结果，SHALL NOT 以空内容替代失败提示。

#### Scenario: 注明报告日期
- **WHEN** 页面呈现一份 AI 报告
- **THEN** 同时以 `YYYY.MM.DD 周X` 显示该报告的报告日期且星期真实，用户可据此判断内容对应的生成时间

#### Scenario: 生成失败如实呈现
- **WHEN** 同一天已存在旧报告而本次生成失败
- **THEN** 页面提示本次生成失败，旧报告按其报告日期继续可读，不被标为本次结果

#### Scenario: 当天没有报告
- **WHEN** 目标用户当天还没有报告
- **THEN** 三个板块如实呈现「没有报告」，不显示默认画像或建议

## Related Specifications

- [画像与建议的生成、呈现要求](../backend--ai-report/spec.md)
- [报告与可见范围](../backend--ai-report/spec.md)

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| AI分析报告 | Epic | [71163458 AI 分析报告](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | 呈现客观数据、分析结果分为三个独立板块、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容、报告日期与生成失败如实呈现 |
| AI分析报告 | Feature | [71163471 系统触发与输入上下文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163471) | 分析结果分为三个独立板块 |
| AI分析报告 | Story | [71163482 生成并分板块呈现画像、近期建议与职业规划建议](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163482) | 分析结果分为三个独立板块 |
| AI分析报告 | Feature | [71163507 AI 分析页面呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163507) | 呈现客观数据、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容、报告日期与生成失败如实呈现 |
| AI分析报告 | Story | [71163509 展示任务完成率与日志客观数据](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163509) | 呈现客观数据 |
| AI分析报告 | Story | [71163511 三板块摘要预览、独立展开与统一阅读层级](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163511) | 默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、报告日期与生成失败如实呈现 |
| AI分析报告 | Story | [71163513 预览与排版不编造分析内容](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163513) | 预览与排版不编造分析内容 |
