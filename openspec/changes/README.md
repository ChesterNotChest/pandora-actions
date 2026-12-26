# 任务进度索引

截至 2026-12-26，本批六项变更均已归档。现行需求见[主规格索引](../README.md)，新增变更可用 `openspec list` 查看。

## 2026-12-26 归档

本批已将六项剩余 changes 移入日期归档。实现类归档先核对现有代码与测试源码、再同步核实行为到主规格；未实施或未完成的追踪项保留原案，不扩写主规格。原 tasks.md 勾选进度保持原样。下表中的测试覆盖范围来自测试源码核对；本次未执行产品测试。

| change | 处理与核验 |
|---|---|
| [add-contract-recognition-and-salary](archive/2026-12-26-add-contract-recognition-and-salary/archive-review.md) | 合同字段识别实现与请求链路有代码、测试定位；将 PDFBox 逐页图片直传阿里云模型的已实现合同同步到员工合同及管理人员规格。任务清单仍为 0/6；真实模型识别和 Jenkins 内联流水线均未在本轮实跑。 |
| [bulk-assign-customer-permissions](archive/2026-12-26-bulk-assign-customer-permissions/archive-review.md) | 原任务 14/14。APP 客户授权的多选、统一配置、逐人提交、部分结果重试和到期保护逐条核对实现与对应测试定位，已同步客户详情主规格和映射。保留会员、对接记录及现存单人授权规则。 |
| [optimize-backend-connection-occupancy](archive/2026-12-26-optimize-backend-connection-occupancy/archive-review.md) | 原任务 21/21。任务相关用户锁、组织门闩边界及登录认证事务拆分按代码与测试源码核对，已同步 backend--task 和 backend--user。测试映射注明尚缺的直接并发与连接池测试情景。 |
| [optimize-notification-batch-permissions](archive/2026-12-26-optimize-notification-batch-permissions/archive-review.md) | 原任务 22/22。通知收件人筛查和资源批次权限检查按实现与已有断言核对，已同步 backend--notification、backend--role-permission。通知事件、用户可见范围与待办语义保持现有合同；测试映射标出未被专门断言的数据库读取细节。 |
| [refactor-resource-uuid-identifiers](archive/2026-12-26-refactor-resource-uuid-identifiers/archive-review.md) | 形式归档，原任务为 0/21。检查到用户、任务、客户和请求关联仍采用数值标识，UUID 改造未实施；不改当前主规格或业务数据。 |
| [sync-codearts-current-specs](archive/2026-12-26-sync-codearts-current-specs/archive-review.md) | 按部分完成归档，原任务为 0/8，change 设置 skip_specs: true。保留既有局部同步成果与历史核查材料，远端全量复验和历史规划基线仍未完成；本项没有主规格增量。 |

## 2026-11-25 与 2026-11-22 归档

- [员工端任务部门与负责人调整（分工 E）](archive/2026-11-25-align-task-department-e-field/)保留原任务清单，四份相关规格已同步。
- [管理端任务部门与负责人调整（分工 D）](archive/2026-11-22-align-task-department-d-admin/)保留设计与评审记录。

## 2026-11-23 归档

| 归档 | 范围与确认 |
|---|---|
| [align-task-department-a-organization-personnel](archive/2026-11-23-align-task-department-a-organization-personnel/archive-review.md) | 单值组织归属、人事生命周期、负责人任命、旧模型迁移退役及 A/B/C 写事务接入 |
| [align-task-department-b-task-permissions](archive/2026-11-23-align-task-department-b-task-permissions/archive-review.md) | 固定任务部门、当前负责人、顺延版本、动态审核、已完成冻结、派生归档、契约和客户端整合 |
| [align-task-department-c-notifications](archive/2026-11-23-align-task-department-c-notifications/archive-review.md) | 请求式通知、权限与候选细筛、仅开放请求补齐、数据库分页、个人读态和删除语义 |

本批同步 13 个 capability 的主规格与 Anvil sidecar；共享规格按 A、B、C 的不同要求合并，保留未变要求与历史追踪。测试执行范围、结果和剩余覆盖说明见各归档记录及 test-plan，不以映射勾选代替运行结果。

