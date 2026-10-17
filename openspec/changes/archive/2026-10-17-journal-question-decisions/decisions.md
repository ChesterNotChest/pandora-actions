# 日志问题答复归档

日期：2026-10-17。

| 问题 | 已确认结论 | 落点 |
|---|---|---|
| Q-80 | 当天逻辑删除的日志再次提交时恢复同一日志 id，更新原文并取消删除态；保留权限、当天限制和人日唯一。 | `backend--journal`、`JournalWriter`、`Journal` |
| Q-81 | 原文已保存、报告失败时保留现有组合响应：对应失败 HTTP 状态、`success=false`、`error`，并在 `data` 返回 `saved=true`、已保存日志及独立 `generation`。 | `backend--journal`、`standard--backend-server-foundation`；现有实现保留 |

相关未决问题已从根目录 QUESTIONS.md 清退。本次不新增删除或恢复接口，恢复由当天日志重新提交触发。验证结果见 verification.md。
