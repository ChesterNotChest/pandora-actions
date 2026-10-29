# 验证记录（2026-10-29）

## 基线与交付位置
- 开工前 git fetch --all --prune 成功，检查 origin/dev 最新提交为 a8149a2。
- 从该版本建立独立 worktree，分支原名 codex/task-close-review，按用户要求改名为 task-close-review；原工作区的 openspec/changes/capture-all-field-pages/ 未改动。
- 用户于 2026-10-29 明确要求提交面向 dev 的 PR，覆盖此前暂不提交的指示；截图尚未获得用户审核，MySQL 验证未完成，因此保持活动变更，不提前归档。

## 已实现
- 新增 TO_BE_CLOSED（待关闭），数据库 V37 用单条 ALTER 原子扩展状态约束，不改动历史迁移。
- 创建者通过既有 terminate 路径申请：IN_PROGRESS → TO_BE_CLOSED，不写完成时间。
- 严格上级 review：接受 → CLOSED，记录通过时刻；驳回 → IN_PROGRESS，完成时间为空。
- 待关闭冻结内容、关联人与标签写入、直接逻辑删除、重复申请；权限先于状态检查。
- 审核及申请持有任务行锁，并保留条件状态更新；新增真实 MySQL 并发审核用例，但本机未执行。
- 任务、关联关系和个人名单保留；关闭不等同于逻辑删除。待关闭纳入完成率分母，不计入分子。
- 前端完整显示新状态，申请/审核反馈区分；首页铃铛和状态筛选包括待关闭。
- AI 页支持五状态，修复奇数状态填满网格时的数组越界，窄屏末行补空位、宽屏单行排列。
- 两份 OpenAPI 快照从实际 Springdoc 资源生成，限制生产 controller 包，避免测试 controller 污染；客户端由仓库生成脚本重建。

## 验证结果
- 前端静态检查 flutter analyze --no-pub：无问题。
- 前端相关 850 项测试通过，覆盖任务详情/生成 DTO、首页审核提醒、任务总表、AI、日历、人员日历及管理端审计。
- 后端本地 239 项测试通过（Task*Test 和 PersonCalendar*Test，排除 *MysqlTest）。覆盖状态矩阵、权限、重复请求、完成率、任务删除、真实 SQLite 事务、HTTP 序列化和实际 Springdoc 导出。
- 后端测试使用 -DargLine=-da:org.antlr.v4.runtime...：默认运行触发 ANTLR ArrayPredictionContext 的库内 AssertionError，发生于既有任务查询解析。仅关闭该第三方包的 JVM 断言，其余断言与 JUnit 校验保持启用；未修改应用代码或依赖来掩盖异常。
- OpenSpec 全量严格校验：65 passed，0 failed。
- Dart formatter 在本机 JIT 优化过程中崩溃后，以 --optimization-counter-threshold=-1 完成格式化；没有修改格式规范。
- git diff --check：通过。

## 尚未验证及待决策
- 本机无可用 MySQL 测试服务，Docker daemon 未运行。V37 迁移、MySQL 并发审核及相关 MySQL 回归尚未执行；SQLite 不能代替这些验证。
- 扩大后端测试时，旧 TaskMergeCompositionMysqlTest 因连接被拒而失败；最终本地验证明确排除 MySQL 测试，不将环境失败计为业务通过。
- 严格上级规则使管理员/创始人创建的任务可能没有审核人。本次不自审、不自动通过；详见 QUESTIONS.md task-close-review-1。
- 原有进行中/已关闭逻辑删除合同保持，本次只新增关闭审批状态机，不更改月视图。

## 截图
由生产 TaskDetailBody、真实主题与内嵌字体渲染；展示数据来自测试夹具，不冒充在线业务记录。
- evidence/pending-creator.png：待关闭创建者界面，无修改、删除或重复申请入口。
- evidence/pending-reviewer.png：待关闭上级审核界面。
- evidence/approved-closed.png：审核通过后的已关闭界面。
