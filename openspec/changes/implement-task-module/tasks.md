# Tasks

验证命令统一说明：本地沙箱禁止写 `~/.m2`，构建需以更宽权限执行；`mvn -B test` 的成功判据是输出 **BUILD SUCCESS**（PowerShell 会把 Maven 写到 stderr 的日志记成非零退出码，故不看退出码）。

## 1. 表结构与持久化

- [ ] 1.1 新增 `pandora_server/src/resources/db/migration/V2__task.sql`：建立任务表，列为 `id`、`name`、`detail`、`creator_id`、`start_time`、`end_time`、`completed_time`、`status`、`created_time`、`disabled`（design D1）。验证：脚本编号紧随 `V1__baseline.sql`，且不含来源列、进度列与优先级列。
- [ ] 1.2 新增 `schema/TaskStatus.java` 与 `schema/Task.java`：四态枚举以名字字符串持久化（design D2），实体字段与 1.1 的列一一对应，逻辑删除标记与创建时间按 `standard--backend-data-model-common` 处理。验证：`mvn -B test` 为 BUILD SUCCESS，且实体中不存在 source/progress/priority 字段。
- [ ] 1.3 新增 `repositories/TaskRepository.java`：集合读取的分页摘要查询（先过滤后排序，排序含「进行中先于已关闭 → 结束时间升序 → 创建时间降序 → id 升序」四项比较键）、单对象详情读取、审核的条件更新、完成率的两项计数。验证：编译通过，且该文件不暴露任何物理删除方法（`standard--backend-data-model-common`）。
- [ ] 1.4 把任务表与列命名的既有先例缺失登记到根目录 `QUESTIONS.md`（H 组）。验证：条目存在且注明「无先例、待第二张表落地时统一」。

## 2. 服务层接缝：身份、职位与权限

- [ ] 2.1 新增服务层接口 `services/TaskActorFacts.java` 与临时实现 `services/ConfiguredTaskActorFacts.java`：`currentUserId()`、`rankOf(userId)`、`hasAnyActorRankedAbove(rank)`（design D4）。验证：接口与其实现的 javadoc 显式写出「临时接缝、不得进入 master」，并有对应 `QUESTIONS.md` 条目。
- [ ] 2.2 新增 `services/TaskPermission.java`：按权威矩阵 `task` 的两列判定查看与增改，审核走「严格高于创建者职位」的独立资格，不由矩阵或关联事实授予（design D5）。验证：测试逐条覆盖矩阵中五个职位 × 查看/增改，以及「同级不互审」「关联人不获资格」。
- [ ] 2.3 新增 `tests/TaskPermissionTest.java`。验证：`mvn -B test` 为 BUILD SUCCESS，含管理员与创始人同级、员工无下级时 `hie` 退化为 `slf` 两类断言。

## 3. 任务的创建、来源派生与读取

- [ ] 3.1 新增 `services/TaskService.java` 的创建入口（门面 + 事务边界，design D5/D6）：按审核起始层配置决定初值为待审核或进行中，最高层职位无需审核。验证：测试覆盖「员工/团队长/部门老总创建 → 待审核」与「管理员/创始人创建 → 进行中」。
- [ ] 3.2 在 `requests/` 下新增任务创建请求与任务摘要、任务详情响应形状：来源在响应中派生（design D3），实体不出现在任何响应形状里。验证：测试断言同一任务对创建者返回个人、对他人返回公司。
- [ ] 3.3 新增集合读取与详情读取入口：分页摘要、先过滤后排序、无权对象不入集合、详情不存在返回不存在语义。验证：`tests/TaskQueryTest.java` 覆盖空结果为成功、末页判据、排序键传递三例。
- [ ] 3.4 新增 `services/ApiException.java` 与 `services/ErrorCode.java`（design D11），并在本节各入口使用：找不到、无权限、状态冲突分别抛出对应族。验证：`mvn -B test` 为 BUILD SUCCESS。

## 4. 审核、驳回重提与终止

- [ ] 4.1 新增审核入口：只作用于待审核，按条件更新做原子转换，受影响行数为 0 即状态冲突（design D7）；接受转进行中，驳回转已驳回且**不写完成时间**。验证：测试覆盖「并发两次审核只有一次成功、另一次冲突」。
- [ ] 4.2 新增驳回后修改并重新提交入口：保留同一任务标识与原文，按提交时职位与起始层进入待审核或进行中。验证：测试断言任务 id 不变且状态按当时配置取值。
- [ ] 4.3 新增关键内容变更后的重新判定：名称、详情、起止时间变更时重跑提交判定；仅查看、审核、终止不触发。验证：测试覆盖触发与不触发各一例。
- [ ] 4.4 新增终止入口：仅创建者可终止、仅进行中的任务可终止、终止写完成时间。验证：`tests/TaskReviewTest.java` 覆盖状态转换矩阵的每一格，含「待审核不可直接完成」「已驳回不可终止为已关闭」「非创建者不能终止」。

