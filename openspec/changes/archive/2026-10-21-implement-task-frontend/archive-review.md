# implement-task-frontend 归档复核（2026-10-21）

## 结论

归档。schema 为 `spec-driven`，`.openspec.yaml` 声明 `skip_specs: true`，没有 delta spec；本变更只把既有页面合同落成实现，不修改主规格。归档只整理记录，不代替新的产品验收、逐场景测试审计或部署验收。

基线：worktree `21f1877`（dev，包含 `3158b61`）。前端既有证据为 21f1877 的完整 Flutter 2,355 项通过、`flutter analyze` 无问题、`dart format` 479 files（0 changed）；后端既有证据为 `3158b61` 的完整 771 项零失败零错误零跳过。本轮只读引用，没有重跑大套测试。文中 `.cache/...` 证据路径相对主仓库 `E:/AI/pandora-actions`，不是本 worktree 根。

## 旧合同与当前真源

本变更没有 delta 文件，以下“旧合同”指 proposal/design 起草时的页面假设。当前主规格与已归档的 `2026-10-20-implement-frontend-specs` 是较新真源；没有用旧 delta 或旧提案覆盖它们。

| 旧提案/设计中的假设 | 当前合同 | 处理 |
|---|---|---|
| 管理端提供“公司十大任务”手选、排序、逐条显示配置 | `frontend--admin-task` 明确不含该设置；`frontend--field-home` 右上自动读取 `GET /api/tasks/assigned/upcoming-home` | 已按 Q-107 退役，不恢复；本变更任务清单也不保留配置实施项 |
| 任务编辑把内容与关联人作为一次原子写入 | `frontend--field-task-detail` 要求按草稿变化选择内容/关联人端点，内容阶段成功后关联人阶段失败须如实提示部分保存 | 以当前分阶段合同为准；页面测试 `部分成功如实说明内容已保存、关联人更新未完成` |
| 详情只显示“进度”而未固定四状态语义 | `frontend--field-task-detail` 要求直接显示待审核/已驳回/进行中/已关闭，不换算百分比 | 以当前四状态合同为准 |
| 页面尚不存在，需从零实现 | 已由 `archive/2026-10-20-implement-frontend-specs` 交付页面与真实 API 装配；后续契约修订再同步 | 本变更保留历史提案，不重写作者原文；实际实现证据指向该归档及当前代码 |
| 可选字段清空语义待定 | `frontend--admin-personnel` 已落定“留空年龄保持 Q-117 语义” | 根 `QUESTIONS.md` 当前 0 条，计数一致 |

受影响的当前主规格：`openspec/specs/frontend--admin-task/spec.md`、`frontend--field-personal-top-tasks/spec.md`、`frontend--field-task-detail/spec.md`、`frontend--field-calendar/spec.md`、`frontend--field-home/spec.md`。它们没有被本变更改写；本次也没有新建或更新主 `test-plan.md`，因为本变更没有 delta、没有现存主台账，且任务勾选不构成逐场景覆盖证据。

## 逐项证据

