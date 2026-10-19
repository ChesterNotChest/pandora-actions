# Tasks

验证命令统一说明：本地沙箱禁止写 `~/.m2`，构建需以更宽权限执行；`mvn -B test` 的成功判据是输出 **BUILD SUCCESS**（PowerShell 会把 Maven 写到 stderr 的日志记成非零退出码，故不看退出码）。

**范围说明**：本变更只含任务模块的**后端**。前端五个页面（管理端任务页与公司十大任务配置、个人十大任务列表、任务详情、日历三级视图、主页公司任务区域）由独立变更 `implement-task-frontend` 承载 —— 它们依赖从本变更导出的契约重新生成客户端，且其中两处还依赖尚未实现的模块。

## 1. 表结构与持久化

- [x] 1.1 新增 `pandora_server/src/resources/db/migration/V2__task.sql`：建立任务表，列为 `id`、`name`、`detail`、`creator_id`、`start_time`、`end_time`、`completed_time`、`status`、`created_time`、`disabled`（design D1）。验证：脚本编号紧随 `V1__baseline.sql`，且不含来源列、进度列与优先级列。
- [x] 1.2 新增 `schema/TaskStatus.java` 与 `schema/Task.java`：四态枚举以名字字符串持久化（design D2），实体字段与 1.1 的列一一对应，逻辑删除标记与创建时间按 `standard--backend-data-model-common` 处理。验证：`mvn -B test` 为 BUILD SUCCESS，且实体中不存在 source/progress/priority 字段。
- [x] 1.3 新增 `repositories/TaskRepository.java`：集合读取的分页摘要查询（先过滤后排序，排序含四项比较键）、单对象详情读取、审核的条件更新、完成率的两项计数。验证：`TaskRepositoryQueryContractTest` 断言排序含四项键且仓储不暴露物理删除。
- [x] 1.4 把任务表与列命名的既有先例缺失登记到根目录 `QUESTIONS.md`（D 组 Q-88）。验证：条目存在且注明「无先例、待第二张表落地时统一」。

## 2. 服务层接缝：身份、职位与权限

- [x] 2.1 新增服务层接口 `services/TaskActorFacts.java` 与临时实现 `services/ConfiguredTaskActorFacts.java`（design D4）。验证：接口与其实现的 javadoc 显式写出「临时接缝、不得进入 master」，并已登记 `QUESTIONS.md` Q-78。
- [x] 2.2 新增 `services/TaskPermission.java`：按权威矩阵 `task` 的两列判定查看与增改，审核走独立资格（design D5）。
- [x] 2.3 新增 `tests/TaskPermissionTest.java` 与 `tests/ConfiguredTaskActorFactsTest.java`。验证：`mvn -B test` 为 BUILD SUCCESS，含管理员与创始人同级、员工无下级时 `hie` 退化为 `slf`、矩阵两列逐格对照三类断言。

## 3. 任务的创建、来源派生与读取

- [x] 3.1 新增 `services/TaskService.java` 的创建入口（门面 + 事务边界，design D5/D6）：按审核起始层配置决定初值为待审核或进行中，最高层职位无需审核。
- [x] 3.2 在 `requests/` 下新增任务创建请求与任务摘要、任务详情响应形状：来源在响应中派生（design D3），实体不出现在任何响应形状里。
- [x] 3.3 新增集合读取与详情读取入口：分页摘要、先过滤后排序、无权对象不入集合、详情不存在返回不存在语义。
- [x] 3.4 新增 `services/ApiException.java` 与 `services/ErrorCode.java`（design D11），并在本节各入口使用：找不到、无权限、状态冲突分别抛出对应族。
  - 验证：`tests/TaskServiceTest.java` 共 17 项覆盖创建、起始层、来源派生、权限、分页与排序；`mvn -B test` 为 BUILD SUCCESS。

## 4. 审核、驳回重提与终止

