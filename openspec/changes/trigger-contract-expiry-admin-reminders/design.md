# Design

## Context

现有 `backend--employee-contract` 已保存合同事实并有只读派生状态；`EmployeeContractReminderClassifier` 仅服务 Web 表格徽标，窗口为 0–30 天，`EmployeeContractStatus.daysUntilExpiry` 也会把超过 30 天的剩余天数夹为 `null`，不能直接用于 60 天提醒。管理员身份的实际枚举是 `Position.ADMIN`（创始人 `Position.FOUNDER` 是独立职位）；当前手机号、邮箱在 `User` 的 `phone`、`email` 字段，由 `UserRepository.findByPosition(Position.ADMIN)` 批量读取。

核实 `UserRepository` 当前没有 `findByIdIn`，只有按状态过滤的 `findByIdInAndStatus`；计划新增 `List<User> findByIdIn(Collection<Long>)` 用于员工姓名批量读取。现有 `UserNamesAdapter.realNamesOf` 内部调用 `findByIdInAndStatus(..., AccountStatus.ENABLED)`，只返回在职姓名，不能复用，否则会在 Q11 未确认前提前过滤离职员工。

服务端统一使用注入的 `Clock`（UTC 毫秒节拍）和 `BusinessDate`；`BusinessDate.today()` 按 `pandora.business-zone`（环境变量 `BUSINESS_ZONE`，默认 `+08:00`，只接受固定偏移）换算业务日。现有 Spring 定时调度可复用，不新增独立调度或运维系统。仓库当前没有短信/邮件发送能力。

## Goals / Non-Goals

**Goals:**

