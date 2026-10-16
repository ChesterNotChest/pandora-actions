# 组织关系与任务规则问题答复归档

日期：2026-10-16。本记录归档已确认的需求答复；本次仅修改规格文档，不代表代码实现或 CodeArts 已更新。

| 问题 | 已确认结论 | 主规格落点 |
|---|---|---|
| Q-73 | “需要一直”按“需要一致”落实：团队负责人及成员必须具有团队所在部门的用户—部门关系。保留多对多关系，写入不得破坏一致性；不自动补建或删除部门关系。 | `backend--team`、`backend--user-team`、`backend--user-department`、`frontend--admin-organization` |
| Q-74 | 已有无部门团队不纳入迁移及兼容范围，编码阶段清洗数据库；本次仅记录决定，不实际清洗数据库。 | `backend--team`、`frontend--admin-organization` |
| Q-75 | 已有团队不允许改属其他部门，管理员与创始人也不得绕过；部门删除时其下团队一并逻辑删除。前端不提供改属入口，后端拒绝改属。 | `backend--team`、`backend--department`、`backend--role-permission`、`frontend--admin-organization` |
| Q-76 | 以当前权限矩阵为准：团队长与员工的任务一般增改采用创建者准则 `crt:edit:task`；不改变独立审核资格。 | `backend--role-permission` |
| Q-77 | 从已通过任务重新提交判定的变更条件中移除优先级，不恢复已废除字段。 | `backend--task` |

Q-73～Q-77 的已确认结论均已落实主规格，相关条目已从根目录 [QUESTIONS.md](../../../../QUESTIONS.md) 清退。部门及团队删除沿用全局逻辑删除合同，不扩大为删除用户或其业务数据；不新增成员关系物理清理规则。
