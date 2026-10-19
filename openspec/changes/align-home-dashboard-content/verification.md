# Verification — align-home-dashboard-content

## fix/ui-layout-audit 修复复核（2026-10-19）

本节记录以 `77b5bff` 为基线的后续修复，以下章节为此前阶段记录，不把其部署和 APK 验收用于证明本节。

- 日视图原先仅请求 `/api/tasks` 摘要，未使用详情中的接收人 ID，也未读取姓名；现通过既有任务详情与用户资料补全当前页。API 回归验证分页后再补全、重复人员合并、同名不同人、真实用户名兜底、刷新更新姓名、资料拒绝、字段异常、认证失效与有界并发。真实适配器到生产日视图的 360px/1.3 字号亮暗渲染和空名单/失败区分已通过，截图位于 `.cache/ui-audit/implementation-v3/calendar/people-aligned-360-1.3-{light,dark}.png`。
- 测试环境只读检查：8 条真实任务详情、9 条接收关系、2 名可解析人员均返回有效标识和姓名；未修改业务记录，不将管理员读取冒充全部职位或新分支部署验收。证据：`.cache/ui-audit/followup-20261019/calendar-people-live.json`。
- 日志「取消变更」已由主代理复核 controller 与截图，正文和引用同时恢复到可信基线，保存期间不取消。跨日刷新且今天另有本机草稿的组合曾复现覆盖昨日编辑，已修复并回归；日志套件 155 项通过。截图与专项报告位于 `.cache/ui-audit/followup-20261019/journal/`。
- 月周日滑移需经过主代理中间帧及完整前端检查。追加的抬手续接回归曾观察旧页从 -90px 跳回 0px；运行中启用减少动画曾留下 346px 半程位移。两条失败已对应修复，追加回归通过；完整门禁结果随后回填。

### 后端分支同步与 QUESTIONS 复核

| 分支 | 合并前 | 已吸收 dev | 合并并推送后 | 问题表述处理 |
|---|---|---|---|---|
| `feat-dept-team` | `6d12130` | `77b5bff` | `cacf02f` | 以 dev 更新后的台账为底保留 K 组 5 条；Q-102 按上游实际适配器落地清退并删除过时引言，Q-99～Q-101 与 K 组均保留；合计 40 |
| `feat-ai-user` | `f328b76` | `77b5bff` | `f1b280d` | K 组 11 条保留，仅 Q-feat-ai-user-02/03 的缺省日期表述更新为东八区业务当天；合计 46 |

主代理已查远端 SHA、合并父提交、干净工作树，确认两个分支相对 dev 都只差各自 `QUESTIONS.md`，没有额外业务代码差异。未将两个分支的 K 组混入本 UI 修复分支，也未将台账建议当作已采纳规则。

- 部门团队 DSH：组织专项 109 项、独立临时 MySQL 组织集成 17 项通过，规格 56 项通过；没有覆盖 Q-100/Q-101 的并发交错。报告 `.cache/sync-feat-dept-team-20261019/.cache/dev-sync/REPORT.md`。
- 用户 AI DSH：用户/认证/AI 专项 101 项通过，规格 56 项通过。扩大本机回归有 4 个 MySQL 认证环境 error、26 个 MySQL 门控跳过，未说成全绿；该分支业务源码与已在 Jenkins #11 通过 459 项测试的 dev 相同。报告 `.cache/sync-feat-ai-user-20261019/.cache/dev-sync/REPORT.md`。

### 最终本地门禁

- `python scripts/ci/run_checks.py frontend`：466 个 Dart 文件格式零改动、静态分析无问题、最终 2140 项测试全部通过；行覆盖率 18783/21319（88.10%）。日志 `.cache/ui-audit/followup-20261019/frontend-final-v3.log`。
- 日视图 API 专项 9 项通过，生产 Widget 到真实适配器的人员信息回归 3 项通过；完整前端门禁包含这些用例。
- 月周日动效专项覆盖方向和中间帧、固定页眉、连续翻阅、层级返回、减少动画、长标题与纵向刷新；主代理额外加入的抬手续接、运行中关闭动画、页面被覆盖后立即返回 3 项回归也已通过。DSH 报告记录其最终 127 项日历全套结果，随后主代理补入可见性回归并纳入完整门禁。截图及报告位于 `.cache/ui-audit/followup-20261019/calendar/`，动效与最后补验提交 `b226abc`。
- 日志专项 155 项通过，主代理检查了取消变更的恢复基线、确认行为、跨日与本机草稿隔离；源实现及规格已提交 `e66475d`。人员接线提交 `2bbb456`。
- 后端接口、generated、数据库结构及主工作树 `QUESTIONS.md` 均未改动；未重新生成既有 SVG。两个后端分支台账修正由各自合并提交承载。