- 每日北京时间 09:00 提供薄定时入口，业务处理落在 `services/EmployeeContractModule/`。
- 按业务今天、今天后 30 天、今天后 60 天以 `ends_on in (...)` 批量读取合同，保留已停用/无固定期限排除规则。
- 员工姓名按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取，不依赖 `UserNamesAdapter`，不提前处理 Q11。
- 按 `Position.ADMIN` 读取当前管理员手机号与邮箱；`EmployeeContractExpiryReminderSender` 仅预留 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)` 两个 `UNCONFIGURED` 空白方法。
- 保留现有 Web 0–30 天提醒分类和 `daysUntilExpiry` 行为，不改数据库状态/剩余天数字段。

**Non-Goals:**

- 不接实际短信/邮件、外部发送服务、通知中心或 EMAS 渠道。
- 不新增 outbox、队列、持久去重账本、补偿平台、运维系统或新的数据库表/列。
- 保持现有 Web 提醒接口和分类器的语义。
- 不在用户回复前选定候选合同筛选范围或双渠道编排策略。

## Decisions

1. **能力归属与代码位置。** 在现有 `backend--employee-contract` 能力下新增需求。新建薄门户 `services/EmployeeContractExpiryReminderService`，仅包含 `@Scheduled(cron = "0 0 9 * * *", zone = "Asia/Shanghai")` 定时入口，`scheduled()` 只调用一次 `EmployeeContractExpiryReminderOperations.runDaily()`；业务操作负责日期、批量查询、筛选扩展点、管理员读取与发送调用。`services/EmployeeContractModule/EmployeeContractExpiryReminderSender` 标注 `@Component` 并由 `EmployeeContractExpiryReminderOperations` 通过构造器注入；不另建接口类层次。业务模块不直接操作 HTTP 或外部网络。
2. **09:00 调度与业务日一致性。** 调度时区明确使用 `Asia/Shanghai`（无 DST，当前等同 UTC+8），满足北京时间 09:00；业务日仍只通过注入的 `BusinessDate.today()` 取得，每次触发只取一次并贯穿目标日期计算，禁止 `LocalDate.now()`、JVM 默认时区或再写一套北京时间日期。`BusinessDate` 使用可配置的固定偏移 `BUSINESS_ZONE`（默认 `+08:00`），默认部署下与 `Asia/Shanghai` 的日期边界一致；若部署把 `BUSINESS_ZONE` 改为其他偏移，09:00 北京时间与业务日可能落在不同自然日，这是明确风险而不是静默兜底，本变更要求该功能部署保持 `+08:00`，不改 `BusinessDate` 配置语义。
3. **三档日期与仓储批量读取。** 在劳动合同模块内定义独立的目标偏移 `0/30/60`，业务今天 `T` 对应 `T`、`T+30`、`T+60`（结束当天为 `ends_on == T`，不提前一天）。在 `EmployeeContractRepository` 增加 `findByEndsOnIn(Collection<LocalDate>)`，一次查询取回三个目标日期的合同，再过滤 `disabled_at != null` 与非 `FIXED`/无结束日期记录。不得复用或修改 `EmployeeContractStatus.daysUntilExpiry` 的 0–30 天窗口，也不得使用 `EmployeeContractReminderClassifier` 作为定时提醒分类器；Web 分类器与页面接口保持原样。
4. **收件人与员工姓名读取。** 使用 `UserRepository.findByPosition(Position.ADMIN)` 批量读取当前管理员，不扩大到 `FOUNDER`、`DEPT_HEAD`、`TEAM_LEAD`、`STAFF`；读取当前 `User.getPhone()` 与 `User.getEmail()`，不使用审计快照、配置或缓存。员工姓名按候选合同 userId 去重集合经新增的 `UserRepository.findByIdIn(Collection<Long>)` 一次批量读取当前 `User.getRealName()`，不按 `AccountStatus` 过滤、不复用 `UserNamesAdapter`、不逐合同查询；未命中用户的 `employeeName` 为 `null`。候选合同范围仍由 Q1 待决，姓名读取不提前裁决；空联系方式与渠道选择的组合规则依赖 Q2，不提前固化。
5. **发送桩、载体与结果类型。** `EmployeeContractExpiryReminderSender` 内定义嵌套类型 `record Reminder(Long contractId, Long userId, String employeeName, String contractNo, LocalDate endsOn, int daysRemaining)` 与 `enum SendResult { UNCONFIGURED }`，只预留 `SendResult sendSms(Reminder reminder, String phone)` 与 `SendResult sendEmail(Reminder reminder, String email)`；两者均返回 `UNCONFIGURED`，不定义接口、抽象类或通用结果架构，不增加 `Reminder` 字段，`daysRemaining` 仅取 0/30/60。`Sender` 为 `@Component`，由 `Operations` 构造器注入；两个方法不调用外部网络或真实短信/邮件。两个方法何时都调用或优先调用按 Q2 待确认，不提前固化。触发轮次只读，不写 outbox、队列、去重账本、补偿记录或业务表；日志/结果不记录手机号、邮箱明文。由于未引入持久去重/分布式锁，重启或多实例可能重复触发，未来接真实发送前需另行决策；当前范围不解决，也不引入补偿平台或调度锁。
6. **待决点隔离。** 候选合同筛选范围与双渠道编排只在 `EmployeeContractExpiryReminderOperations` 的筛选/编排扩展点保留边界，未获用户回复前不固化，不以任一选项作为默认值。

## Open Questions

- **Q1（`QUESTIONS.md`：`feat-better-for-eyes-11`，待用户回复）：** 定时提醒筛选范围三选一：仅在职员工且未停用固定合同；所有未停用固定合同；当前且未续签的合同。本设计不选定，仓库批量读取后再应用确认后的筛选规则。
- **Q2（`QUESTIONS.md`：`feat-better-for-eyes-12`，待用户回复）：** 短信与邮件双渠道是各自处理还是手机号优先。本设计不选定，不固化两个方法何时都调用还是优先调用。

## Risks / Trade-offs

- `Asia/Shanghai` 调度与 `BUSINESS_ZONE` 固定偏移是两处时区来源；默认 `+08:00` 一致，但部署覆盖 `BUSINESS_ZONE` 会造成 09:00 与业务日错位。缓解：不新增第二套日期计算，测试覆盖注入时钟业务日、目标日期及薄入口委托与 `@Scheduled` cron/zone 元数据，部署维持 `+08:00`。
- 无 outbox/队列/持久去重/补偿：应用停机错过 09:00 不会补发，多实例或重启可能重复触发；当前空白桩不产生实际发送，未来接入真实发送前需单独评估，当前范围不扩展运维系统。
- 发送桩返回 `UNCONFIGURED` 可能被上层误当成功；设计使用单值结果类型明确表达“未配置”，测试断言 `sendSms`/`sendEmail` 均只返回 `UNCONFIGURED`。
- 员工姓名批量读取不依赖在职状态，缺失用户返回空姓名；Q1/Q2 未定时无法完成真实筛选和双渠道编排，按待决隔离，避免先固化后再返工或误发。
