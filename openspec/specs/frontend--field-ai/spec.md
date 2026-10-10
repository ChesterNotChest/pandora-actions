# frontend--field-ai Specification

## Purpose

员工端 AI 分析页面保留任务与日志客观数据，分别展示个人画像、近期建议和职业规划建议；各板块默认原文摘要，独立展开或收起，全文采用统一阅读层级。分析内容、报告归属和权限仍由既有后端规格承载。

## Scope

- 规格类型：单页面。
- 对应对象：员工端 AI 分析页（客观数据及三个可独立展开的分析板块）。
- 实现状态：规格已确认；当前 master 未实现业务页面。

## Requirements

### Requirement: 呈现客观数据
AI 分析页面 SHALL 呈现客观数据，其中 SHALL 包含任务的时间与状态、以及日志的记录情况。

> 需求材料提到「待办完成率」。任务没有独立于「已关闭」的完成态（见 `backend--task`），故「完成率」按**已关闭占比**计算。

#### Scenario: 客观数据呈现
- **WHEN** 用户进入 AI 分析页面
- **THEN** 页面以卡片或图表呈现任务的时间与状态、日志记录等客观数据

#### Scenario: 客观数据来自既有记录
- **WHEN** 呈现客观数据
- **THEN** 数据由系统中的任务与日志计算得出，不需要用户另行录入

### Requirement: 分析结果分为三个独立板块
AI 分析页面 SHALL 使用“个人画像”“近期建议”“职业规划建议”三个板块分别呈现对应的真实分析内容，不混为同一段正文。既有客观数据展示、报告归属和可见权限 SHALL 保留。

#### Scenario: 三个板块
- **WHEN** 页面呈现已有 AI 报告
- **THEN** 三个分析部分各有上述标题和各自内容，客观数据区域继续按原要求展示

### Requirement: 默认摘要并独立展开全文
每个板块初始 SHALL 显示摘要预览，点击后 SHALL 在当前页面展开全文，并提供本板块独立的展开／收起操作。多个板块 SHALL 可同时保持展开，操作一个板块 SHALL NOT 自动收起其他板块。摘要长短不在本要求中固定行数。

#### Scenario: 初始摘要
- **WHEN** 三个分析板块首次呈现
- **THEN** 各自以摘要预览展示，并能通过明确的操作查看全文

#### Scenario: 同时展开
- **WHEN** 用户展开个人画像后，再展开近期建议
- **THEN** 两个板块均保持展开，职业规划建议的状态不被自动改变

#### Scenario: 独立收起
- **WHEN** 用户收起其中一个已展开板块
- **THEN** 仅该板块回到摘要，其他板块的状态保持不变

### Requirement: 全文采用统一且可完整阅读的层级
全文 SHALL 以板块标题、已有小节标题、正文段落及已有条目组织阅读，采用统一的文字层级和间距。原文已有小节与列表时 SHALL 清晰呈现，编号顺序保持内容原顺序；无小节结构时 SHALL 保留原文段落，不生成新的语义小节。

关键词强调 SHALL 适量，不改变原文结论或含义；长内容 SHALL 可纵向滚动完整阅读，SHALL NOT 只显示被截断的全文。

#### Scenario: 已有层级内容
- **WHEN** 报告内容包含小节、段落或条目
- **THEN** 以清晰标题、短段落或编号条目呈现，样式和间距在三个板块间一致，顺序与含义不变

#### Scenario: 纯文本与长内容
- **WHEN** 内容只有普通段落，或展开全文超过页面可用高度
- **THEN** 保留段落并可滚动读完，不伪造小节或永久截断内容

### Requirement: 预览与排版不编造分析内容
摘要预览 SHALL 来自对应结果的原文片段，前端 SHALL NOT 添加模型未返回的结论、行动、发展阶段或评分。展示层级 SHALL NOT 要求新增后端字段或额外 AI 摘要调用；若现有输出确实无法支撑所需展示，SHALL 先说明限制并取得输出约定调整的确认。

#### Scenario: 摘要来源
- **WHEN** 板块处于摘要状态
- **THEN** 预览为对应原文的片段，展开后可阅读原始完整内容，不出现前端新增的分析结论

#### Scenario: 输出结构不足
- **WHEN** 原输出缺少所需的小节或字段结构
- **THEN** 不自行新增字段或编造内容，先说明缺失，再单独确认是否调整后端输出约定

## Related Specifications

- [画像与建议的生成、呈现要求](../backend--ai-report/spec.md)
- [报告与可见范围](../backend--ai-report/spec.md)

## CodeArts 关联

项目：爱与正义的火箭队（63a38a7675b34b5a8dfec42659837fe6）

| 模块 | 层级 | CodeArts 链接 | 本 SPEC 覆盖范围 |
|---|---|---|---|
| AI分析报告 | Epic | [71163458 AI 分析报告业务表模块](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163458) | 呈现客观数据、分析结果分为三个独立板块、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Feature | [71163471 系统触发与输入上下文](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163471) | 分析结果分为三个独立板块 |
| AI分析报告 | Story | [71163482 生成并分板块呈现画像、近期建议与职业规划建议](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163482) | 分析结果分为三个独立板块 |
| AI分析报告 | Feature | [71163507 AI 分析页面呈现](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163507) | 呈现客观数据、默认摘要并独立展开全文、全文采用统一且可完整阅读的层级、预览与排版不编造分析内容 |
| AI分析报告 | Story | [71163509 客观数据区域呈现任务与日志数据](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163509) | 呈现客观数据 |
| AI分析报告 | Story | [71163511 三板块摘要预览、独立展开与统一阅读层级](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163511) | 默认摘要并独立展开全文、全文采用统一且可完整阅读的层级 |
| AI分析报告 | Story | [71163513 预览与排版不编造分析内容](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/task/detail/71163513) | 预览与排版不编造分析内容 |