修复在 `fix/ui-layout-audit` 分批提交并推送：`2bbb456` 人员数据接线、`e66475d` 日志取消变更、`b226abc` 滑移动效及中断收束、`7d18f96` 规格与验收；随后以保留分支历史的 merge 合回 dev。运行环境状态以既有流水线及发布验收为准，此前发布的 APK v6 不包含本节修复。

## 当前集成补验（2026-10-19）

本节覆盖后续追加的 APP/Web 交互及说明删减；以下旧章节保留历史证据。本节源码尚未发布到运行环境或 APK，不引用此前发布结果作为当前验收。

- 首页和「我的」概览顶部 24px；首页加号在 Stack 中有真实 48px 命中框，边缘点击回归验证；今日日志保留正文全文并在右下区内滚动。
- 日志日期与跨年周范围进入 PageHeader；翻阅保持月/周/日类型；视图页加号复用真实任务新建动作。
- 引用胶囊区固定 112px，包括空态；视觉 32–44px、触点至少 44px。IndependentScrollRegion 结合真实 ScrollController 与命中链，使正文输入、全文阅读、引用区及嵌套列表的纵向手势由区域消费；页面空白与主滚动起点仍支持刷新。
- 常驻权限/查看维护范围/状态规则介绍及附属容器和间距删除。任务详情保留真实状态值与可执行动作；日志全文删除「本页只读」提示块。表单校验、真实失败及删除/终止确认保留。
- 成员候选按真实关系、操作者负责范围及身份过滤；未知身份排除；身份筛选变更不会误提交隐藏旧选项。恢复入口仍按事实与权限显示，确认加入部门后需用户再次提交原动作。
- 目标池跨页选择完整读取、请求合并、版本冲突保留草稿并可恢复、归档同步配置且保留其它草稿、详情与归档返回均有回归。`admin_goal_backend_flow_test.dart` 使用真实适配器和有状态 HTTP 替身，不声称线上 MySQL 联调已完成。
- 主代理检查目标管理 1493×722 亮/暗截图、组织成员表单截图、周视图跨年窄屏及首页/日志/个人概览截图；来源均为实际生产 Widget，未重新生成既有 SVG。
- DSH 官方渠道参与各模块实现与验证，后续因 402 额度耗尽结束；主代理接管集成、剩余删减、测试修正与最终验证。

最终检查：

| 检查 | 当前结果 | 本地证据 |
|---|---|---|
| 完整 frontend 检查 | 格式零改动、静态分析无问题、2094 测试全部通过 | `.cache/ui-audit/dev-delivery/final-frontend-check-v5.log` |
| 最后两处入口说明/间距删减回归 | 个人资料、页眉、组织 278 测试通过；随后再次完整格式/静态分析通过 | `.cache/ui-audit/dev-delivery/final-copy-followup-tests.log` |
| 行覆盖率 | 18332/20869，87.84%；上述微量删减后未重新采集覆盖率 | `.ci-artifacts/frontend-coverage.json` |
| Web release 构建 | 成功；入口隔离和 16 MiB 门禁通过，上界 16754602 字节 | `.cache/ui-audit/dev-delivery/final-web-build-v2.log` |
| 压缩资源校验 | 42 原始资源、15 gzip 变体均通过 | `scripts/precompress_admin_web.py --web-dir pandora_server/src/resources/static/admins --check` |
| OpenSpec 全量严格校验 | 56 passed，0 failed | `.cache/ui-audit/dev-delivery/final-spec-validation.log` |

源码分批提交：`4d6cc56` 视图翻阅与新建入口、`3c8a299` 管理端说明删减、`7517051` 成员身份筛选与组织/人员说明删减、`1300ccc` 目标业务闭环、`dbfc85b` 员工端布局/说明删减与滚动边界。本轮不改后端、generated、数据库或 Jenkins；尚未 push/deploy，也未生成新 APK。

