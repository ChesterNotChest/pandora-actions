## Verification Results

> 归档准备复核（2026-11-06）：本文件保留首轮与最终验收的历史结果（2350 Flutter、777 后端通过 + 1 个外部真实模型跳过）及 `DECISION: FAIL`。未在本会话重跑，也不把 FAIL 改成 PASS。当前日历/任务详情合同已由后续 change 改写；归档必须使用 `--skip-specs` 避开回退，但本 FAIL 未豁免时归档仍阻塞。现状与替代关系见 [archive-review.md](archive-review.md)。

### 首轮 Task Completion（下方追加本轮最终结果）

- [x] 新建任务、周小时网格、日历静态文字、Web 任务退役与登录规则均已实现。
- [x] 24 项实施/运行任务已完成，主规格及对应测试台账已同步。
- [x] 独立审查意见 M1–M3 已落实，S1 已采纳；后续正文压缩已由另一会话独立复核。

### TDD Integrity

- [x] 103 个 Scenario 均定位到真实具名测试；逐行核对断言，无缺失文件或测试名。
- [x] test-plan 的 103 行均为绿色；原先已正确的测试不人为制造失败。
- [x] Flutter 全套通过；Maven 全套 BUILD SUCCESS，测试失败/错误均为零。
- [ ] 全仓库零跳过：唯一未执行的是既有、显式启用并付费调用外部模型的 `ReportRevisionRealModelTest.correctsAttributionThroughRealModel`。本轮不涉及报告模型，不启用 `AI_REAL_MODEL_TEST`，不为满足门禁调用外部付费服务。
- [x] Web 任务专用测试随 REMOVED capability 退役；其它测试保留对应行为断言。旧周条断言随已批准的 MODIFIED 时间网格行为更新，未删除仍适用的保护。

### Evidence

验证时间：2026-10-22，日志时间为 +08:00。实现位于独立 `fix/calendar-hour-layout` 工作树，基线 `origin/dev` 的 `74f20ca`；原主工作区 `feat-task` 未切换。

| 检查 | 实际命令与环境 | 结果 |
|---|---|---|
| Flutter 全套 | 在 `pandora_actions` 执行 `E:\flutter\bin\flutter.bat test --no-pub --reporter expanded`；进程内清空 HTTP(S) 代理，`NO_PROXY=localhost,127.0.0.1,::1` | 2316 通过、0 失败、0 跳过，退出码 0 |
| 全项目分析 | `flutter analyze --no-pub` | No issues found，退出码 0 |
| 管理端构建 | `flutter build web --no-pub -t lib/main_admin.dart --base-href=/admins/` | Built build/web，退出码 0；Wasm dry-run 信息非构建失败 |
| Maven 全套 | 在 `pandora_server` 执行 `mvnw.cmd test`；`PANDORA_MYSQL_TEST=true`，`AI_REAL_MODEL_TEST=false` | Tests run 778、Failures 0、Errors 0、Skipped 1；即 777 实际通过，BUILD SUCCESS |
| 认证/矩阵定向 | `mvnw.cmd -q -Dtest=AuthServiceTest,AuthControllerTest,PermissionEvaluatorTest test` | 23 通过、0 失败、0 跳过 |
| 新增日期/时分与 API | 创建、详情、日期、时分及 API 定向；详情读取再只改日期后编辑/重提 | 151 通过；另有完整业务墙钟 API 3 通过；保留 09:15/18:45，不重复偏移 |
| 日历/共享交互 | `test/field/calendar`、`test/api_field/calendar_api_test.dart`、共享 pull_to_refresh/overflow 套件 | 255 通过；纵向滚动、起点刷新、横向阈值均验证 |
| OpenSpec | `openspec validate refine-calendar-time-admin-scope --strict`；`openspec validate --specs --strict --json` | change valid；48 主规格通过、0 失败 |
| 映射与边界 | 103 行实际测试定位检查；`git diff --check`；契约/依赖/迁移路径 diff | 无缺失定位、无空白错误；OpenAPI/generated、依赖、数据库迁移未变 |

MySQL 验证使用现有 SSH 连接的一次性专属 schema 和临时账号，并打开真实并发测试需要的锁等待观测权限。未使用业务库；临时库、账号、隧道、口令文件已清理。未操作 Jenkins、部署或重启容器。认证集成测试原先断言员工登录 403，已改为新合同的 200/GRANTED/me 200，并在全套中通过。

红灯证据包括创建时分缺失、详情 API 分钟截断、旧周布局小时位置/重叠/跨日错误、窄屏刻度与内边距、Web 任务入口残留及后端员工准入拒绝。日志保存在本工作树 `.cache/implementation-evidence/`，未把缓存或凭据提交。

