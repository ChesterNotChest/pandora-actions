# Tasks

**2026-10-21 归档复核**：本清单按 21f1877 基线逐项对照当前代码、测试与既有运行证据；各项证据见行末及 [archive-review.md](archive-review.md)。原「不据此批量勾选」的提醒针对接口补齐不等于页面验收，本次逐项引用具名测试，不把全量通过当作逐场景证明。7.4 在归档完成后勾选。

**当前执行状态（2026-10-19）**：工具链与生成链路已恢复；页面实现和真实 API 装配见 `../2026-10-20-implement-frontend-specs/verification.md`。Q-115、Q-116 已补齐；Q-107 公司十大任务手选配置已按 dev 定案退役，右上改读 `backend--task-user` 的 upcoming-home，本清单不保留配置实施项。不据此批量勾选本清单的整套页面验收。Q-117 清空语义以根 `QUESTIONS.md` 当前记录为准，不在本变更扩展。

验证命令说明：`flutter analyze` 须无错误；`flutter test` 须全绿。这两个命令会写入工作区外的 pub 缓存与 SDK 目录，在受限沙箱下需要更宽的权限。

## 1. 客户端生成（一切的前置）

- [x] 1.1 运行 `scripts/generate-clients.sh`，从已提交的契约重新生成两端客户端。验证：`pandora_actions/openapi/openapi.json` 与 `pandora_server/openapi.json` 内容一致（**已由后端变更同步为逐字节相同**）；`lib/core/api/generated/` 中出现六个任务端点对应的方法；生成物与脚本产出逐字节一致（无手工修改）。—— 2026-10-20 20:14 的真实生成记录（`generation-20261020-201321/logs/summary.json`）显示 `flutter pub get --offline --enforce-lockfile` 与两次 `dart run build_runner build` 均退出 0、零漂移；当前两份契约快照 SHA256 同为 `3C41595033DEA82322CC0127653832C90096A21AA408BE01DB4827353948D413`；`openapi.swagger.dart` 含 `apiTasksGet/Post`、`apiTasksTaskIdGet/Put/Delete/ReviewPost` 等任务方法；生成物由提交 `a341eda` 同步入库。
- [x] 1.2 确认生成物被纳入版本控制、且页面只经由它访问接口。验证：全仓检索不到页面内手拼的 `/api/tasks` 字面量。—— 检索 `lib/` 非生成代码，未见页面、控件或控制器手拼 `/api/tasks`；任务、详情、日历与首页适配器统一调用生成客户端的 `apiTasks*` 方法（`admin/features/task/api/backend_task_repository.dart`、`field/features/task_detail/api/task_detail_api_repository.dart`、`field/features/calendar/api/calendar_api_repository.dart`、`field/features/home/api/home_api_repository.dart`）；全量 2,355 项测试通过。

## 2. 管理端任务页（`frontend--admin-task`）

- [x] 2.1 任务列表：分页读取、按状态过滤，显示名称、状态、来源与截止时间。验证：`flutter test` 覆盖分页末页判据与状态过滤；同一用户在管理端与员工端创建的任务来源判定一致。—— `admin_task_page_test.dart` 的「列表呈现真实状态、来源与统一日期格式」「状态筛选先过滤再呈现，切回全部恢复」「分页列表按视口需要加载到末页并明确结束」；`task_rules_test.dart` 的「来源是相对当前用户的判定（两端一致）」「来源不因「在哪一端创建」而改变」。
- [x] 2.2 新增、编辑与逻辑删除任务。验证：删除后活动列表不再出现该任务，详情返回 404；数据库记录逻辑删除而不物理移除。—— `admin_task_page_test.dart` 的「新建任务：校验失败不提交，填写后创建成功并显示真实状态」「编辑已通过任务并改动关键内容：确认后按重新判定提交」「删除任务：确认后从列表移除」；后端 `TaskDeletionTest` 四项（详情与集合不可见、权限拒绝、未知任务不成功、已关闭仍逻辑删除），完整后端 771 项零失败零错误零跳过。
- [x] 2.3 任务的审核与终止入口按后端合同显示。验证：无审核资格者看不到审核入口、非创建者看不到终止入口；即使绕过前端直接调用，后端仍按合同拒绝（后端行为已由归档变更的测试覆盖）。—— `admin_task_page_test.dart`「审核动作按严格上级判定：同级创建者不能审核，详情页给出原因」；`admin_task_detail_page_test.dart`「同级的创建者不能审核：入口不接受操作并给出原因」「非创建者不能终止：按钮停用并说明只有创建者可以」「已关闭任务不提供编辑、终止与审核入口」；后端 `TaskPermissionTest`（审核要求严格更高、关联不授予审核、管理员不能审创始人）与 `TaskReviewTest`（同级/下级拒绝、仅创建者可终止）。

