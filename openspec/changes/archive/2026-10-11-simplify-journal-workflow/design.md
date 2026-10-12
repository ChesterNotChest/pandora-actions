## Context

按 master 的日志、报告、用户和权限表合同，以及本轮确认进行对齐。历史日期限制、原文先入库、紧凑列表和退出登录保留。

## Goals / Non-Goals

**Goals**：不生成日志条，保留手动任务引用；任务四状态和审核职责清晰；进度及个人统计保留位置，并使用后续答复确定的状态型进度和日志统计口径。

**Non-Goals**：代码实施、数据库物理删除、虚构统计值、未确认算法或新鉴权方案。

## Decisions

- 日志当日编辑和历史只读由 backend--journal 的东八区保存日期核验。
- 报告生成归 backend--ai-report，权限归 backend--role-permission；旧 backend--ai-analysis、backend--access-control 和重复权限表不再作为有效主规格。
- 手动 @任务不依赖 AI 拆解；历史日志条数据保留，不恢复生成或业务入口。
- 日志入口的第二面定为「个人十大任务」面（归 frontend--field-personal-top-tasks），翻转控件补文字说明；不在日志入口恢复全任务列表，全任务浏览由视图页的月周日视图承接。
- 外壳保活多个顶层页时，未选中页不产生常驻加载态与无效请求；该判定归 frontend--field-navigation，列表分页不替代它。
- 日期格式统一与分页列表加载合同归 frontend--design-language（规格改动在 improve-calendar-views），本变更只引用。
- 任务详情保留进度位置并直接显示四状态；个人页热力图按当前自然月每天是否有日志显示，工作量按同月日志引用任务去重计数。
- 不将管理员管理端准入当作全部业务权限，不恢复职称或晋升通道。

## Risks / Trade-offs

任务进度与个人统计分别引用 `backend--task`、`frontend--field-profile` 的已确认口径；报告 JSON 的键集合与输出判据引用 `backend--ai-report`。

## Migration Plan

只同步已确认规格和引用，保留历史归档、原文与历史数据；代码须另行授权实施。