## 此前阶段验收

日期：2026-10-18

## 主代理增量验收

### dev 发布验收

代码版 `ccf48fe18cd243cca330a5787aa94930b8ace740` 已由 Jenkins 第 8 次成功构建并部署。前端 2016 项、后端 456 项测试全部通过，后端零跳过；契约重新导出及生成漂移、严格规格、基础设施、管理端 release 和资源预算门禁均通过。主代理核对线上提交、TLS、JS/引导/WASM/字体哈希、gzip、缓存重新验证、304、业务深链及健康 UP。

真实认证请求验证新 `upcoming-home`、旧 `/assigned/home` 和今天日志查询均返回当前管理员的正常空结果；无凭据的新接口返回 401。部门及部门成员真实读取成功。非空任务顺序、全部状态及日期边界由真实数据库 SQL 与回归验证，本轮未借用其他账号凭据或把夹具称作生产非空端到端验收。

v5 APK 已发布至 `https://10.126.59.25:20008/downloads/pandora-field-ui-layout-v5-20261018.apk`，67048569 字节，SHA-256 `aff073bc32df14259434ed5c7f571ba75885d857adad836e9a20794227909dd8`。上传与实际 HTTPS 下载哈希一致，273 个生产 Dart 文件构建前后无变化；旧 APK 保留。没有重启 Jenkins，没有变更 master 或部署拓扑。

本地证据：`dev-delivery/jenkins-8.log`、`deployment-verification.json`、`home-membership-live-verification.json`、`apk-v5-publication.json`。下文 owner 的待验收表述均为发布前阶段记录。

后端及契约已单独提交 `2f28b80`。主代理复核了控制器身份来源、东八区日期边界、权限集合和仓储查询：过滤及截止时间/id 排序先于数据库十条上限，旧 `/assigned/home` 不变。后端专项实际 57 项通过、零失败/错误/跳过，其中 SQLite 两项执行真实 SQL；全量 MySQL 验证仍由后续隔离 CI 门禁完成。

首次 HTTP 导出存在中文解码污染，已改为原始响应字节严格 UTF-8 解码后重新导出。主代理做结构核对，原有契约完全一致，只新增 `GET /api/tasks/assigned/upcoming-home`；随后清理生成缓存并实际执行 `scripts/generate-clients.sh`，两份快照一致，生成物只新增对应请求方法。生成客户端未手工修改。当前生成物下主代理再次执行首页真实适配器测试，2 项通过；证据为本地 `dev-delivery/home-client-generation-corrected.log` 与 `home-api-parent.log`。

首页最终实现已验收：107 项首页、27 项框架、2 项当前生成客户端适配测试通过；主代理复核了自然换行、全部状态无可见文字、紧凑顶部与圆形入口，以及「个人十大任务」标题和右上时间升序样例截图。全量规格 56 项严格验证通过。完整前端门禁、APK 和 dev 发布仍在进行；下方各 owner 的阶段记录保留为历史证据。

变更目录：`openspec/changes/align-home-dashboard-content`
状态：规划工件完成；管理端配置清退、相关 coverage 记录与 UI audit 已实现并验证；首页与后端实现由并行 owner 继续，未在本记录中冒充通过。
基线：`git HEAD 604e118`（主规格由其他 owner 直接写入，本 change 只读 main）。

## 1. OpenSpec 工件

| 工件 | 状态 | 说明 |
|---|---|---|
| `proposal.md` | 完成 | 说明原始截图是用户自己的首页展示逻辑、管理员手选公司任务是后续误引；列出六项变更与五个 modified capability |
| `specs/frontend--field-home/spec.md` | 完成 | 固定标题、四区密度、紧凑顶部、右上自动任务、右下今天日志、左下标题、状态/换行；旧管理端读取 Requirement 以 REMOVED + Reason/Migration 退场 |
| `specs/frontend--admin-task/spec.md` | 完成 | MODIFIED 任务 CRUD 与“不再提供配置”；REMOVED 管理端设置公司十大任务（Reason/Migration） |
| `specs/backend--task-user/spec.md` | 完成 | 新增 upcoming-home 过滤/排序/上限/排除规则；在完整有效可见候选集上先过滤，再排序取 10，不足 10 返回实际条数且不补位；今天含已过去时刻；旧 `/assigned/home` 保持 |
| `specs/frontend--design-language/spec.md` | 完成 | 首页紧凑顶部与自然换行局部例外；原页眉 Requirement 增加首页例外 |
| `specs/standard--frontend-visual-style/spec.md` | 完成 | 首页内容面/细十字、紧凑圆形新建、body 区标题、任务状态无可见文字；原页眉/字体/任务着色 Requirement 增加首页例外 |
| `design.md` | 完成 | 服务端过滤/排序/limit、权限复用、首页版式、日志今天查询、管理端清退、兼容/风险/迁移 |
| `tasks.md` | 完成 | 仅勾选本代理实际完成项；首页/后端/联调/APK/dev 未勾选 |
| `verification.md` | 本文件 | 记录工件、测试、证据边界 |

