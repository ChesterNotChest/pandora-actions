# 项目需求总览与四周整组走向

项目：[爱与正义的火箭队](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)。在「需求管理 → 规划」中查看思维导图和甘特图。

两个原生规划已创建并经过只读回读验收：

| 规划名称 | 类型 | 真实规划 ID |
|---|---|---|
| 项目需求总览 | 思维导图 | `61107cb2bddd4fc0877879a8231f2054` |
| 四周整组走向（暂定） | 甘特图 | `5ed23b7f6669474583a8cb9b33599ea8` |

思维导图沿用现有 12 个 Epic → 56 个 Feature → 137 个 Story 的需求层级；模块同时包含所关联的后端与前端需求。

甘特图按 Epic 给出大致周区间。5 人每周各有 3 个完整工作日，整组每周可投入约 15 人天，四周约 60 人天。日期暂按 **2026-10-12 至 2026-11-08** 展示；这是容量参考和推进方向，尚未估算各模块工作量。

| 周次 | 大致走向 |
|---|---|
| 第 1 周 | 基础准备：身份、权限与组织结构 |
| 第 2 周 | 核心业务：归属关系、目标、任务主链路 |
| 第 3 周 | 业务闭环与联调：任务审核和关联、日志、AI 报告 |
| 第 4 周 | 联调收口、回归与缓冲 |

公共能力贯穿四周，已完成的基础设施不重复安排。各模块可以并行推进；此图不分配个人，不给 Story 或 Task 排日期。

具体 Epic 周区间见 [排期草稿](schedule/schedule-draft.md) 与轻量 JSON `schedule/schedule-draft.json`；需求层级（12 Epic / 56 Feature / 137 Story / 205 工作项）来自 [`../manifest.json`](../manifest.json)。

真实规划 ID、关联回读与日期写入结果、统筹代理的独立只读验收都在本地缓存镜像（仓库不提交完整 API 响应）：

| 证据 | 缓存路径（仓库根相对） |
|---|---|
| 规划 checkpoint（2 个真实规划 ID、Epic 关联、日期写入） | `.cache/codearts/planning/api/remote-plans.json` |
| 独立只读验收（2 个规划、12 个 Epic 日期、205 项层级） | `.cache/codearts/planning/live-acceptance.json` |
| CLI 覆盖缺口与实测证据 | `.cache/codearts/planning/api/api-evidence.md` |

原需求内容与待决问题仍以 SPEC 和 QUESTIONS.md 为准；归档由其他成员另行处理。
