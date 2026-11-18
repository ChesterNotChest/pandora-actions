# 2026-10-22 本地测试与规格符合性核对

> 最新补跑结论：用户后续授权补跑 SQL 测试，已在全新本地隔离 MySQL 9.3 实例上完成后端全量检查，`BUILD SUCCESS`，退出码 0。796 项中 795 项通过、0 失败、0 错误、1 项跳过（真实外部模型测试）。此前因数据库配置导致的 24 项错误已全部通过；下文首次运行失败记录保留为历史，不再代表当前 SQL 验证状态。

## SQL 补跑结果

- 日期：2026-10-22，完成时间 21:08（Asia/Shanghai）。
- 全新实例：`127.0.0.1:13317`；数据目录 `outputs/sql-retest-20261022/data`；业务测试库 `pandora_test_sql_retest_20261022`，迁移测试库前缀 `pandora_test_sql_retest_case_20261022`。本轮结束后已正常关闭该实例。
- 显式设置 `DB_HOST`、`DB_PORT`、`DB_USER`、`DB_PASSWORD`、`DB_NAME`、`TEST_DB_NAME`、`TEST_MIGRATION_DB_NAME` 及 `PANDORA_MYSQL_TEST=true`，通过 `python scripts/ci/run_checks.py backend` 执行完整 `clean verify`，未使用开发库或默认 3306 实例。
- 原先出错的真实登录流程、组织业务、组织汇总及任务组合 24 项全部通过。
- 评论及标签真实 MySQL 用例 16 项、其迁移用例 2 项全部通过，覆盖本人删除、权限、名称唯一及并发冲突、选择顺序、删除竞争与存量迁移。
- 测试类名包含 `Mysql` / `Sqlite`，加组织业务与组织汇总测试的 SQL 相关集合共 153 项，0 失败、0 错误、0 跳过；此集合仅用于明确计数口径，并非所有数据库相关行为的穷尽分类。
- 全量后端共 796 项，795 项通过、1 项跳过，唯一跳过为 `ReportRevisionRealModelTest`；未执行真实外部 AI 模型验收。
- 后端行覆盖率 91.92%，分支覆盖率 77.38%；构建、覆盖率报告及制品检查均成功。
- 日志：`outputs/sql-retest-20261022/backend.log`；当前 Surefire XML：`pandora_server/target/surefire-reports/`。旧运行日志 `outputs/backend-current-verification.log` 仍保留。
- 本轮没有修改业务代码、提交或推送；仅补充验证记录。

## 核对对象

### 远程 specs 失败后的复验

PR #32 的 Regression/specs 使用 OpenSpec 1.14.1，本地此前为 1.13.0。1.14.1 严格模式将 `frontend--design-language`「堆叠超出的内容可纵向拖动查看」过长正文警告判为失败。已去除合并产生的重复表述，并同时精简主规格与 dev 活动增量；保留首页格内不滚动、月格摘要、小时网格重叠并排、溢出提示和刷新边界，未删除场景或修改业务代码。

通过 `npx --yes --package @fission-ai/openspec@1.14.1 openspec validate --all --strict` 复现并修复后，55 项全部通过，退出码 0；`git diff --check` 通过。日志：`outputs/specs-1.14.1-fixed.log`。

当前分支 `feat-tag-n-comment`，基于合并提交 `7280c31`（包含 dev `4475ec7`）及当前工作区未提交的调色盘、首页展开页修改。以用户当天最新决定和冲突审阅结论为准：保留本地新增要求和 dev 新增要求，修订过时条款。

## 今日要求与验证证据