## 2026-11-03 归档

| 归档 | 范围与确认 |
|---|---|
| [align-task-list-fields-with-feishu](archive/2026-11-03-align-task-list-fields-with-feishu/verification.md) | 独立 review APPROVE（第三轮）；任务列表改为飞书五列数据表、默认只读我的任务、新增事件类型筛选；`GET /api/tasks` 新增 `mineOnly`/`eventType`，契约与生成客户端已刷新；后端 1036 项、前端 2874 项测试通过；截图待用户确认；2 个 capability 主规格与 sidecar 已同步 |
| [fix-task-list-scope-and-status-recheck](archive/2026-11-03-fix-task-list-scope-and-status-recheck/verification.md) | 按 PR #54 评审收口：普通列表固定我的任务、仅审核上下文保留范围切换、详情最终状态复核；前端全量 2879 项通过；用户要求归档，截图随变更归档；主规格与 `frontend--field-task-overview` 测试台账已同步 |
| [fix-edit-task-review](archive/2026-11-03-fix-edit-task-review/verification.md) | 独立 review APPROVE；4 个 capability 的主规格与 sidecar 已同步；后端定向测试与 `dart analyze` 通过；MySQL/Flutter 执行受本地环境限制，缺口见 verification；归档使用 `--skip-specs` 保留已同步主规格 |

## 2026-10-30 归档

| 归档 | 范围与确认 |
|---|---|
| [app-svg2-frontend](archive/2026-10-30-app-svg2-frontend/verification.md) | 用户截图审核通过，员工端浅色色板、SVG-2首页与小屏适配、45张截图；1,734项相关回归通过，更新既有PR #48（app-svg → dev） |

## 2026-10-24 归档

| 归档 | 范围与确认 |
|---|---|
| [improve-mobile-task-table](archive/2026-10-24-improve-mobile-task-table/verification.md) | 用户确认采用名字、标签、关联人三列表格及同行横向下拉筛选；标签和关联人前二及 +n，组合条件由服务端分页，相关 28 项测试通过 |
| [make-comments-append-only](archive/2026-10-24-make-comments-append-only/verification.md) | 所有任务与日志评论不可删除，移除各层删除/停用能力与canDelete，契约重生成，后端22项与前端94项相关测试通过 |

## 2026-10-21 归档

逐项核对当前代码、主规格及已有验证记录后归档。旧任务的退役与移交明确记入各自 `archive-review.md`，不将移交、共用页面或历史测试记录改写为本轮新增验证。

| 归档 | 范围 |
|---|---|
| [expand-ai-report-items](archive/2026-10-21-expand-ai-report-items/archive-review.md) | 报告条目展开及统一全文阅读样式 |
| [improve-report-revision-context](archive/2026-10-21-improve-report-revision-context/archive-review.md) | 报告修订上下文与当日任务感知 |
| [implement-task-frontend](archive/2026-10-21-implement-task-frontend/archive-review.md) | 任务前端历史清单与现行合同逐项核对 |
| [implement-user-and-ai-report-backend](archive/2026-10-21-implement-user-and-ai-report-backend/archive-review.md) | 用户及报告后端历史清单、认证模块移交 |
| [resolve-question-ledger](archive/2026-10-21-resolve-question-ledger/archive-review.md) | 问题台账现行合同核对、任务关联外键补齐 |

本轮 `openspec validate --all --strict` 为 49 项通过、0 失败。AI 摘要要求仅拆分结构，原文约束全部保留，已修复 dev Jenkins #27 的严格校验失败；没有通过放宽流水线校验规避问题。

## 2026-10-20 归档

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

2026-10-20 批次归档先核对主规格，再使用 `--skip-specs` 保留较新的已整合合同；缺少的两项契约生成规范已补入主规格。此前“暂不归档”的临时备注仍作为历史保留，本轮用户整理归档指示已覆盖该安排。2026-10-20 之前的归档保持原样。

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
