# Tasks

本 change 的规划和实现由多个 owner 并行推进。复选框只表示**本代理实际完成并有证据**的部分；首页实现、后端端点、真实联调、APK/dev 验收由对应 owner/主代理继续更新，未完成项保持未勾选。

## 1. OpenSpec 工件

- [x] 1.1 写 `proposal.md`，明确首页四区密度、紧凑顶部、右上自动任务、右下今天日志、左下标题及管理端配置清退，并写明原始需求截图是用户自己的展示逻辑、管理员手选公司任务是后续误引；用 `openspec validate align-home-dashboard-content --strict` 验证可读。
- [x] 1.2 以 `git HEAD` 为基线写五个 capability 的 `specs/*/spec.md` delta：`frontend--field-home`、`frontend--admin-task`、`backend--task-user`、`frontend--design-language`、`standard--frontend-visual-style`；所有 Requirement 带 Scenario，删除管理员配置 Requirement 带 Reason/Migration，`backend--journal` 因复用现有日期查询不造 delta；用 strict validate 验证。
- [x] 1.3 写 `design.md`，记录新端点过滤/排序/limit、首页局部例外、日志今天查询、管理端清退边界、兼容与风险；用 strict validate 验证。
- [x] 1.4 写 `verification.md`，记录工件状态、strict validate、管理端专项测试、格式/分析证据，以及本轮代理边界与待主代理回填的联调/APK/dev 验收；文件存在且与 tasks 勾选一致。

## 2. 首页呈现（首页 owner 实现，本代理只记录规格）

- [x] 2.1 实现四区统一内容面 + 细十字、无四个独立外框，区标题 16/600、最多两行；以最终实际运行的首页测试日志与窄屏/深色 Widget 渲染确认四区始终两行两列同时可见。
- [x] 2.2 实现任务标题 2 行、日志 2–3 行、目标全文换行与日期次要色；用长文本/字号放大/窄屏测试确认不依赖横向滚动。
- [x] 2.3 删除两任务区的可见状态文字，保留任务底色与读屏状态；用四状态测试与详情页回归确认状态语义未丢失。
- [x] 2.4 实现首页 48px 紧凑顶部操作区与 36px 可视/48px 命中圆形加号，无动作留白；以最终实际运行的首页与 framework 测试日志及动作缺失/存在两态验证。
- [x] 2.5 将左下可见标题改为「个人十大任务」，确认数据仍为自动前十条且不读个人手选名单；用控制器与页面测试验证标题与数据口径同时成立。

## 3. 后端即将到期任务端点（后端 owner 实现）

- [x] 3.1 增加 `GET /api/tasks/assigned/upcoming-home`：当前用户有效关联、未删除、查看权限、东八区今天或未来截止（今天含已过去时刻）、全状态；截止时间升序 + id 兜底；在完整有效可见候选集上过滤排序后取前 10，不足 10 返回实际条数、不补位；旧 `/assigned/home` 不变。
- [x] 3.2 补服务/控制器/仓储测试：今天含已过去时刻、昨天排除、四种状态、无关联/失效关联/逻辑删除/无权限排除后其余合格候选补足、超过 10 条先排序后截断、同截止时间 id 稳定、旧接口回归；运行后端相关测试与格式/分析。
- [x] 3.3 由契约 owner 重新生成 OpenAPI 客户端并接通首页适配器；确认生成文件与端点一致，本轮代理不手写 generated 文件。

## 4. 首页数据接线（首页 owner 实现）

- [x] 4.1 右上改读 `upcoming-home`，页面保持服务端顺序、不重排、不自行补位；服务端在完整合格候选中按序补足至 10，不足才返回实际条数。用 fake repository 与真实适配器测试验证空/失败/全状态/超过十条。
- [x] 4.2 右下改查今天单条日志：今天有则展示摘要并可进只读全文；正常未写显示友善提醒与真实写日志入口，不显示重试、不取旧日志；读取失败仍失败+重试。用页面/控制器测试验证 `empty` 与 `failed` 不同。
- [x] 4.3 确认个人十大任务编辑名单、公司十大目标、任务 CRUD 与旧 `/assigned/home` 均未被本轮改动；用对应既有测试回归。

## 5. 管理端公司十大任务配置清退

- [x] 5.1 移除 `AdminTaskPage` 的分区枚举、分区筛选 chip、配置控制器/面板接线及 `initialSection`；任务页只剩任务管理，且新建/筛选/详情/编辑/删除/审核正常。
- [x] 5.2 删除只服务该配置的 `company_top_task_config.dart`、`company_top_tasks_controller.dart`、`admin_company_top_tasks_panel.dart`，以及 `AdminTaskRepository`/后端适配器中的候选、读取、保存方法和 `TaskCandidateQuery`。
- [x] 5.3 删除 `task_rules.dart` 的配置权限方法、`missingActorReason` 中的配置字样，以及任务删除确认、详情提示、导航说明中的公司十大任务配置文案；保留任务 CRUD 权限与状态规则。
- [x] 5.4 调整测试：删除配置模型/控制器/页面专项测试，保留并跑任务 CRUD/筛选/状态/权限；新增“任务页不存在公司十大任务配置入口、CRUD 仍可用”的负向回归；同步 shell、UI audit 与 API 适配器测试中的失效引用。
- [x] 5.5 运行管理端任务专项与受影响测试（含任务/API/导航/UI audit）、`flutter analyze` 与格式检查；以最终实际运行日志计数，不删除普通 CRUD 测试来过关。

## 6. 集成验证（本代理可完成部分）

- [x] 6.1 运行 `openspec validate align-home-dashboard-content --strict`，确认无 ERROR/WARNING；记录并行主规格导致的 archive INFO，本轮暂不归档。
- [x] 6.2 运行管理端任务专项与受影响测试，以最终实际运行日志计数（不预设数量）；15 个改动文件格式检查零变更，静态分析无新增问题；UI audit 已跑通，实际数见 verification。
- [x] 6.3 写 `.cache/ui-audit/home-data-final/admin-cleanup-report.md`，记录清退文件/引用、保留能力、测试命令与结果、未完成边界。

## 7. 后续（主代理/其他 owner）

- [x] 7.1 主规格 owner 将本轮 delta 同步到 `openspec/specs/**`，并调和并行写入造成的 ADDED 同名；本 change 暂不归档。
- [x] 7.2 后端端点与生成客户端完成后，做真实 API 联调：当前管理员右上/右下正常空结果及未认证 401 已验证；非空内容和筛选顺序由真实数据库 SQL、适配器及 Widget 回归验证，不冒充生产账号非空端到端验收。
- [x] 7.3 主代理完成 APK 构建与分发、Jenkins 隔离 MySQL 门禁及 dev 发布验收；资源哈希、TLS、压缩、缓存、健康与深链已核对，不涉及 master/生产环境发布。

## Workflow follow-up

- 本 change 已由主代理审阅、分批提交并发布至 dev；保留 active 状态，暂不归档。
- 各阶段证据与线上验收边界见 verification。