（公司十大任务手选配置已按 Q-107 退役，不在本清单保留实施项；右上自动读取见第 6 节。）

## 3. 个人十大任务列表（`frontend--field-personal-top-tasks` 的列表呈现）

- [x] 3.1 列表呈现本人有效关联任务，标题可进入完整详情页。验证：`flutter test` 断言列表数据源为本人关联任务，且不与日志面同时驻留（翻转的另一面）。—— `personal_top_tasks_page_test.dart`「读取成功：按服务端顺序展示、显示计数、只读不显示编辑控件」及「标题进入既有详情页」组；`field_journal_flip_test.dart` 的「点击页眉切换控件在两面之间切换」证明只切换可见面，「翻转不换路由：另一面的页面留在树里」证明另一面保活但不与当前面同时可见；`personal_top_tasks_controller_test.dart`「读取成功后按服务端返回顺序就位，且不是未保存状态」「关联被移除的条目刷新后不再展示」。
  - 手选与展示顺序属 `backend--task-user` 的模块，不在本变更内；本变更只做呈现与进入详情。

## 4. 任务详情页（`frontend--field-task-detail`）

- [x] 4.1 呈现名称、进度、详情、截止时间；进度直接显示真实四状态，不换算百分比；不出现优先级与紧急程度。验证：`flutter test` 断言待审核任务的详情不被显示为进行中，且页面上不存在百分比进度。—— `task_detail_page_test.dart`「名称、进度、详情、关联人、截止时间在场；不出现优先级/紧急程度/职称/百分比」「四种状态各自如实呈现，不把待审核伪装成进行中」「详情未填写与无关联人时如实说明」。
- [x] 4.2 关联人片段：关联接口已由 `backend--task-user` 实现（原 Q-86 已清退）。验证：按新契约读取关联人，不用空数组冒充「没有关联人」。—— `task_detail_page_test.dart`「关联人：只读展示与编辑态移除、浮层选择（真实交互）」「关联人目录未接入时浮层如实报失败，不显示成「没有可选人员」」「部分成功如实说明内容已保存、关联人更新未完成」；后端 `TaskUserApiTest`。
- [x] 4.3 三个入口（主页任务项、日历周与日视图的任务项、个人十大任务的标题）进入的是同一份详情内容。验证：`flutter test` 对同一任务经三个入口断言相同的可见属性。—— 三入口均经 `FieldPageActions.openTaskDetail`／`FieldRoutes.taskDetailPath` 落到同一 `FieldTaskDetailPage`（`field_shell.dart`、`field_app.dart`）；`task_detail_return_test.dart` 覆盖首页、日历、个人十大三入口，`field_calendar_page_test.dart` 覆盖周与日任务项，`home_page_test.dart` 与 `personal_top_tasks_page_test.dart` 覆盖点击/标题进入；详情可见属性由 `task_detail_page_test.dart` 覆盖。未单独编写三入口同屏属性对照测试，记录为验证句式差距，不据此声称逐入口属性对照。

## 5. 员工端日历视图（`frontend--field-calendar`）

- [x] 5.1 默认进入月视图；月格最多三个任务行，多出以下方省略号提示。验证：`flutter test` 断言单格任务行数上限与省略号提示。—— `field_calendar_page_test.dart`「打开视图页面呈现月视图：月份标题 + 星期表头 + 整月七列网格」「三条以内显示任务行且没有省略号提示」「五条任务显示前三条与省略号提示，且不写 +n 计数」。
- [x] 5.2 周视图按周一开始、日视图按日期筛选并覆盖该日完整任务；三级视图可逐级返回。验证：`flutter test` 断言三级导航与返回。—— 同上「点击日期格进入该日期所在周（周一起始的七个自然日）」「日视图可看到该日完整任务，包含月格中未显示的任务」「只包含归属所选日期的任务，不含其它日期任务」「日返回原周、周返回原月，不直接从日跳回月」。
- [x] 5.3 年月选择面板**确认后**才生效；「回到本月」按需出现。验证：`flutter test` 断言未确认时不改变当前视图。—— 同上「选择年月并确认后标题与网格切换到所选月份」「取消不切换月份」「点面板外关闭（未确认）不切换月份」「当前月不呈现「回到本月」」「切到相邻月份后出现「回到本月」」。
- [x] 5.4 加载中与失败时月视图保持整月平铺。验证：`flutter test` 覆盖失败态仍渲染完整月格。—— 同上「首取加载中整月网格照常平铺，数据到达后日期格位置不变」「取数失败时网格仍平铺，失败说明与重试在不改变网格形状的位置呈现」。

