# 模块审查结论（精简说明）

这里只保留各模块的**结论与未决范围**。12 份完整审查记录（覆盖核对、边界、幂等验证、远端录入与关联阶段的细节）在本地缓存镜像 `.cache/codearts/modules/<module>/review.md`，与 `draft.json` / `remote.json` 同构保存；仓库不再重复保存过程性长文。

## 结论

- 44 份主规格的 243 条 Requirement 全部被至少一个 Story 的 `sources` 覆盖（`manifest.json` 逐条保存来源引用；`verify.py --require-remote --strict` 复核）。
- 12 个模块各 1 个 Epic；Feature 与 Story 按能力与可验收行为划分，共 56 Feature / 137 Story。父子层级、tracker 类型、分类模块与远端一致。
- 共享前端规格按页面行为分段归属到承担模块（如 `frontend--admin-organization` 的人员/部门/团队分段），不重复创建同一来源 key。
- 未创建 Task/Bug，未恢复职称、晋升通道、AI 日志拆解或活动衍生表。

| 模块 | 主规格 | Feature / Story | 未决问题（Q 编号） |
|---|---|---:|---|
| user | backend--user + 3 前端 | 3 / 10 | Q-42、Q-60、Q-63 |
| task | backend--task + 6 前端 | 8 / 18 | Q-45、Q-56、Q-58、Q-61、Q-62、Q-64、Q-67、Q-68、Q-69 |
| journal | backend--journal + 2 前端 | 3 / 8 | Q-56 |
| goal | backend--goal + 1 前端 | 4 / 5 | Q-66 |
| task-user | backend--task-user + 3 前端 | 4 / 8 | Q-44、Q-62 |
| department | backend--department + 1 前端 | 3 / 4 | Q-47 |
| user-department | backend--user-department + 1 前端 | 2 / 3 | Q-47 |
| team | backend--team + 1 前端 | 3 / 5 | Q-47 |
| user-team | backend--user-team + 1 前端 | 3 / 3 | Q-47 |
| role-permission | backend--role-permission + 1 前端 | 3 / 9 | Q-42、Q-67 |
| ai-report | backend--ai-report + 1 前端 | 5 / 11 | Q-43、Q-51、Q-59、Q-64 |
| common | 7 后端 + 10 标准/流程 + 6 前端 | 15 / 53 | Q-48、Q-49、Q-52、Q-56、Q-58、Q-59 |

## 未决范围（原样保留）

21 个编号问题全部保留：Q-42、Q-43、Q-44、Q-45、Q-47、Q-48、Q-49、Q-51、Q-52、Q-56、Q-58、Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69。它们分别挂在相关 Story 的 `pending_questions` 与模块顶层 `pending_questions`（明细见 `manifest.json` 的来源与缓存草稿），描述中只写已确认范围与待确认部分，未擅自确定公式、枚举、鉴权机制或界面取值。

未决问题以 `QUESTIONS.md` 为准；本轮未改动 `QUESTIONS.md`，也未改动任何主 SPEC 正文。