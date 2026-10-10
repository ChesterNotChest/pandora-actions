## REMOVED Requirements

### Requirement: 展示与当前用户相关的任务
**Reason**: 列表留在任务面，日志面仅在原文中手动引用任务。
**Migration**: 保留可以关联任务，不恢复AI拆解。

### Requirement: 日志页展示拆解出的日志条
**Reason**: 衍生实体已取消。
**Migration**: 保留原文与报告分析。

## MODIFIED Requirements

### Requirement: 日志的新增与历史查询
日志页面 SHALL 支持保存当天日志与查询当前用户全部历史日志。历史日志 SHALL 按日期倒序展示摘要并提供滚动条，可打开阅读全文，但不可修改。

历史摘要日期 SHALL 使用 `frontend--design-language` 的日粒度格式 `YYYY.MM.DD 周X`。摘要列表多于一屏时 SHALL 按 `frontend--design-language` 的分页加载合同加载，具备取消、复用、错误、空、结束与切回状态；列表不在可见范围时 SHALL NOT 预取。

#### Scenario: 新增
- **WHEN** 用户提交一条新日志
- **THEN** 该日志被保存，并可在历史中查到

#### Scenario: 查询历史
- **WHEN** 用户查看历史日志
- **THEN** 系统以日期倒序呈现本人全部历史日志摘要，可滚动查看并打开只读全文

#### Scenario: 历史摘要日期格式
- **WHEN** 查看历史日志摘要
- **THEN** 每条按 `YYYY.MM.DD 周X` 显示日期，星期与真实日期一致

#### Scenario: 历史多于一屏
- **WHEN** 历史日志摘要多于一屏
- **THEN** 滚动到已加载末尾附近时按分页合同继续加载，可到达全部历史，不重复请求同一页

#### Scenario: 报告失败仍可查询原文
- **WHEN** 用户已保存日志而后续报告生成失败
- **THEN** 如实提示报告失败，原文仍可在历史中只读查询

### Requirement: 当天编辑与历史阅读分区
日志面 SHALL 只展示日志：上方为当天日志的编辑区，下方为全部历史日志摘要列表。日期栏 SHALL 按 `frontend--design-language` 的日粒度格式 `YYYY.MM.DD 周X` 显示当天日期；日期栏右侧 SHALL NOT 保留修改按钮；当天编辑区 SHALL 保留保存及修改、重写同一条日志的操作。既有当天工作与未来计划内容结构保持不变。

#### Scenario: 当天修改或重写
- **WHEN** 用户在当天已有日志的情况下修改或重写并保存
- **THEN** 更新当天同一条日志，不创建第二条

#### Scenario: 日志面只显示日志
- **WHEN** 切换到日志面
- **THEN** 上方显示当天日志，下方显示历史摘要，不混入任务列表或日志条，允许在原文中手动引用任务，也没有日期栏右侧修改按钮

#### Scenario: 阅读历史全文
- **WHEN** 用户打开某条历史日志摘要
- **THEN** 可以阅读全文，但没有修改、重写或保存历史变更的操作