| 任务 | 证据 | 结论 |
|---|---|---|
| 1.1 生成客户端 | 2026-10-20 20:14 生成记录：`pub get` 与两次 `build_runner` 退出 0，生成物零漂移（`.cache/feat-task-dev-sync/contracts/generation-20261020-201321/logs/summary.json`）；当前两份契约快照 SHA256 均为 `3C41595033DEA82322CC0127653832C90096A21AA408BE01DB4827353948D413`；提交 `a341eda` 同步生成物 | 完成 |
| 1.2 页面只用生成客户端 | `lib/` 非生成代码未见页面手拼 `/api/tasks`；任务/详情/日历/首页适配器均调用 `apiTasks*`；全量 2,355 项通过 | 完成 |
| 2.1 管理端列表 | `admin_task_page_test.dart`：真实状态/来源/日期、状态筛选、分页末页；`task_rules_test.dart`：来源相对当前用户且两端一致 | 完成 |
| 2.2 新建/编辑/逻辑删除 | `admin_task_page_test.dart` 新建、编辑、删除；后端 `TaskDeletionTest` 四项（详情/集合不可见、权限、未知任务、已关闭仍逻辑删除） | 完成 |
| 2.3 审核/终止入口 | `admin_task_page_test.dart` 与 `admin_task_detail_page_test.dart` 的同级不可审、非创建者不可终止；后端 `TaskPermissionTest`、`TaskReviewTest` | 完成 |
| 3.1 个人十大列表 | `personal_top_tasks_page_test.dart` 读取成功、只读、标题进详情；`field_journal_flip_test.dart` 两面只切换可见面、另一面保活但不同时可见；`personal_top_tasks_controller_test.dart` 关联移除后刷新不残留 | 完成 |
| 4.1 详情可见属性 | `task_detail_page_test.dart`：名称/进度/详情/关联人/截止时间在场，无优先级/百分比，四状态如实呈现 | 完成 |
| 4.2 关联人 | `task_detail_page_test.dart`：真实选择、目录未接入时如实失败、部分保存反馈；后端 `TaskUserApiTest` | 完成 |
| 4.3 三入口同一详情 | 三入口均经 `FieldPageActions.openTaskDetail`/`FieldRoutes.taskDetailPath` 到同一 `FieldTaskDetailPage`；`task_detail_return_test.dart`、`field_calendar_page_test.dart`、`home_page_test.dart`、`personal_top_tasks_page_test.dart` 覆盖进入；属性由 `task_detail_page_test.dart` 覆盖 | 完成；未单独做三入口同屏属性对照，记录为验证句式差距 |
| 5.1 月视图上限 | `field_calendar_page_test.dart`：默认月视图、三条内无省略号、五条显示前三条与省略号 | 完成 |
| 5.2 周/日/逐级返回 | 同上：周一起始、日视图完整任务、日返回周/周返回月 | 完成 |
| 5.3 年月确认/回到本月 | 同上：确认才切换、取消/点外不切换、回到本月按需出现 | 完成 |
| 5.4 加载/失败整月平铺 | 同上：首取加载中与失败态均保持整月网格 | 完成 |
| 6.1 首页 upcoming-home | `home_api_test.dart` 断言专用端点；`home_controller_test.dart` 今天/未来、十条上限、保留关闭态；`home_page_test.dart` 只读、点击进详情 | 完成 |
| 6.2 四宫格定高 | `home_page_test.dart` 四格严格等大定高；`home_density_test.dart` 两行两列等高、状态不改卡片高度；`home_narrow_layout_test.dart` 1.3 字号 | 完成 |
| 7.1 全量验证 | 21f1877：`.cache/ai-report-item-expansion/.cache/full-flutter-test.log` 2,355 通过；`flutter-analyze.log` 无问题；`dart-format-check.log` 0 changed | 完成（只读引用） |
| 7.2 台账计数 | 根 `QUESTIONS.md` 七类与合计均为 0；Q-117 已由 `frontend--admin-personnel` 承接 | 完成 |
| 7.3 提交分支/格式 | `a341eda` 含于 `feat-task` 与 `dev`，不含 `origin/master`；提交信息为 `- AMEND ...` | 完成；未重跑 githook |
| 7.4 归档 | `openspec archive implement-task-frontend --skip-specs --yes` | 完成 |

## 未覆盖与边界

- 本复核没有逐条重跑每个测试文件；2,355 项全量通过只证明该基线回归通过，不等于每个 Scenario 都有独立断言。逐项映射只覆盖本清单列出的行为。
- 4.3 的验证句式要求“三入口断言相同可见属性”，现有测试分别证明三入口进入同一详情页、详情页属性正确，没有单独的三入口同屏属性对照；这是测试证据差距，不是已发现的产品缺口。
- 未执行设备/浏览器 E2E、发布构建、部署或外部服务验收，不据本记录宣称这些通过。
- 未修改主规格或主 test-plan；未把本变更的勾选状态写成逐场景覆盖。

## 归档动作

目标：`openspec/changes/archive/2026-10-21-implement-task-frontend/`。移动后已把原指向 `../archive/2026-10-20-implement-frontend-specs/...` 的相对路径改为同级归档路径 `../2026-10-20-implement-frontend-specs/...`。作者原文、历史证据和 `.openspec.yaml` 原样保留。

`openspec archive` 对 proposal 的 `## Why（起草背景）` 标题报了非阻塞的“缺少精确 `## Why` 标题”格式警告；`openspec validate` 通过，正文与历史未改写，故保留原文并在本记录标明。
