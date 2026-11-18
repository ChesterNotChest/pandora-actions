# Design

## Context

基线 dev 09394af1，42 个选定核心类、227 个 public 方法。首轮 1270 项、1269 通过、1 跳过（历史）；旧发布 1383/1（1 失败、1 跳过，历史）；1688/0/0/1 是**节假日来源自动抓取改造之前**的共享全量结果（最后触达后端源的 9d296b71；33b302c0 与 3a42284f 的 pandora_server/src 与之相同，真实模型测试跳过）。改造后尚未重跑全量，当前只确认 `*Holiday*Test,BusinessTimePartitionTest` 定向 165 项通过（含节假日 113 项）。静态直接调用仅提供候选，不能确认断言含义；静态方法、间接调用及同一测试内多输入会导致漏计。

## Goals / Non-Goals

Goals：优先补充共享分页、口令、业务时间、任务审核规则、日志提交门面，逐条使用真实输入和可观察断言；复用共享全量运行并产出可核对的类级结果。

Non-Goals：改生产实现；为无输入的 getter/生成器伪造异常输入；承诺本轮已完成所有 227 方法的人工认证；真实付费模型调用；修改唯一用例报告。

## Decisions

1. 新增四个 focused test 类：CoreInputPartitionTest（Paging/PasswordPolicy）、BusinessTimePartitionTest、TaskReviewPolicyPartitionTest、JournalFacadePartitionTest。沿用 JUnit/Mockito，无新依赖。
2. 输入域有边界者使用等价类与边界三点；无业务边界的类型化助手测普通值、日期换日/月末和文档定义的拒绝/空值语义。NPE 等内部前置条件违反仅作健壮性记录，不能冒充业务异常处理合规。
3. 审核规则的无效身份使用负 actorId，不把 null 依赖导致的 NPE 作为业务异常；验证短路不读取身份事实。不对 requiresReview(creator) 无负身份合同强行增加新要求。
4. 日志门面用真实 JournalService、依赖 JournalWriter/JournalReportPort 用 mock；验证保存顺序、最小/空标签集合转发、写入拒绝不调投递、投递抛错/null 不反转原文提交结果。
5. 用清单记录每个新增测试的被测签名、类别、输入、预期、是否业务异常/仅前置条件、执行来源。每条测试为独立 @Test，不把循环次数当用例数。
6. 唯一报告保持原样，不把运行结果写回报告；改造前共享全量结果由 `complete-backend-core-test-coverage` 写入其 `openspec/changes/complete-backend-core-test-coverage/evidence/current-run-results.json`，本变更只引用其中的四个类级结果，不写入该共享记录。`complete-backend-core-test-coverage` 已将 09394af1 的 1383/1 CSV/JUnit/JaCoCo/覆盖率图/中期报告 DOCX/退出码/manifest 移入 `evidence/historical/`，不得称为 current；1688 也不是改造后当前树的全量结果。
7. 独立 review：旧 `review.md` 仅覆盖初始计划；test-plan 勾选和证据归属更新后，必须由新的 fresh-context reviewer 重新审阅，旧 APPROVE 不得用于归档。

## Risks / Trade-offs

- 局部补测有助于明确共享规则，但不能推导所有上层服务完整通过三类覆盖要求。剩余不确认方法逐项留 CSV。
- 时间类无参 now/zone、随机口令 generateInitial 没有异常输入；只记录合理性质和适用性，不对所有方法强求无意义的三种输入。
- Mock 依赖测试不证明数据库/真实模型。继续共享全套 MySQL 回归，真实模型测试仍标跳过。
- 旧证据命名/归属混淆：已用 `historical/` 目录、文件名后缀和 `current-run-results.json` 的 ownership 字段区分；不得把 1383/1 或 1682 当 current。
- 独立 review 与官方 `openspec-verify-change` 尚未完成，不能声称已审阅或已 verify。
