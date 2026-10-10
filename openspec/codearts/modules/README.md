# 模块审查结论（精简说明）

这里只保留各模块的**结论与未决范围**。初始化批次的 12 份完整审查记录（覆盖核对、边界、幂等验证、远端录入与关联阶段的细节）仍在本地缓存镜像 `.cache/codearts/modules/<module>/review.md`：**原文未改**，只在末尾附了一行「43ab430c 同步批次补充说明」（当时的规模与归属以当时为准）。本轮同步的证据在 `inventory.md`、`.cache/codearts/live-verification.json` 与 `.cache/codearts/audit/`。

## 结论

- **49 份主规格的 319 条 Requirement 全部被至少一个 Story 的 `sources` 覆盖**（`manifest.json` 逐条保存来源引用，`verify.py --require-remote --strict` 复核：业务表后端 11 份各自 100% 覆盖且归属唯一）。
- 12 个模块各 1 个 Epic；Feature 与 Story 按能力与可验收行为划分，共 **59 Feature / 146 Story**。父子层级、tracker 类型、分类模块与远端一致；项目级实时列表 ID 集合 217/217 完全一致。
- 共享前端规格按页面行为分段归属到承担模块（如 `frontend--field-personal-top-tasks` 的列表呈现归 task、关联人事实与手选顺序归 task-user；`frontend--admin-organization` 的人员/部门/团队分段），不重复创建同一来源 key。
- **跨模块聚合已登记**（`audit/verify.py` 的 `CROSS_MODULE_AGGREGATES`）：公共能力对 11 张业务表的「计数 / 统一错误族」横切要求承担覆盖，表的所有权与全量 Requirement 覆盖仍属原模块；`task.story.admin-home-stats` 迁移到公共能力后保留历史 source key（`LEGACY_NODE_KEYS`），来源标识不漂移。
- 未创建 Task/Bug，未恢复职称、晋升通道、AI 日志拆解或活动衍生表；未改动既有工作项的负责人、状态、平台优先级、起止时间、工时、故事点与迭代。

| 模块 | 主规格（声明范围） | Feature / Story | 未决问题（Q 编号） |
|---|---|---:|---|
| user | `backend--user` + 2 非业务后端（data-access/security）+ 3 前端 | 3 / 11 | Q-60 |
| task | `backend--task` + 5 前端（含个人十大任务列表框架） | 8 / 17 | Q-61、Q-62、Q-64、Q-66、Q-67、Q-68 |
| journal | `backend--journal` + 2 前端（日志页、首页分段） | 3 / 8 | — |
| goal | `backend--goal` + 3 前端（首页分段、管理端目标页/归档页） | 5 / 7 | Q-66 |
| task-user | `backend--task-user` + 3 前端（关联人事实、个人十大任务、任务详情分段） | 4 / 9 | Q-66 |
| department | `backend--department` + 1 前端（组织页分段） | 3 / 4 | — |
| user-department | `backend--user-department` + 1 前端（组织页分段） | 2 / 3 | — |
| team | `backend--team` + 1 前端（组织页分段） | 3 / 5 | — |
| user-team | `backend--user-team` + 1 前端（组织页分段） | 3 / 3 | — |
| role-permission | `backend--role-permission` + 1 前端（管理端外壳） | 3 / 9 | — |
| ai-report | `backend--ai-report` + 1 前端 | 5 / 11 | Q-64 |
| common | 8 非业务后端 + 11 张业务表的横切聚合 + 7 前端 + 12 标准/流程 | 17 / 59 | Q-62、Q-66 |

## 未决范围（原样保留）

当前 `QUESTIONS.md` 的 10 个编号问题全部保留：Q-59、Q-60、Q-61、Q-62、Q-63、Q-64、Q-66、Q-67、Q-68、Q-69。它们分别挂在相关 Story 的 `pending_questions` 与模块顶层 `pending_questions`（明细见 `manifest.json` 的来源与缓存草稿），描述中只写已确认范围与待确认编号，未擅自确定公式、枚举、鉴权机制或界面取值。已关闭的编号不再出现在描述与关联区。

未决问题以 `QUESTIONS.md` 为准；本轮未改动 `QUESTIONS.md`，也未改动任何主 SPEC 正文（关联区除外）。