## 5. 完成率

- [ ] 5.1 新增完成率读取入口：按东八区自然月，分子为已关闭，分母为进行中与已关闭，待审核与已驳回同时排除在两者之外；分母为零返回可判定的「不适用」结果而非 0%（design D9）。验证：`tests/TaskCompletionRateTest.java` 覆盖「驳回不增分子」「仅待审核或已驳回时分母为零」「按截止月归属」「跨月切换」四例。

## 6. 接口层与错误映射

- [ ] 6.1 扩展 `controller/GlobalExceptionHandler.java`：把 `ErrorCode` 映射到 `VALIDATION_FAILED`/`NOT_FOUND`/`FORBIDDEN`/`STATE_CONFLICT`/`INTERNAL_ERROR` 五个错误族的 HTTP 语义，错误细节不泄露内部信息、不枚举无权任务（design D11）。验证：`tests/TaskApiTest.java` 用 `@WebMvcTest` 断言五个族的 code 与 HTTP 状态。
- [ ] 6.2 新增 `controller/TaskController.java`：只做请求接入与响应组装，自身不含权限分支（`standard--backend-server-foundation`）。验证：测试通过 `@MockitoBean` 替换服务层断言控制器不判权限；人工核对控制器无权限分支。
- [ ] 6.3 全量回归。验证：`mvn -B test` 为 BUILD SUCCESS，且失败响应与成功响应同构（`data` 为 null、`error.fields` 非 null）、中文以 UTF-8 正确编码。

## 7. 契约

- [ ] 7.1 导出并提交 `pandora_server/openapi.json`，使之包含任务端点。验证：契约中任务路径与控制器端点逐条对应，且不含 `servers` 字段。
  - 注：本机无数据库时 `scripts/export-openapi.sh` 无法启动服务（脚本前置要求数据库可用）。若本机无法导出，此任务改为在具备数据库的环境执行，并在提交信息中如实说明契约未随本次更新。

## 8. 前端页面（同一变更的第二阶段，依赖 7.1 的契约）

- [ ] 8.1 管理端任务页的完整增删改查与两端一致的来源判定（`frontend--admin-task`）。验证：`flutter analyze` 无错误，且同一用户两端创建任务的来源判定一致。
- [ ] 8.2 管理端公司十大任务配置：最多十条、可排序、可逐条设置显示，独立保存而不写任务表，删除后不补位不留空位（`frontend--admin-task`）。验证：超过十条被拒、删除后条目整体前移两类用例。
- [ ] 8.3 个人十大任务列表与任务详情页：详情呈现名称、进度（真实状态）、详情、关联人、截止时间，不出现优先级与紧急程度（`frontend--field-personal-top-tasks` 的列表呈现、`frontend--field-task-detail`）。验证：`flutter analyze` 通过，待审核任务详情不被显示为进行中。
- [ ] 8.4 员工端日历月周日三级视图：默认月视图、月格最多三个任务行、年月选择面板确认后生效、逐级返回（`frontend--field-calendar`）。验证：`flutter test` 覆盖三级导航与月格行数上限。
- [ ] 8.5 主页公司任务区域只读呈现，点击进入完整详情，四宫格在任何状态下严格保持两行两列（`frontend--field-home`）。验证：`flutter test` 覆盖四宫格定高与点击进入详情。

## 9. 歧义登记与收尾

- [ ] 9.1 把实现中出现的决策性两难逐条登记到根目录 `QUESTIONS.md` 的 H 组：临时身份接缝、审核起始层的配置形式、公司十大任务配置缺少后端承载规格、API 路径与分页约定、完成率是否可查历史月份、任务表列命名。验证：`QUESTIONS.md` 一览表的 H 组合计与条目数一致。
- [ ] 9.2 更新 `openspec/README.md` 的规格索引与 `openspec/specs/backend--task/spec.md` 的 Scope「实现状态」一行，使其如实反映后端已实现、前端待做。验证：两处描述与代码现状一致，无「尚未实现」的过期表述。
- [ ] 9.3 按 `standard--code-style` 的条目式格式提交到 `feat-task`（关键字只用 NEW/AMEND/FIX，无署名尾注），不提交 `master`。验证：`git log --format=%B` 的每行匹配 `^- (NEW|AMEND|FIX) .+$`，且 `git branch --contains HEAD` 不含 `master`。

## Workflow follow-up

- 本变更归档（`openspec archive implement-task-module`）须在 9.3 之后、且第 8 组全部完成后执行；第 8 组未完成时不得归档，否则未做的前端工作会随变更一起被当作已完成。
- 归档会把 `proposal.md`、`design.md`、`tasks.md` 移入 `openspec/changes/archive/`；`skip_specs: true` 的变更不触碰 `openspec/specs/`。