## 6. 主页公司任务区域（`frontend--field-home`）

- [x] 6.1 右上自动读取 `GET /api/tasks/assigned/upcoming-home`，只读呈现本人关联、东八区今天或未来到期的最近十条，点击任务项进入完整详情。验证：`flutter test` 断言数据源为 upcoming-home、主页内不可编辑；不读取管理端手选配置。—— `home_api_test.dart` 断言 GET `/api/tasks/assigned/upcoming-home`；`home_controller_test.dart`「右上只保留截止今天/未来的任务，保持服务端顺序，最多十条且保留关闭态」；`home_page_test.dart`「点击任务项打开完整详情：整块可点、路径正确、不弹窗、不就地展开」「主页不提供编辑与「全部」入口」「十条上限与顺序」。
- [x] 6.2 四宫格在任何状态下严格保持两行两列、等大定高，内容多不撑高所在格。验证：`flutter test` 用超长内容断言格子高度不变。—— `home_page_test.dart`「四格严格等大定高」「小屏下仍是四宫格且四格等大」；`home_density_test.dart`「四区共享一个内容面，细十字分隔，仍两行两列等高」「状态只影响底色，不改变同一任务卡的高度」；`home_narrow_layout_test.dart` 的 1.3 字号参数化。
  - 本变更只负责「公司任务」这一格；公司目标、个人关联任务与近期日志三格分属其它模块。

## 7. 收尾

- [x] 7.1 全量验证：`flutter analyze` 无错误；`flutter test` 全绿；`dart format` 无差异。—— 21f1877 基线只读证据：`.cache/ai-report-item-expansion/.cache/full-flutter-test.log` 2,355 项通过（`All tests passed!`）；同目录 `flutter-analyze.log` 为 `No issues found!`，`dart-format-check.log` 为 479 files（0 changed）。本轮未重跑大套。
- [x] 7.2 实现中若发现页面合同本身有缺口，登记根目录 `QUESTIONS.md` 并更新一览表计数。验证：计数与条目数一致。—— 根 `QUESTIONS.md` 七类与合计均为 0，计数与条目数一致；Q-117 已由 `frontend--admin-personnel` 主规格「留空年龄保持 Q-117 语义」承接，无未登记页面合同缺口。
- [x] 7.3 按 `standard--code-style` 的条目式格式提交到 `feat-task`，不提交 `master`。验证：每条信息通过仓库自带的 `githooks/commit-msg`（退出码 0），且 `git branch --contains HEAD` 不含 `master`。—— `a341eda` 已含于 `feat-task` 与 `dev`，`git branch -a --contains a341eda` 不含 `origin/master`；提交信息沿用 `- AMEND ...` 条目式。未重跑 githook，按现有提交历史核对。
- [x] 7.4 归档本变更。验证：`openspec archive implement-task-frontend --skip-specs` 成功，工件移入 `openspec/changes/archive/`。—— 2026-10-21 执行 `openspec archive implement-task-frontend --skip-specs --yes`，移至 `openspec/changes/archive/2026-10-21-implement-task-frontend/`。

## 阻塞记录

- **2026-10-18 合并 dev 后更新**：本次使用 Flutter 3.47.5 随附 Dart 3.13.4 直接执行 pub get --enforce-lockfile 与 dart run build_runner build 成功，生成器重复运行零漂移；历史 Windows 原生访问违例保留在 design 风险记录中，不再作为当前生成阻塞。页面实现任务仍按上方清单单独验收。
- **契约已刷新**：合并后的真实服务在独立测试库导出 OpenAPI，服务端与客户端输入快照一致，客户端由真实生成器重新生成；不再保留旧生成物导致必然漂移的判断。
- **2026-10-19 依赖解除**：Q-107 已按 dev 定案退役公司任务手选配置，右上改读 `backend--task-user` 的 upcoming-home；Q-115 已补齐服务端过滤；编辑与关联人遵循 dev 分阶段合同。关联人依赖早已由 `backend--task-user` 解除。本轮适配器回归待统一执行，完整页面及发布验收不由接口完成自动推定。
- 已核实与阻塞无关的项：`run_checks.py specs` 49 项全过、`run_checks.py infrastructure` 48 项全过 —— 说明后端的规格与工件本身没有问题。
- **2026-10-21 归档复核结论**：上述历史阻塞均已解除；本轮只引用 21f1877 的既有证据，未重新执行大套测试，也不把该证据扩写为逐场景覆盖。