| 要求 | 代码与测试证据 | 结论 |
|---|---|---|
| 新建标签随机选择尽量不同的颜色，考虑全部分页，改名不重新随机 | `tag_colors.dart`、`tag_management_page.dart`；`tag_colors_test.dart`、`tag_management_test.dart` 覆盖色差、精确排除、密集颜色、全部分页、编辑保色、失败重试及迟到响应 | 专项通过；有限候选及并发快照边界符合已确认的最佳努力规则 |
| 允许用户手动选择与其他标签相同的颜色 | `tag_management_test.dart` 的手动同色保存及迟到响应用例 | 专项通过 |
| 创建、编辑提供独立调色盘，不显示推荐颜色 | `tag_color_picker.dart` 仅展示预览、二维选色区、色相条和 HEX；`tag_color_picker_test.dart` 验证无推荐色卡、实时选色、输入、确认和取消 | 专项通过；算法内部候选颜色不作为界面推荐色展示 |
| 调色盘底部不留大块空白，窄屏、放大字号和键盘下可操作 | 新增测试测量弹层小于高度上限、HEX 下方间距为 20–40 像素；键盘弹出后 HEX 保持在可见区并可确认；已有浅深色及 320 宽 1.6 倍字号渲染 | 专项通过；人工查看本轮生成的窄屏截图 |
| 四宫格内部不滚动，任务/目标溢出提示 `+n`，日志提示展开全文 | `home_preview.dart` 无滚动容器；`home_expansion_test.dart` 测量 10 项仅容纳 3 项显示 `+7`，拖动后不变，日志不误显示 `+1` | 专项通过 |
| 四宫格 → 展开列表 → 详情，返回逐级恢复 | `home_expansion_test.dart` 通过实际导航检查进入及连续返回，键盘不能越过展开层 | 专项通过 |
| 展开页增加文字左边距、框内留白和框间距，不改变预览密度 | `home_expanded_page.dart` 仅为展开项传入 16 内边距、列表四周 16、项间 12；新增公司/个人两类列表测试测量实际左右留白与项间距，检查预览不显示展开专属元数据 | 专项通过；目标使用相同列表间距且框内 16，原有外边距使框间距大于 12 |
| 展开卡片信息层级清晰，使用真实状态及截止日期，不虚构关联人 | `home_tiles.dart` 展开分支独立使用状态图标、标题、箭头、状态标签及可选日期；摘要接口未返回姓名，不新增逐条详情请求；新增测试检查状态、日期、窄屏无异常、点击及仓库调用次数 | 专项通过；未新增关联人姓名展示，符合已接受的替代方案 |
| 首个有效标签决定任务主体颜色，状态独立表达 | 首页使用 `colors.tagTint(task.tagColorHex)`；日历 `calendar_metrics.dart` 与 `calendar_day_view.dart` 同样使用首标签字段；`calendar_api_repository.dart` 由 `FieldApiMapping.firstTagHex` 解析 | 代码核对符合；全量测试结果见下文 |
| 同时保留 dev 新的日历静态文字、小时网格/重叠并排、新建任务日期时间弹窗、管理端入口及登录调整 | 合并后的实现与对应日历、日期时间、管理端导航/会话测试均纳入全量前端测试；后端认证测试纳入后端检查 | 按各检查实际结果判定，不以无文本冲突代替运行验证 |

## 本轮修订

1. 增加 5 项行为/布局回归测试：内容高度与底部间距、键盘避让、两类任务展开列表间距与真实数据、窄屏大字及预览隔离。
2. 新增列表测试最初使用了被公司任务查询规则排除的驳回状态，导致首轮测试期望不符；修正测试数据为符合公司任务范围的进行中任务，未修改生产查询规则来迎合测试。
3. 修复合并后的活动增量规格一致性：将 `refine-calendar-time-admin-scope` 中的通用容器滚动、手势及任务着色要求同步为已审阅的主规格，保留 dev 的日历新增合同，避免未来同步/归档恢复旧的首页格内滚动或状态决定主体颜色要求。

## 运行结果

- 标签及首页展开专项：37 项全部通过。日志：`outputs/latest-spec-targeted.log`。
- OpenSpec 严格校验：55 项通过、0 项失败。日志：`outputs/specs-current-verification.log`。
- 全库 Dart 格式检查：485 文件、0 改动。日志：`outputs/format-current.log`。
- Flutter 静态分析：无问题。日志：`outputs/analyze-current.log`。
- 全量前端 CI 检查：2388 项测试全部通过，锁文件、格式、静态分析、覆盖率报告均通过；行覆盖率 `19892/22280 = 89.28%`。日志：`outputs/frontend-current-verification.log`。本轮新增测试另有最终 37 项专项复测通过。
- 员工端与管理端 Web 构建均成功，命令分别为 `flutter build web --no-pub -t lib/main_field.dart` 和 `flutter build web --no-pub -t lib/main_admin.dart`。日志：`outputs/field-build-current.log`、`outputs/admin-build-current.log`。构建含 Wasm 兼容性预检提示，此结论仅为默认 Web 产物构建成功，不表示 Wasm 目标已通过。
- 后端 `clean verify`：784 项中 683 项通过、24 项错误、77 项跳过，0 项断言失败，整体检查失败。24 项错误来自四个 MySQL 集成测试类，原因是本地 `root@localhost` 未提供密码而认证失败，或其引起的上下文加载失败；不能将这些用例计为通过。日志：`outputs/backend-current-verification.log`，原始 XML：`pandora_server/target/surefire-reports/`。

## 验证边界

本轮为本地自动化测试、代码核对与组件渲染，未部署、未运行远程 CI，也未进行真机触摸/系统读屏器验收。不能据此认定受数据库配置阻塞的 MySQL 集成行为已通过。没有提交或推送本轮新增测试和规格修订。

用户最初决定暂不配置 MySQL，后续明确授权补跑；最新 SQL 结果见文首。今日前端交互和样式要求在上述测试及代码核对范围内未发现剩余偏差；本地全量成功也不等同于部署环境或真实外部模型验收通过。
