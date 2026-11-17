# Design

## Context

基线 dev 09394af1，42 个选定核心类、227 个 public 方法。首轮 1270 项、1269 通过、1 真实模型用例跳过。静态直接调用仅提供候选，不能确认断言含义；静态方法、间接调用及同一测试内多输入会导致漏计。

## Goals / Non-Goals

Goals：优先补充共享分页、口令、业务时间、任务审核规则、日志提交门面，逐条使用真实输入和可观察断言；复跑全部 JUnit/MySQL 并产出可复核证据。

Non-Goals：改生产实现；为无输入的 getter/生成器伪造异常输入；承诺本轮已完成所有 227 方法的人工认证；真实付费模型调用。

## Decisions

1. 新增四个 focused test 类：CoreInputPartitionTest（Paging/PasswordPolicy）、BusinessTimePartitionTest、TaskReviewPolicyPartitionTest、JournalFacadePartitionTest。沿用 JUnit/Mockito，无新依赖。
2. 输入域有边界者使用等价类与边界三点；无业务边界的类型化助手测普通值、日期换日/月末和文档定义的拒绝/空值语义。NPE 等内部前置条件违反仅作健壮性记录，不能冒充业务异常处理合规。
3. 审核规则的无效身份使用负 actorId，不把 null 依赖导致的 NPE 作为业务异常；验证短路不读取身份事实。不对 requiresReview(creator) 无负身份合同强行增加新要求。
4. 日志门面用真实 JournalService、依赖 JournalWriter/JournalReportPort 用 mock；验证保存顺序、最小/空标签集合转发、写入拒绝不调投递、投递抛错/null 不反转原文提交结果。
5. 用清单记录每个新增测试的被测签名、类别、输入、预期、是否业务异常/仅前置条件、执行来源。每条测试为独立 @Test，不把循环次数当用例数。
6. 首轮报告保留在历史文件；更新报告区分补测前后，不能仅通过扩大候选分类得出新达标率。当前源码的完整方法清单与机器运行结果分开。

## Risks / Trade-offs

- 局部补测有助于明确共享规则，但不能推导所有上层服务完整通过三类覆盖要求。剩余不确认方法逐项留 CSV。
- 时间类无参 now/zone、随机口令 generateInitial 没有异常输入；只记录合理性质和适用性，不对所有方法强求无意义的三种输入。
- Mock 依赖测试不证明数据库/真实模型。继续全套 MySQL 集成测试，真实模型仍标跳过。
