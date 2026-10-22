## MODIFIED Requirements

### Requirement: 日志页与个人十大任务面互为两面，可翻转切换
日志入口 SHALL 提供两个面：**日志页**与**个人十大任务面**。页面右下角 SHALL 提供翻转切换控件（↔），用于在两面之间切换。

日志页的当天编辑、独立历史列表与全文 SHALL 遵循 `frontend--field-journal`；个人十大任务面的内容 SHALL 遵循 `frontend--field-personal-top-tasks`。本规格只约束两面关系与翻转控件。

翻转控件 SHALL 带**文字说明**（tooltip 一类），说明切换后将到达哪个面；文案 SHALL 随目标面变化、两面互不相同，SHALL NOT 让用户仅凭一个图标去猜它的作用。文案 SHALL 简短。

该入口 SHALL NOT 恢复全任务浏览、全任务过滤或创建；全任务浏览归 `frontend--field-calendar`，详情归 `frontend--field-task-detail`。个人十大任务的独立选择列表只返回本人名单勾选结果，SHALL NOT 扩展为全任务浏览或新增顶层入口。

#### Scenario: 两个面
- **WHEN** 用户从底部导航进入日志入口
- **THEN** 呈现日志页或个人十大任务面其中之一

#### Scenario: 翻转
- **WHEN** 用户点击右下角的翻转控件
- **THEN** 在两面之间切换

#### Scenario: 翻转控件有文字说明
- **WHEN** 用户查看右下角的翻转控件（悬停、长按或首次呈现）
- **THEN** 出现说明文字，指出切换后到达的面，且两面文案不同

#### Scenario: 不恢复全任务列表
- **WHEN** 检查日志入口的两个面
- **THEN** 不出现全任务列表、全任务过滤或任务创建入口

#### Scenario: 选择子流程不是全任务浏览
- **WHEN** 检查个人十大任务面的任务选择列表
- **THEN** 它只选择并返回本人名单条目，不提供全任务浏览、不新增顶层入口，也不改动既有查看权限
