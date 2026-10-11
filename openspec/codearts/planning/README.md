# 项目需求总览与四周整组走向

项目：[爱与正义的火箭队](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)。在「需求管理 → 规划」中查看思维导图和甘特图。

两个原生规划已创建并经过只读回读验收：

| 规划名称 | 类型 | 真实规划 ID |
|---|---|---|
| 项目需求总览 | 思维导图 | `61107cb2bddd4fc0877879a8231f2054` |
| 四周整组走向（暂定） | 甘特图 | `5ed23b7f6669474583a8cb9b33599ea8` |

思维导图沿用现有 12 个 Epic → 59 个 Feature → 146 个 Story 的需求层级；模块同时包含所关联的后端与前端需求。两个规划建立于初始化批次：本轮 43ab430c 同步新增的 3 个 Feature / 9 个 Story **未导入规划**（规划未改动），但 12 个 Epic 的身份、关联与日期已重新回读核对。

甘特图按 Epic 给出大致周区间。5 人每周各有 3 个完整工作日，整组每周可投入约 15 人天，四周约 60 人天。日期暂按 **2026-10-12 至 2026-11-08** 展示；这是容量参考和推进方向，尚未估算各模块工作量。

| 周次 | 大致走向 |
|---|---|
| 第 1 周 | 基础准备：身份、权限与组织结构 |
| 第 2 周 | 核心业务：归属关系、目标、任务主链路 |
| 第 3 周 | 业务闭环与联调：任务审核和关联、日志、AI 报告 |
| 第 4 周 | 联调收口、回归与缓冲 |

公共能力贯穿四周，已完成的基础设施不重复安排。各模块可以并行推进；此图不分配个人，不给 Story 或 Task 排日期。

具体 Epic 周区间见 [排期草稿](schedule/schedule-draft.md) 与轻量 JSON `schedule/schedule-draft.json`；需求层级（12 Epic / 59 Feature / 146 Story / 217 工作项）来自 [`../manifest.json`](../manifest.json)。`verify_live.py` 不传 `--manifest` 时**默认读当前仓库清单**（不退回缓存镜像树）；显式传其它路径仍以该路径为准。

## 非日期基线的推进（43ab430c 同步）

本轮同步按最终 SPEC 契约重写了工作项描述（含 12 个 Epic），因此相对**首次非日期基线**（90b0673 时代）会出现且只出现 `description` 漂移。处理方式是**有记录地推进维护基线**，而不是放宽判定：

- 只读回读 12 个 Epic（`ShowIssueV4`），断言漂移字段只有 `description`、日期与排期草稿逐项相等；
- 首次基线原值追加到 `non_date_history`，批准记录写入 `non_date_advance`（含 `from_revision` / `to_revision` / 批准漂移 / 回读时间 / 快照 SHA256）；
- 之后才把 `before_non_date` 推进为本次真实回读的非日期快照（写日期前的漂移保护仍在，只是基准前移）；
- 推进前的 `remote-plans.json` 冻结在 `.cache/codearts/baseline-history/pre-43ab430c/planning/remote-plans.json`；用它跑 `verify_live --baseline <冻结文件>` **仍如实报 12 条 description 漂移**（负向对照），证明历史基线未被篡改、旧失败未被删除。

当前 43ab 验收报告（默认运行）：`ok=true`、`source_revision=43ab430caab7581a6404d875cc646d751836ee6d`、期望树来源为仓库 `manifest.json`、217 个工作项、2 个规划 ID 与 12 个 Epic 关联、12 个 Epic 日期与排期草稿一致、非日期字段零漂移。

真实规划 ID、关联回读与日期写入结果、统筹代理的独立只读验收都在本地缓存镜像（仓库不提交完整 API 响应）：

| 证据 | 缓存路径（仓库根相对） |
|---|---|
| 规划 checkpoint（2 个真实规划 ID、Epic 关联、日期写入、非日期基线推进记录） | `.cache/codearts/planning/api/remote-plans.json` |
| 独立只读验收（2 个规划、12 个 Epic 日期、217 项层级、零非目标漂移） | `.cache/codearts/planning/live-acceptance.json` |
| 推进前的规划基线冻结副本（负向对照仍报原漂移） | `.cache/codearts/baseline-history/pre-43ab430c/planning/remote-plans.json` |
| CLI 覆盖缺口与实测证据 | `.cache/codearts/planning/api/api-evidence.md` |

原需求内容与待决问题仍以 SPEC 和 QUESTIONS.md 为准；归档由其他成员另行处理。
