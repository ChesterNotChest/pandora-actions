# 验证记录

## 范围

本轮仅处理用户选定的既定需求与工程约定。完成率作用域、历史月份、关闭后编辑、删除状态边界、关联端点失效策略等新业务决定未实施；Q-95 手动 AI 生成与重试继续搁置。Q-feat-task-6 的物理外键差距保留为待修复。

实现包括组织关系幂等与事务一致性、公司十大任务独立配置、用户与任务服务端搜索和日期过滤、内容与关联人原子编辑，以及报告生成尝试持久化。新增迁移 V20、V21，不改写已执行迁移。

## 已验证

- OpenSpec 严格全量验证：57 项通过，0 项失败。
- 独立 MySQL 8.4 容器中验证迁移、组织关系并发、任务事务回滚、配置版本冲突与报告尝试跨事务持久化。
- 并发重提测试使用真实 InnoDB 锁等待，不以接口仓储替身代替锁行为。
- 接口快照从实际启动的服务导出，服务端与客户端输入使用同一份契约。

## 最终回归

- `mvn verify`：472 项测试，0 失败、0 错误、0 跳过；使用独立空库 `pandora_test_qfinal`，真实 MySQL 测试已启用。
- 从最终打包 JAR 启动的本地服务重新导出 OpenAPI，与服务端快照及客户端输入快照逐项比较一致。
- 客户端生成未完成：Dart 在运行生成器时原生崩溃。因共享客户端仍未刷新，新增适配器引用的接口及字段尚未经过编译，静态分析和受影响前端测试未能完成，当前工作区不可视为可合并状态。
- Q-107、Q-115、Q-116 保留待联调，待生成成功、分析及前端回归通过后才能清退。后端与规格的通过不代表两端验收通过。

## 环境与隔离

数据库为本任务独立容器，最终回归使用新建空库，未访问部署数据库。客户端生成先后在 Windows Flutter 3.47.4、独立 Flutter 3.47.5 和 Linux Flutter 3.47.5 环境遇到 Dart 编译器原生崩溃；独立缓存中的禁优化、不同 CPU 核及 QEMU 兼容运行尝试亦失败。未手工编写生成客户端，也未修改依赖锁定版本来绕过验证。故障现象不能作为确认某个硬件或 SDK 根因的依据。

未提交、推送或部署。用户原有的 `pr17-review-body.md` 未修改。

最后一次客户端失败日志保存在本地忽略目录 `.ci-artifacts/questions-client-generation-final.log`。已恢复 Windows 依赖缓存路径，锁文件未改变；Windows `pub get --enforce-lockfile` 在依赖解析后仍因开发者模式符号链接要求退出 1，不能登记为完整成功。十个改动的前端源码/测试文件已格式化。独立 Linux 缓存中的实验修改已恢复，容器保留用于复现且已停止。

## 继续验证（2026-10-19）

- 实际运行 Windows `flutter analyze --no-pub`：14 个错误均为共享客户端中缺少新增接口、请求字段或类型；另有一个花括号格式提示已修正并格式化。该结果明确证明客户端生成缺口仍阻断编译，不登记分析通过。
- 另下载独立 Dart `3.15.0-27.0.dev`，不替换用户 Flutter、不修改依赖锁。生成器运行到 swagger 输出后，在 json_serializable 阶段出现原生崩溃；父子进程禁优化的替代执行出现解析器内部 NoSuchMethodError/RangeError，未完成构建。
- 缩小生成输入的实验亦失败；`build.yaml` 与 Windows pub-cache 中临时的进程参数调整已恢复原状，未保留绕过配置。生成目录与锁文件无版本化改动，未把中间缓存当作可交付客户端。
- 当前需要另一可正常运行上述锁定依赖的环境完成生成、静态分析和前端回归；目标尚未达成，Q-107/Q-115/Q-116 不清退。


## PR #21 审阅修订（2026-10-19）

- 按审阅结论修复本 PR 新增的 `TaskRepository.findSummariesFiltered`（含公司候选调用）及 `UserRepository.searchByStatus`：使用构造器摘要 DTO 投影，数据库 SELECT 不再取任务详情、完成时间或用户口令散列等非摘要列。任务详情仍可参与关键字过滤；既有其他实体查询不在本轮改造范围。
- 新增真实 SQL 断言验证选择列，并验证仅详情命中时仍可检索、日期区间过滤先于分页、总数为过滤后数量。`LiteralKeywordMysqlTest` 四项通过。
- 完整 `mvn clean verify -Dspring.config.import=` 退出 0：473 项测试，0 失败、0 错误、0 跳过，启用真实 MySQL。测试使用任务专属容器 `pandora-questions-mysql`、新建独立库 `pandora_test_pr21_projection`，不访问部署数据库。
- `openspec validate --all --strict`：57 项通过，0 失败。
- 分页描述只表示零起始 page、1..100 大小范围及共享响应形状。用户入口继承的纠正行为未修改，任务和公司候选仍拒绝非法参数；本轮不宣称非法参数处理已统一。
- 本轮未生成或验收共享 Dart 客户端，未解决最新 dev 撤回手选配置造成的需求与合并冲突；PR 继续草稿、不可合并。AI 持久化不包含生成途中崩溃后的 IN_PROGRESS 自动恢复。
- 本次不修改请求、响应字段或路由，不更新 OpenAPI 快照；没有部署或真实外部模型调用。日志保存在本地忽略目录 `.ci-artifacts/pr21-projection-verify.log` 与 `.ci-artifacts/pr21-projection-openspec.log`。


## PR #21 第二轮复审修订（2026-10-20）

- 将 `TaskListRow`、`UserListRow` 移至 `requests/`，按 `standard--backend-data-access` 的目录职责要求保留 `repositories/` 单表访问文件约定；同步 JPQL 构造器全限定名、服务及测试导入，移除同包冗余导入。没有新建目录或放宽规范。
- 保留原摘要投影与字段映射；API 字段、路由、迁移和 OpenAPI 快照没有改变。全源码检索确认无旧 `repositories.TaskListRow` / `repositories.UserListRow` 引用。
- `mvn clean verify -Dspring.config.import=` 退出 0：473 项测试，0 失败、0 错误、0 跳过，启用真实 MySQL。使用任务容器 `pandora-questions-mysql` 新建独立库 `pandora_test_pr21_rereview`，未访问部署数据库。
- `LiteralKeywordMysqlTest` 四项通过，包括实际 SQL 的选择列断言与详情关键字、范围、过滤后分页总数检查。
- `openspec validate --all --strict`：57 项通过，0 失败；另人工核对目录规则，不以规格格式验证替代实现合规检查。`git diff --check` 通过。
- 日志：本地忽略目录 `.ci-artifacts/pr21-rereview-verify.log`、`.ci-artifacts/pr21-rereview-openspec.log`。本次未重复前端测试、未导出契约、未合并 dev、未部署；原客户端及需求对齐阻塞不变，PR 继续草稿。