真实 Flutter 截图覆盖 360×800、390×844、浅/深色、1.3 字号、跨日与日终边界，父代理已查看并要求完成第二轮宽度修正。普通单列可容纳两汉字；物理宽度不足的重叠列使用完整字或静态省略/小标记，完整标题和时刻仍在语义与详情中。截图位于本工作树 `.cache/ui-audit/hour-week/`；创建页/表盘截图位于 `.cache/implementation-evidence/screenshots/`。

### Review Integrity

- [x] `VERDICT: APPROVE_WITH_CHANGES` 与 `CHANGES_APPLIED: yes`。
- [x] M1/M2/M3/S1 的修订已被原独立审查者接受。
- [x] 实施后仅压缩视觉规格正文冗余；未改 Scenario，另一独立会话已复核最终差异并维持结论，记录于 `review.md`。

### Change Delivery

- 已提交规格与分模块实现：`68d4f35`、`a07569b`、`88319b2`、`eb930f2`、`0355cd9`。
- 最终认证集成断言及本验证记录另作收尾提交；未推送、未合入 dev、未部署、未归档。
- 原工作区和其他成员历史保持不变。

## 紧凑选择器与周泳道最终验收（2026-10-22）

- 分支已改为 `feat-minutes-count`，旧本地 `fix/calendar-hour-layout` 引用已删除；工作树目录名不影响分支。主工作区仍为 `feat-task`，未切换。
- 28 项任务全部完成；当前 delta 共 131 个 Scenario，已重建测试映射并检查每个文件及具名测试存在，不再引用退役的小时表盘测试。
- 同一日期时间弹窗已实现完整日历、年份直选和左右并排的上下滚轮；轮体固定 50 逻辑像素，邻项渐隐，确定原子写回、取消不改值。默认取整、UTC 编解码及一般编辑/重提保留时分的规则未变。
- 周视图为七列泳道、84 逻辑像素小时基准、纯浅色矩形。完整整日片段进入固定两行全天区，各日 `+N` 计实际隐藏任务；不足整日的首末片段留在下方。新增 A/B/C 容量恢复回归：周一隐藏 C，周二空位释放后 C 进入，隐藏数 `[1,0,0,0,0,0,0]`，不再空着行却仍提示隐藏。
- DSH 独立上下文审查 picker 与周视图均 PASS、无阻塞；年份直选/渐隐/重复测试/台账及设计、模型注释漂移均已处理。父代理查看真实 Flutter 浅深色截图与全天恢复图；用户已认可的 SVG 固定于 `assets/week-swimlane-approved.svg`。

| 最终检查 | 实际结果 |
|---|---|
| `flutter test --no-pub -r expanded` | 2350 通过、0 失败、0 跳过，退出码 0 |
| `flutter analyze --no-pub` | No issues found，退出码 0 |
| 日期时间 4 文件定向 | 66 通过；含年份范围、取消与确认、双轮渐隐、六周大字与详情回归 |
| 日历/API 定向 | 230 通过；父代理容量恢复缓存用例另 1 通过 |
| 测试映射 | 131 行，文件与具名测试全部存在；前端全部由本轮全套执行，后端沿用上方既有验证 |
| OpenSpec 与差异检查 | change 严格校验 valid；48 个主规格全部通过；`git diff --check` 无空白错误 |

最终运行日志在本工作树 `.cache/final-full-flutter.log` 与 `.cache/final-full-analyze.log`；局部证据在 `.cache/compact-picker-evidence.md`、`.cache/week-reference-followup/evidence.md`。截图位于 `.cache/compact-picker-screenshots/` 与 `.cache/week-reference-followup/`。测试环境进程内清空 HTTP(S) 代理，localhost 直连。

本轮新增差异仅包含 Flutter、相关测试和 OpenSpec；后端、OpenAPI/generated、依赖、迁移未改，因此未重复后端套件，未访问数据库/SSH/Jenkins或部署。此前后端外部真实模型人工验收未启用的限制仍保留。当前功能与前端回归完成，change 不归档。

## PR 前文档收口

独立自查未发现功能阻塞，另运行 51 项定向测试及全项目分析通过。清退已获用户明确答复、且旧默认与最终全天区行为相反的 Q2，仅删除该问题及同步数量；其他问题不改写。清理首页/个人十大任务对已退役 Web 任务管理的失效引用，并修正时分、静态标题和小时刻度注释；没有改变运行逻辑或新增场景。

主规格已先行同步，因此当前 change 校验 valid 但仍输出 archive 的 ADDED-already-exists INFO。后续归档时必须先核对主规格与 delta 一致，再使用 `--skip-specs`，避免重复应用已同步内容；本次只开待审 PR，不运行归档。外部模型人工验收的既有 FAIL 门禁继续如实保留。

## Overall Decision

DECISION: FAIL

实现、全部本轮场景、前端全套与后端数据库全套均通过。此处仍按 anvil 的严格「全仓库零跳过」门禁记 FAIL：唯一外部真实模型人工验收未启用，不能将 777 通过 + 1 跳过写成零跳过或伪造 PASS。本 change 保留为未归档；该限制不表示本轮功能测试失败。