`backend--journal` 不产生 delta：右下今天日志复用现有按创建人 + 日期区间查询，不新增后端能力。

## 2. Strict validate

命令：

```text
openspec validate align-home-dashboard-content --strict
```

结果：**valid；0 ERROR / 0 WARNING**。两条 INFO 来自并行写入的主规格：

- `frontend--design-language` 的 ADDED「首页紧凑顶部局部例外」已存在于当前 main；
- `frontend--field-home` 的 RENAMED 源「本人日志展示近十个自然日」已不存在：首页 owner 已把当前 main 的右下 Requirement 改为「右下展示今天的单条日志」这一近似但不同的标题。

原因：本 change 以 HEAD 为基线，首页/后端 owner 同时把部分新要求直接写入了 main，命名与 delta 不完全一致。当前 main 已出现等价但不同名的要求，例如 `frontend--field-home` 的「右上自动展示本人即将到期任务」「右下展示今天的单条日志」、`backend--task-user` 的「首页公司十大任务按东八区业务日与截止时间读取」；它们与 delta 的 ADDED/RENAMED 设计一致，但标题不同。本轮暂不归档；归档由主代理在 sync/archive 前按 main 现状调和（合并等价要求、统一命名并保留 HEAD 基线设计），不能为消除 INFO 回退设计。

## 3. 管理端公司十大任务配置清退

