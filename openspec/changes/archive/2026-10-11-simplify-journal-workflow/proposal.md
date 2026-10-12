## Why

日志与任务界面保持简洁，同时吸收 master 已确认的表合同；取消 AI 日志条拆解，但恢复手动任务引用。后续答复已明确个人统计使用日志日期与引用任务，任务进度直接表达状态。

## What Changes

- 保留日志入口的两面翻转：日志面为当天日志编辑与全部历史只读阅读，另一面改为「个人十大任务」；手动 @任务引用保留，不生成衍生日志条。翻转控件补文字说明。
- 服务端按东八区写入时日期限制历史修改，原文先保存，报告失败不回滚。
- 全任务浏览与过滤由视图页的月周日视图承接，不在日志入口恢复全任务列表；独立详情页呈现四状态，进度区域直接显示状态且不换算百分比。
- 外壳保活时未选中的顶层页不产生常驻加载态与无效请求；分页列表按视口可见需求加载，具备取消、复用、错误、空、结束与切回状态。
- 日期格式统一为日粒度 `YYYY.MM.DD 周X`、月粒度 `YYYY.MM`。
- 进度区域直接显示四状态；活跃度与工作量按当前自然月日志及任务引用统计，不伪造值。
- 权限及报告生成分别统一到 backend--role-permission、backend--ai-report；已有日志条数据停用保留。

## Capabilities

### New Capabilities

- `frontend--field-task-detail`: 完整任务详情、真实四状态及状态型进度。
- `frontend--field-personal-top-tasks`: 日志入口翻转的另一面，本人自选最多十条关联任务。

### Modified Capabilities

- `frontend--field-journal`: 以上确认行为及相应依赖清理。
- `frontend--field-task`: 以上确认行为及相应依赖清理。
- `frontend--field-navigation`: 两面关系改为日志面与个人十大任务面、翻转控件文字说明、未选中页无常驻加载态。
- `backend--journal`: 以上确认行为及相应依赖清理。
- `backend--ai-report`: 以上确认行为及相应依赖清理。
- `backend--task`: 以上确认行为及相应依赖清理。
- `frontend--field-profile`: 以上确认行为及相应依赖清理。
- `backend--role-permission`: 以上确认行为及相应依赖清理。
- `backend--journal-piece`: 以上确认行为及相应依赖清理。

日期格式与分页列表加载属跨页面共用约定，其规格改动归 `improve-calendar-views` 的 `frontend--design-language`；本变更只引用，不重复定义。

## Impact

本次对齐不实现代码或数据库，不删除历史数据。完整四状态和审核业务由 backend--task 承载；退休 backend--journal-piece 不恢复日志条。台账正文仅见 QUESTIONS.md。
