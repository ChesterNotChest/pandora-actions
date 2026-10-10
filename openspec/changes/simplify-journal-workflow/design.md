## Context

按 master 的日志、报告、用户和权限表合同，以及本轮确认进行对齐。历史日期限制、原文先入库、紧凑列表和退出登录保留。

## Goals / Non-Goals

**Goals**：不生成日志条，保留手动任务引用；任务四状态和审核职责清晰；进度及个人统计保留位置，口径待定。

**Non-Goals**：代码实施、数据库物理删除、虚构统计值、未确认算法或新鉴权方案。

## Decisions

- 日志当日编辑和历史只读由 backend--journal 的东八区保存日期核验。
- 报告生成归 backend--ai-report，权限归 backend--role-permission；旧 backend--ai-analysis、backend--access-control 和重复权限表不再作为有效主规格。
- 手动 @任务不依赖 AI 拆解；历史日志条数据保留，不恢复生成或业务入口。
- 任务详情保留进度位置，个人页保留热力图与工作量区域；未确认时提示“统计口径待定”，不生成数值。
- 不将管理员管理端准入当作全部业务权限，不恢复职称或晋升通道。

## Risks / Trade-offs

待定统计见 QUESTIONS.md Q-60/Q-61，报告 JSON 见 Q-43；不替需求方补公式或字段。

## Migration Plan

只同步已确认规格和引用，保留历史归档、原文与历史数据；代码须另行授权实施。
