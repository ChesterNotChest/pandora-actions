# 项目需求总览与四周整组走向

项目：[爱与正义的火箭队](https://devcloud.cn-north-4.huaweicloud.com/projectman/scrum/63a38a7675b34b5a8dfec42659837fe6/workitem/list)。在「需求管理 → 规划」中查看思维导图和甘特图。

两个原生规划已创建并经过只读回读验收：

| 规划名称 | 类型 | 真实规划 ID |
|---|---|---|
| 项目需求总览 | 思维导图 | `61107cb2bddd4fc0877879a8231f2054` |
| 四周整组走向（暂定） | 甘特图 | `5ed23b7f6669474583a8cb9b33599ea8` |

2026-12-02 已将新增的 7 个模块 Epic 分别关联到两个规划，写后回读均为 19 个 Epic，原有 12 个关联保留。工作项的 Feature／Story 层级由当前清单和工作项父子关系维护；本次仅增补规划根项，不改工作项日期。关联记录位于本地 `.cache/codearts/current/planning-association-current.json`。

2026-12-03 又将客户、会员定义、客户会员关系、客户任务关系、客户用户授权和劳动合同 6 个 Epic 分别关联到两个规划；写后各回读 25 个 Epic，既有 19 个关联保留。本次只增补规划根项，未修改日期。写前甘特规划的一次读取失败，重新读取确认仍缺少这 6 项后才写入；本轮关联状态保存在 `.cache/codearts/current/planning-association-checkpoint.json`。

后续增补可用 `plan_tool.py assoc --key plan.mind --checkpoint .cache/codearts/current/planning-association-checkpoint.json` 先查看缺失项，明确应用时加 `--apply`；`plan.gantt` 同理。工具先验证规划身份并读取现有关联，只导入缺失 Epic，写后回读；结果不明确时不盲目重试。这个 checkpoint 只记录当前规划身份和关联，不包含历史日期或非日期基线，不能用于代替排期验收。

初始化批次曾有 12 个 Epic → 59 个 Feature → 146 个 Story；该数字是历史快照，不是当前清单规模。当前清单还包含明确标记的退役历史工作项，保留其 ID 以供追溯，不将其视为现行 Requirement 覆盖。

甘特图按 Epic 给出大致周区间。5 人每周各有 3 个完整工作日，整组每周可投入约 15 人天，四周约 60 人天。日期暂按 **2026-10-12 至 2026-11-08** 展示；这是容量参考和推进方向，尚未估算各模块工作量。

| 周次 | 大致走向 |
|---|---|
| 第 1 周 | 基础准备：身份、权限与组织结构 |
| 第 2 周 | 核心业务：归属关系、目标、任务主链路 |
| 第 3 周 | 业务闭环与联调：任务审核和关联、日志、AI 报告 |
| 第 4 周 | 联调收口、回归与缓冲 |

公共能力贯穿四周，已完成的基础设施不重复安排。各模块可以并行推进；此图不分配个人，不给 Story 或 Task 排日期。

原 12 个 Epic 的暂定周区间见 [排期草稿](schedule/schedule-draft.md) 与轻量 JSON `schedule/schedule-draft.json`；后续新增的 13 个 Epic 尚未取得可用于排期的已确认日期，不据此虚构时间。当前需求层级以 [`../manifest.json`](../manifest.json) 为准。`verify_live.py` 不传 `--manifest` 时**默认读当前仓库清单**（不退回缓存镜像树）；显式传其它路径仍以该路径为准。

## 非日期基线的推进（43ab430c 同步）

本轮同步按最终 SPEC 契约重写了工作项描述（含 12 个 Epic），因此相对**首次非日期基线**（90b0673 时代）会出现且只出现 `description` 漂移。处理方式是**有记录地推进维护基线**，而不是放宽判定：

- 只读回读 12 个 Epic（`ShowIssueV4`），断言漂移字段只有 `description`、日期与排期草稿逐项相等；
- 首次基线原值追加到 `non_date_history`，批准记录写入 `non_date_advance`（含 `from_revision` / `to_revision` / 批准漂移 / 回读时间 / 快照 SHA256）；
- 之后才把 `before_non_date` 推进为本次真实回读的非日期快照（写日期前的漂移保护仍在，只是基准前移）；
- 推进前的 `remote-plans.json` 冻结在 `.cache/codearts/baseline-history/pre-43ab430c/planning/remote-plans.json`；用它跑 `verify_live --baseline <冻结文件>` **仍如实报 12 条 description 漂移**（负向对照），证明历史基线未被篡改、旧失败未被删除。

43ab 批次的历史验收结果为 `ok=true`、217 个工作项和 12 个 Epic；该结果不能证明当前新增项的日期或非日期基线。本轮关联结果与历史日期基线分开记录，完整规划验收仍须恢复历史基线并核对当前状态。

以下是历史批次使用的本地缓存路径；缓存不随仓库提交，本机缺失时不得将历史结果视为已重新验收：

| 证据 | 缓存路径（仓库根相对） |
|---|---|
| 规划 checkpoint（2 个真实规划 ID、Epic 关联、日期写入、非日期基线推进记录） | `.cache/codearts/planning/api/remote-plans.json` |
| 独立只读验收（2 个规划、12 个 Epic 日期、217 项层级、零非目标漂移） | `.cache/codearts/planning/live-acceptance.json` |
| 推进前的规划基线冻结副本（负向对照仍报原漂移） | `.cache/codearts/baseline-history/pre-43ab430c/planning/remote-plans.json` |
| CLI 覆盖缺口与实测证据 | `.cache/codearts/planning/api/api-evidence.md` |
| 本轮两个规划的增量关联和回读 | `.cache/codearts/current/planning-association-current.json` |

原需求内容与待决问题仍以 SPEC 和 QUESTIONS.md 为准；归档由其他成员另行处理。
