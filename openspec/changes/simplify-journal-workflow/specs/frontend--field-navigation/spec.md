## MODIFIED Requirements

### Requirement: 日志页与个人十大任务面互为两面，可翻转切换
日志入口 SHALL 提供两个面：**日志页**与**个人十大任务面**。页面右下角 SHALL 提供翻转切换控件（↔），用于在两面之间切换。

结构上：日志页 SHALL 展示上方当天编辑区及下方历史日志摘要，历史可只读阅读全文；个人十大任务面的内容 SHALL 由 `frontend--field-personal-top-tasks` 承载，本规格只约束两面关系与翻转控件。

翻转控件 SHALL 带**文字说明**（tooltip 一类），说明切换后将到达哪个面；文案 SHALL 随目标面变化、两面互不相同，SHALL NOT 让用户仅凭一个图标去猜它的作用。文案 SHALL 简短。

该入口 SHALL NOT 恢复全任务列表、全任务过滤或任务创建；全任务浏览 SHALL 由 `frontend--field-calendar` 的月周日视图承接，完整任务详情 SHALL 由 `frontend--field-task-detail` 承接。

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

## ADDED Requirements

### Requirement: 未选中页不产生常驻加载态与无效请求
外壳保活多个顶层页面时，**不在可见范围**的页面 SHALL NOT 呈现常驻加载动画，SHALL NOT 因不可见而发出无效请求；其加载 SHALL 在页面进入可见范围后才开始，并 SHALL 在离开可见范围时结束或被作废。

切回某页 SHALL 最多发起一次有意义的刷新或加载，SHALL NOT 叠加重复请求，也 SHALL NOT 让用户看到上一轮遗留的加载态。

本条 SHALL 由外壳对页面可见性与生命周期的判定保证，SHALL NOT 以列表分页或更换列表控件替代该判定；分页列表的加载合同另见 `frontend--design-language`。

#### Scenario: 未选中页没有常驻加载动画
- **WHEN** 某个顶层页面当前不在可见范围
- **THEN** 该页不呈现加载动画

#### Scenario: 未选中页不发无效请求
- **WHEN** 某个顶层页面当前不在可见范围
- **THEN** 该页不发出只有可见时才需要发出的请求

#### Scenario: 切回只加载一次
- **WHEN** 用户切回某个顶层页面
- **THEN** 该页最多发起一次有意义的刷新或加载，不叠加重复请求

#### Scenario: 加载随可见性结束
- **WHEN** 页面在加载过程中离开可见范围
- **THEN** 该加载不再呈现为进行中，切回后按当前数据决定是否需要重新加载

