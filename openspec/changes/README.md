# 任务进度索引

整理日期：2026-10-20。现行合同以 [主规格索引](../README.md) 为准。清单勾选只代表原实施范围的完成记录，不能替代当前版本运行检查或独立质量审查。

## 仍活动的验收记录

| 变更 | 已勾选 / 总任务 | 保留原因与入口 |
|---|---|---|
| [implement-task-frontend](implement-task-frontend/tasks.md) | 0 / 19 | 页面实施、完整验证与交付验收尚未逐项回填；依赖解除不能自动推定实现完成。旧分支与已退役公司任务配置相关任务先保留，待负责人按当前合同逐项核对，不机械补勾。 |
| [implement-user-and-ai-report-backend](implement-user-and-ai-report-backend/tasks.md) | 33 / 35 | 3.6 登录/退出/管理端准入已移交认证模块，但清单未收口；6.7 归档未完成。保留交接事实，待确认模块验收引用后收口。 |
| [resolve-question-ledger](resolve-question-ledger/tasks.md) | 5 / 10 | 完整契约与页面适配、台账引用、物理外键、feat-task 同步及客户端验证仍未逐项确认。部分功能可能已有后续实现，仍须对应证据核对后更新，不凭代码合入推定全清。 |

## 本次归档

9 个全部任务已勾选的 change 已移至 `archive/2026-10-20-*`。原任务、设计、delta、覆盖矩阵和验证记录均随目录保留；各目录的 `archive-review.md` 说明归档前同步检查及后续规则替代关系。

| 归档 | 范围 |
|---|---|
| [recover-interrupted-report-attempts](archive/2026-10-20-recover-interrupted-report-attempts/verification.md) | 中断报告恢复、完整回归、Jenkins现状与独立产品验收证据 |
| [align-home-dashboard-content](archive/2026-10-20-align-home-dashboard-content/archive-review.md) | 首页内容、数据与后续交互修正 |
| [complete-admin-membership-flow](archive/2026-10-20-complete-admin-membership-flow/archive-review.md) | 组织与人员成员维护闭环 |
| [implement-frontend-specs](archive/2026-10-20-implement-frontend-specs/archive-review.md) | 前端分阶段实施与验证历史 |
| [improve-contract-generation](archive/2026-10-20-improve-contract-generation/archive-review.md) | 契约生成工具链与手动刷新流程 |
| [normalize-task-lifecycle-time-limits](archive/2026-10-20-normalize-task-lifecycle-time-limits/archive-review.md) | 生命周期、UTC、业务时区与文本上限 |
| [persist-report-attempts](archive/2026-10-20-persist-report-attempts/archive-review.md) | 报告尝试持久化 |
| [resolve-task-contract-gaps](archive/2026-10-20-resolve-task-contract-gaps/archive-review.md) | 任务查询及分阶段写入合同 |
| [restrict-goal-journal-permission-scope](archive/2026-10-20-restrict-goal-journal-permission-scope/archive-review.md) | 当时目标/日志权限实施范围收缩历史 |

本次归档先核对主规格，再使用 `--skip-specs` 保留较新的已整合合同；缺少的两项契约生成规范已补入主规格。此前“暂不归档”的临时备注仍作为历史保留，本轮用户整理归档指示已覆盖该安排。2026-10-20 之前的归档保持原样。

## 维护方式

完成活动清单时附对应版本与验证证据；已转交或退役的任务明确记载去向与原因，不伪造测试通过。归档前核对 delta 与当前主规格，避免旧 ADDED、固定东八区或已退役配置覆盖新规则。当前日期的归档同步结果见每份 `archive-review.md`。

## 历史归档清单的既有缺口

本次额外运行 `openspec validate --archived --strict --no-interactive`：38 份中 25 份通过（含首批 8 份；随后新增中断恢复归档单独验证），13 份旧归档因历史未勾任务失败。依据 `procedure--spec-naming` 的历史不追改要求，未伪造补勾或重写旧文件；归档位置不能证明这些历史任务已验收。

| 历史归档 | 未勾选数 |
|---|---|
| [2026-09-19-bootstrap-scaffold](archive/2026-09-19-bootstrap-scaffold/tasks.md) | 17 |
| [2026-09-19-commit-convention](archive/2026-09-19-commit-convention/tasks.md) | 2 |
| [2026-09-19-enable-tls](archive/2026-09-19-enable-tls/tasks.md) | 1 |
| [2026-10-09-containerize-and-ci](archive/2026-10-09-containerize-and-ci/tasks.md) | 42 |
| [2026-10-11-add-profile-logout](archive/2026-10-11-add-profile-logout/tasks.md) | 7 |
| [2026-10-11-improve-ai-report-presentation](archive/2026-10-11-improve-ai-report-presentation/tasks.md) | 7 |
| [2026-10-11-improve-calendar-views](archive/2026-10-11-improve-calendar-views/tasks.md) | 8 |
| [2026-10-11-improve-home-quadrants](archive/2026-10-11-improve-home-quadrants/tasks.md) | 5 |
| [2026-10-11-restrict-admin-login](archive/2026-10-11-restrict-admin-login/tasks.md) | 5 |
| [2026-10-11-simplify-journal-workflow](archive/2026-10-11-simplify-journal-workflow/tasks.md) | 9 |
| [2026-10-16-implement-organization-backend](archive/2026-10-16-implement-organization-backend/tasks.md) | 1 |
| [2026-10-16-improve-calendar-and-long-text-display](archive/2026-10-16-improve-calendar-and-long-text-display/tasks.md) | 19 |
| [2026-10-16-simplify-home-task-entry](archive/2026-10-16-simplify-home-task-entry/tasks.md) | 13 |

后续如需关闭这些历史验收缺口，应另建当前版本的验收记录并引用原档，原档保留为当时事实。