- [x] 4.1 新增审核入口：只作用于待审核，按条件更新做原子转换，受影响行数为 0 即状态冲突（design D7）；接受转进行中，驳回转已驳回且**不写完成时间**。
- [x] 4.2 新增驳回后修改并重新提交入口：保留同一任务标识与原文，按提交时职位与起始层进入待审核或进行中。
- [x] 4.3 新增关键内容变更后的重新判定：名称、详情、起止时间变更时重跑提交判定；仅查看、审核、终止不触发。
- [x] 4.4 新增终止入口：仅创建者可终止、仅进行中的任务可终止、终止写完成时间。
  - 验证：`tests/TaskReviewTest.java` 共 18 项覆盖状态转换矩阵每一格，含「待审核不可直接完成」「已驳回不可终止为已关闭」「非创建者不能终止」「并发输掉的一次得到冲突」；`mvn -B test` 为 BUILD SUCCESS。

## 5. 完成率

- [x] 5.1 新增完成率读取入口：按东八区自然月，分子为已关闭，分母为进行中与已关闭，待审核与已驳回同时排除在两者之外；分母为零返回「不适用」而非 0%（design D9）。验证：`tests/TaskCompletionRateTest.java` 共 7 项覆盖四类场景，另含月末边界与四舍五入。

## 6. 接口层与错误映射

- [x] 6.1 扩展 `controller/GlobalExceptionHandler.java`：把 `ErrorCode` 映射到五个错误族的 HTTP 语义，错误细节不泄露内部信息、不枚举无权任务（design D11）；另把查询参数类型不符与请求体无法解析从 500 改判为 400。
- [x] 6.2 新增 `controller/TaskController.java`：只做请求接入与响应组装，自身不含权限分支。
- [x] 6.3 全量回归。验证：`mvn -B test` 为 BUILD SUCCESS，共 **82 项**测试通过；`tests/TaskApiTest.java` 共 15 项断言五个族的 code 与 HTTP 状态、失败响应与成功响应同构、中文以 UTF-8 编码。

## 7. 契约

- [x] 7.1 导出并提交 `pandora_server/openapi.json`，含六个任务端点且不含 `servers`。验证：`paths` 为 `/api/tasks`、`/api/tasks/{taskId}`、`/api/tasks/{taskId}/review`、`/api/tasks/{taskId}/resubmit`、`/api/tasks/{taskId}/terminate`、`/api/tasks/completion-rate`。
  - 本机无数据库，故以「禁用 Flyway、`ddl-auto=none`、固定方言、连接池不预检」的方式启动服务后导出；契约仍由控制器派生，未手工编辑。
  - **两端客户端尚未重新生成**：Dart 工具链在本机崩溃（见 design 的风险一节与 `implement-task-frontend`），该步随前端变更执行。

## 8. 歧义登记与收尾

- [x] 8.1 把实现中出现的决策性两难逐条登记到根目录 `QUESTIONS.md` 的 H 组与 D 组。验证：一览表 D 组 1 条、H 组 10 条，合计 11 条，与条目数一致。
- [x] 8.2 更新 `openspec/README.md` 的规格索引与 `openspec/specs/backend--task/spec.md` 的 Scope「实现状态」一行。验证：两处描述与代码现状一致，无「尚未实现」的过期表述。
- [x] 8.3 按 `standard--code-style` 的条目式格式提交到 `feat-task`，不提交 `master`。验证：每次提交的每条信息均通过仓库自带的 `githooks/commit-msg` 校验（退出码 0），且 `git branch --contains HEAD` 不含 `master`。
- [x] 8.4 归档本变更。验证：`openspec archive implement-task-module` 成功，工件移入 `openspec/changes/archive/`，`openspec/specs/` 未被触碰（`skip_specs: true`）。

## 后续变更

- `implement-task-frontend`：契约的客户端生成与五个前端页面。依赖本变更导出的 `pandora_server/openapi.json`；其中管理端公司十大任务配置与任务详情页的关联人还分别依赖 `QUESTIONS.md` Q-83、Q-86 的答复。