实现与证据详见 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`。

摘要：

- 删除 3 个生产文件（配置模型、控制器、面板）与 1 个配置模型测试。
- `AdminTaskPage` 移除分区枚举/chip/配置控制器/`initialSection`；任务 CRUD/筛选/状态/权限/审核/终止/删除保留。
- Repository/适配器移除候选、配置读取、配置保存；移除 `TaskCandidateQuery` 与配置权限方法。
- 导航说明、删除确认、详情提示移除配置文案。
- 新增负向回归：任务页没有配置入口，任务管理仍可用。

| 命令 | 结果 |
|---|---|
| `flutter test test/admin/task test/api_admin/task test/admin/shell/admin_nav_test.dart` | **109 passed** |
| `flutter test test/admin/task/admin_task_page_test.dart` | **14 passed**（含新增负向回归） |
| `flutter analyze`（task/shell/相关 test/api_admin/UI audit 文件） | **No issues found** |
| `dart format --output=none --set-exit-if-changed`（15 个改动文件） | **0 changed** |
| `flutter test test/admin/ui_audit/web_final_audit_render_test.dart` | **36 passed**（含任务页/深色任务页、工具栏边距与 1024/1366 两档字号渲染） |

没有为通过测试删除普通 CRUD 测试。未改公司十大目标编辑、个人十大任务编辑、任务 CRUD、后端配置/数据表或 generated 客户端。

## 4. 首页与后端（并行 owner，未在本记录中验收）

- 首页实现由其 owner 继续；测试数量以最终实际运行日志为准，本代理未重复运行、不把某个中间数字当作本 change 全部验证。
- 后端工作区已出现 `GET /api/tasks/assigned/upcoming-home`、`TaskUserService.upcomingHome`、按截止时间/id 排序的两条仓储查询，与本 change 的 `backend--task-user` delta 口径一致；后端测试/真实 MySQL/联调由后端 owner 执行，本记录不勾选。
- 首页右上/右下接线、生成客户端与真实 API 联调尚未由本代理验收；对应 tasks 2.x、3.x、4.x 保持未勾选。
- 本轮代理边界：未执行 APK、dev/生产部署、Jenkins、DB 写入、git commit/push。真实联调、APK 与 dev 验收属于整体交付目标，由主代理/对应 owner 在授权流程中回填。

## 5. 剩余风险与边界

1. **并行主规格**：ADDED 与当前 main 同名 / RENAMED 源已被 main 改名，且 main 已写入若干等价但不同名的要求；archive 会拒绝或重复。本轮暂不归档，待主代理合并等价要求并统一命名，归档由主代理决定。
2. **UI audit**：组织测试替身补齐接口后已跑通本范围渲染测试；任务页状态筛选在 1366 宽屏属于工具栏内部，断言已按“新建任务为第一个控件、筛选不越工作区左右缘”校正，未放宽布局要求。
3. **生成客户端**：新端点需要契约重生成与适配器接线；本轮代理未手写 generated 文件，真实联调后置。
4. **今天边界**：后端需以 `BusinessDate`（Asia/Shanghai）的今天 00:00 为下界；今天已经过去的时刻仍保留，昨天 23:59 排除。测试应由后端 owner 覆盖今天 00:00 / 今天 23:59 / 昨天 23:59。
5. **正常未写与失败**：首页右下必须保持 `empty`（友善提醒 + 写日志入口、无重试）与 `failed`（失败 + 重试）分离；真实 UI 测试由首页 owner 补证。

## 6. Follow-up 验证：首页顶部再压缩与日志日期入页眉

日期：2026-10-19。范围仅员工端首页顶部布局与日志主页面页眉；未改后端、generated、`lib/admin/**`、`frontend--design-language` 或历史详情日期语义，未 commit/push/deploy。

### 6.1 实现结果

- 首页 `FieldHomePage`：顶部操作区 `48 -> 24`。无动作保留 24 空白；有动作时可视圆 `36 -> 24`，命中区保持 `48x48`（透明外框跨出留白），视觉圆完整落在 24px 留白内且不压四区；`SafeArea` 顶部 24 保留，四区起点由 `72 -> 48`。
- 日志 `FieldJournalPage`：当天日期从正文 `JournalDateBar` 移入实际 `PageHeader.contextWidget`，与 `journalFaceHeaderActions` 的固定双面切换同排；`_JournalHeaderDate` 只订阅 `JournalEditorController.openBusinessDate`，跨日未载入今天时仍显示上一业务日，载入今天后随编辑器更新；正文不再重复日期。
- `JournalDateBar` 保留统一 `AppDate.day` 格式与语义名，改为页眉单行 body/600，左侧补 12 与正文 16 边距对齐；不影响正文、引用保存或历史只读日期语义。
- 同步主规格 `frontend--field-home`、`frontend--field-journal`、`standard--frontend-visual-style` 与本 change 对应 delta；`frontend--design-language` 未触碰。

### 6.2 命令与结果

工作目录 `E:\AI\pandora-actions\pandora_actions`：

| 命令/范围 | 结果 |
|---|---|
| `flutter test --no-pub --concurrency=1 --timeout=30s test/field/home/home_page_test.dart` | **27 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=30s test/field/journal/field_journal_page_test.dart` | **22 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=60s test/field/journal/journal_flip_integration_test.dart` | **1 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=60s test/field/journal/journal_navigation_integration_test.dart` | **2 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=60s test/field/journal/journal_visual_golden_test.dart` | **5 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=60s test/field/followup/field_header_followup_visual_test.dart` | **12 passed** |
| `flutter test --no-pub --concurrency=1 --timeout=60s test/core/ui/header_visual_audit_test.dart` | **16 passed** |
| `flutter analyze --no-pub`（本轮 3 个生产文件 + 5 个测试文件） | **No issues found** |
| `dart format --output=none --set-exit-if-changed`（本轮 8 个 Dart 文件） | **0 changed** |
| `openspec validate --specs` | **49 passed / 0 failed** |
| `openspec validate align-home-dashboard-content --strict` | **valid**；仅保留旧有 2 条 `frontend--design-language` / `frontend--field-home` ADDED 已存在于 main 的 INFO |

导航集成曾因并行 owner 正在修改的 `profile_edit_section.dart` / `profile_password_section.dart` 常量错误而编译失败；其修改落定后同一命令通过。该失败不是本轮文件造成，本轮未改这些文件。

### 6.3 断言覆盖

- 首页：360/390/420 宽、1.3 字号、亮/暗均断言 `SafeArea` 顶部 24、top action 24、可视圆 24、命中 `>=48x48`、可视圆底边不越过四区、命中区左缘点击可触发；无完整 `PageHeader`。
- 日志：360/390/420 宽、1.3 字号、亮/暗均断言日期文本在真实 `PageHeader` 内且全页只出现一次、正文无日期、日期与切换同排不重叠、切换命中 `>=48`、页眉高度 `24 + PageHeader.standardHeight`、无溢出异常。
- 行为：跨日后页眉仍显示编辑器打开的业务日，确认「载入今天」后更新；离开可见范围再返回会重新读取当天日志且页眉日期正确、唯一；日志正文/引用保存与导航集成测试保持通过。

### 6.4 真实 Widget 截图

目录 `.cache/ui-audit/field-header-followup/`：

- 主证据：`home-{360x800,390x844,420x900}-scale-1.3-{light,dark}.png` 与 `journal-...` 同名 12 张（生产 Widget + 内嵌 NotoSansSC/MaterialIcons + 真实导航外壳）。
- 页眉专项：`header-audit/` 16 张（首页有/无动作及「我的」标准页眉对照）。
- 日志整页回归：`journal-final/` 5 张（含 1.3 字号与键盘视图）。
- 人工已查看 360/390/420 的亮暗首页与日志图：圆形入口位于右侧留白、未压标题；日志日期在页眉左侧、切换在右侧，未溢出；暗色对比与正文无异常。旧 `implementation-v3/header` 与 `implementation-v3/journal` 图片保留，未被本轮覆盖。

## 7. Follow-up 验证：月视图页眉与首页目标条目（2026-10-19）

日期：2026-10-19。范围为月视图页眉、首页目标条目与日视图人员标签；后端、API、数据库、生成物与既有 SVG 未变。UI 改动先在 `fix/ui-layout-followup` 验收，再合入 dev；本段不将源码测试视为部署完成。

### 7.1 实现结果

- 月视图非本月：「回到本月」由常驻文字按钮改为 `PaperGlyph.calendar` 紧凑图标，保留 48dp 命中区、`semanticLabel: 回到本月` 与 `显示当前月份` tooltip。页眉按真实 `NotoSansSC` 字宽测量年月；360 宽 1.3 字号且同时有前后月箭头、回到本月和新建入口时收起下拉箭头装饰，年月用完整 `YYYY.MM` 呈现；390 宽仍显示下拉箭头。
- 首页目标条目：每一条使用 `AppRadius.chipBorder` + `AppStroke.hair` + 主题 `colors.hairline` 的 `DecoratedBox` 描边，不设置填充色、不新增点击语义。框内保留完整换行；内容超过格高时仍由该格 `OverflowStack` 独立滚动。
- 日视图人员行改用「创建人」「关联者」标签，保留真实姓名补全、空名单与读取失败的原有判定。
- 同步 `openspec/specs/frontend--field-calendar/spec.md`、`openspec/specs/frontend--field-home/spec.md` 及本 change 对应 delta；验证截图使用真实生产 Widget、内嵌字体和真实导航外壳。

### 7.2 命令与结果

工作目录 `E:\AI\pandora-actions\pandora_actions`：

| 命令 | 结果 |
|---|---|
| `flutter test --no-pub --concurrency=1 test/field/calendar` | **132 passed / 0 failed** |
| `flutter test --no-pub --concurrency=1 test/field/home` | **112 passed / 0 failed**；主代理移除重复的边框属性镜像测试后复跑 |
| `dart format --output=none --set-exit-if-changed`（本轮 7 个 Dart 文件） | **0 changed** |
| `flutter analyze --no-pub` | **No issues found!** |
| `openspec validate align-home-dashboard-content --strict` | **valid**；仅有本次修改前已存在的 2 条 ADDED 已存在于主规格 INFO |
| `openspec validate --specs` | **49 passed / 0 failed** |

关键回归断言：360/390×亮/暗、1.3 字号下非本月年月 `didExceedMaxLines == false` 且文本为完整 `2026.09`；「回到本月」在真实 `PageHeader` 内、48×48、tooltip 与读屏名称均可发现，点击回到当前月。首页沿用既有长文本和独立滚动回归；目标仅描边、无填充及统一圆角由源码和生产截图复核，不另用属性镜像测试固化实现。

### 7.3 真实 Widget 截图

目录 `.cache/ui-audit/followup-20261019/minor-ui/`：

- 日历：`calendar-month-noncurrent-{360x800,390x844}-{light,dark}-1.3.png` 4 张；
- 首页：`home-goals-{360x800,390x844}-{light,dark}-1.3.png` 4 张；
- 测试日志：`calendar-tests.log`、`home-parent-final.log`、`analyze.log`。

截图均来自生产 `FieldCalendarPage` / 生产首页控件，含真实页眉加号、底部导航与长目标；已人工查看 8 张：360 宽年月完整且下拉箭头按需收起，390 宽年月与下拉箭头同时完整；目标框仅轻线描边、明暗主题均可见，无新增底色，长目标按框宽换行并可滚动查看后续条目。

## 8. 日期编辑统一选择器（2026-10-19）

APP 新建、一般编辑与驳回重提不再使用日期字符串输入框；Web 原有日期选择入口统一复用中文 Material 选择器。共享 `PaperDateField` 与 `showPaperDatePicker` 使用 SDK 官方中文本地化，不改变应用根 locale；仅将已有 SDK 包 `flutter_localizations` 声明为直接依赖，锁文件无版本变化。

确认后只替换日历日，保留已有时分秒与 UTC 属性；取消不改草稿。APP 字段与 Web 日期按钮提交中禁用，等待选择器返回后再次检查组件是否有效和提交状态。名称、起止顺序与服务端字段错误继续走现有校验，不修改后端合同或数据库。

日期专项合并门禁 **193 passed / 0 failed**（员工任务 104、管理任务 85、共享组件 4）；覆盖取消、确认、起止逆序不发请求、提交中禁用及浮层打开后进入提交态不写回。格式检查 11 文件 0 changed，静态分析 No issues found，主规格 49 passed。主代理检查 APP 390×844 与 Web 1024×768 真实 Widget 截图，月份、星期与确认/取消均为中文，无字段拥挤。证据位于 `.cache/ui-audit/followup-20261019/date-editors/`。本段只记录源码验证，不代表已发布。

主代理额外关闭日期弹窗切回文本输入的入口，APP/Web 共享 `calendarOnly` 模式，并补充入口不可见断言。收口前完整前端门禁 **2176 passed / 0 failed**、行覆盖率 **18904/21412 = 88.29%**，格式检查 470 文件 0 changed，静态分析无问题；关闭文本入口后最终专项复跑 **193 passed / 0 failed**、整工程静态分析无问题，主代理重新检查无文字切换按钮的生产截图，日志见 `date-editors/test-parent-final.log` 与 `analyze-parent-final.log`。全量 OpenSpec 严格校验 **56 passed / 0 failed**。本轮修改在 `fix/ui-layout-followup` 分批提交，后续仅发布 dev；不操作 master。

## 9. Web 发布预算误计修正（2026-10-19）

dev `edb3d1e` 的 Jenkins #14 完整前端检查 **2176 passed**，Web 构建成功后被静态预算门禁拦下，上界为 **16,860,713 B**，高于 **16,777,216 B**；后端与部署阶段未执行，上一健康版本保留。

DSH 定位到检查器只排除了根目录 `NOTICES`，遗漏 Flutter Web 实际的 `assets/NOTICES`。该文件未列入 `AssetManifest`，Flutter `ServicesBinding` 在许可证流的 `onListen` 中才读取；主代理检查 SDK 实现与应用代码，首屏不主动打开或读取许可证内容。修正仅将 `assets/NOTICES`、`assets/NOTICES.txt` 纳入已知非首屏产物，不删除打包文件，不放宽预算、引擎选择或 `inconclusive` 的失败语义。

工具回归 **21 passed**，预压缩测试 **9 passed**，覆盖 2 MiB 许可清单不应撑爆 1 MiB 测试预算。按 #14 原产物尺寸排除许可清单后上界为 **15,486,044 B**（此数为重算，非重跑流水线）；最终本地构建与后续 dev 发布结果另以实际日志为准。证据：`.cache/ui-audit/followup-20261019/web-budget/REPORT.md`。曾试验精简日期本地化集合，仅省约 10 KiB；最终未保留此改动，日期实现与 APK v8 保持一致。
