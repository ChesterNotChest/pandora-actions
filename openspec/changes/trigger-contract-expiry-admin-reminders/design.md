# Design

## Context

现有 `backend--employee-contract` 已保存合同事实并有只读派生状态；`EmployeeContractReminderClassifier` 仅服务 Web 表格徽标，窗口为 0–30 天，`EmployeeContractStatus.daysUntilExpiry` 也会把超过 30 天的剩余天数夹为 `null`，不能直接用于 60 天提醒。管理员身份的实际枚举是 `Position.ADMIN`（创始人 `Position.FOUNDER` 是独立职位）；当前手机号、邮箱在 `User` 的 `phone`、`email` 字段，由 `UserRepository.findByPosition(Position.ADMIN)` 批量读取。

核实 `UserRepository` 当前没有 `findByIdIn`，只有按状态过滤的 `findByIdInAndStatus`；计划新增 `List<User> findByIdIn(Collection<Long>)` 用于员工姓名及当前用户状态批量读取。提醒统一以该批量结果读取当前 `User.getRealName()` 与 `User.getStatus()`，不复用仅提供姓名的 `UserNamesAdapter`，也不逐合同补查。现有上传即同页预览流程不在本变更范围内，保持不动。

服务端统一使用注入的 `Clock`（UTC 毫秒节拍）和 `BusinessDate`；`BusinessDate.today()` 按 `pandora.business-zone`（环境变量 `BUSINESS_ZONE`，默认 `+08:00`，只接受固定偏移）换算业务日。现有 Spring 定时调度可复用，不新增独立调度或运维系统。公共短信/邮件发送能力由新 change `add-textbelt-smtp-delivery` 的 `services.shared.messaging.MessageDelivery` 提供，合同提醒只对接其接口契约并组装业务模板。

## Goals / Non-Goals

**Goals:**

- 每日北京时间 09:00 提供薄定时入口，业务处理落在 `services/EmployeeContractModule/`。
- 按业务今天、今天后 30 天、今天后 60 天精确匹配 `ends_on`，筛选在职员工全部未停用固定合同；不因已续签或尚未生效而抑制。
- 员工姓名与当前用户状态按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取，不依赖 `UserNamesAdapter`。
- 按 `Position.ADMIN` 读取当前管理员手机号与邮箱；保留 `@Component EmployeeContractExpiryReminderSender` 与原 `Reminder` 字段，构造器注入 `MessageDelivery`，`sendSms(reminder, phone)` 与 `sendEmail(reminder, email)` 保持业务签名并委托公共发送能力。
- 短信与邮件模板由合同模块组装：短信包含 Pandora、员工姓名、合同编号、到期日、剩余天数；邮件主题为 `Pandora 劳动合同到期提醒`，UTF-8 纯文本正文同事实；返回公共 `MessageDelivery.SendResult`（`UNCONFIGURED`/`ACCEPTED`/`FAILED`），不新增本地同名结果 enum。
- 手机号与邮箱渠道分别独立触发：有哪个调用哪个，缺哪个跳过哪个，两者都有分别调用，都无则不调用；一个渠道返回 `FAILED` 不阻断另一渠道与下一收件人。
- 保留现有 Web 0–30 天提醒分类、`daysUntilExpiry` 行为及上传即同页预览流程不变。

**Non-Goals:**

- 不在本变更实现 Textbelt/SMTP 协议、依赖或配置（由 `add-textbelt-smtp-delivery` 提供），不新增通知中心或 EMAS 渠道。
- 不新增 outbox、队列、持久去重账本、补偿平台、审批决定、运维系统或新的数据库表/列。
- 不改现有上传即同页预览流程、Web 提醒接口/分类器或数据库状态/剩余天数字段。

## Decisions

1. **能力归属与代码位置。** 在现有 `backend--employee-contract` 能力下新增需求。新建薄门户 `services/EmployeeContractExpiryReminderService`，仅包含 `@Scheduled(cron = "0 0 9 * * *", zone = "Asia/Shanghai")` 定时入口，`scheduled()` 只调用一次 `EmployeeContractExpiryReminderOperations.runDaily()`；业务操作负责日期、批量查询、筛选、管理员读取与发送编排。保留 `services/EmployeeContractModule/EmployeeContractExpiryReminderSender` 的 `@Component` 与业务签名，由 `EmployeeContractExpiryReminderOperations` 通过构造器注入；`Sender` 构造器注入 `services.shared.messaging.MessageDelivery`，不另建接口类层次。业务模块不直接操作 HTTP 或外部网络。
2. **09:00 调度与业务日一致性。** 调度时区明确使用 `Asia/Shanghai`（无 DST，当前等同 UTC+8），满足北京时间 09:00；业务日仍只通过注入的 `BusinessDate.today()` 取得，每次触发只取一次并贯穿目标日期计算，禁止 `LocalDate.now()`、JVM 默认时区或再写一套北京时间日期。`BusinessDate` 使用可配置的固定偏移 `BUSINESS_ZONE`（默认 `+08:00`），默认部署下与 `Asia/Shanghai` 的日期边界一致；若部署把 `BUSINESS_ZONE` 改为其他偏移，09:00 北京时间与业务日可能落在不同自然日，这是明确风险而不是静默兜底，本变更要求该功能部署保持 `+08:00`，不改 `BusinessDate` 配置语义。
3. **三档日期与合同范围。** 在劳动合同模块内定义独立的目标偏移 `0/30/60`，业务今天 `T` 对应 `T`、`T+30`、`T+60`（结束当天为 `ends_on == T`，不提前一天），剩余天数分别为 `0/30/60`。在 `EmployeeContractRepository` 增加 `findByEndsOnIn(Collection<LocalDate>)`，一次查询取回三个目标日期的合同，再过滤 `disabled_at != null` 与非 `FIXED`/无结束日期记录。员工维度仅保留当前 `AccountStatus.ENABLED`（在职）用户，不按 `starts_on` 是否已生效、不因存在后续已续签合同而额外抑制；同一员工所有命中日期的未停用固定合同逐份生成提醒。不得复用或修改 `EmployeeContractStatus.daysUntilExpiry` 的 0–30 天窗口，也不得使用 `EmployeeContractReminderClassifier` 作为定时提醒分类器；Web 分类器与页面接口保持原样。
4. **收件人与员工姓名读取。** 使用 `UserRepository.findByPosition(Position.ADMIN)` 批量读取当前管理员，不扩大到 `FOUNDER`、`DEPT_HEAD`、`TEAM_LEAD`、`STAFF`；读取当前 `User.getPhone()` 与 `User.getEmail()`，不使用审计快照、配置或缓存。员工姓名及状态按候选合同 userId 去重集合经新增的 `UserRepository.findByIdIn(Collection<Long>)` 一次批量读取当前 `User`，在内存中以 `AccountStatus.ENABLED` 筛选在职员工；非在职或缺失用户不进入提醒，姓名取当前 `User.getRealName()`，不调用 `UserNamesAdapter`、不逐合同查询。
5. **业务模板、公共委托与结果类型。** `EmployeeContractExpiryReminderSender` 保留原嵌套 `record Reminder(Long contractId, Long userId, String employeeName, String contractNo, LocalDate endsOn, int daysRemaining)`，不增加字段；删除本地同名结果 enum，两个业务方法签名改为 `MessageDelivery.SendResult sendSms(Reminder reminder, String phone)` 与 `MessageDelivery.SendResult sendEmail(Reminder reminder, String email)`，返回公共 `MessageDelivery.SendResult`（`UNCONFIGURED`/`ACCEPTED`/`FAILED`）。内部模板最小明确：短信正文包含 `Pandora`、员工姓名、合同编号、到期日、剩余天数；邮件主题固定为 `Pandora 劳动合同到期提醒`，UTF-8 纯文本正文包含同组事实；模板由合同模块组装，公共能力只接受原文。`sendSms` 组装正文后委托 `messageDelivery.sendSms(phone, text)`，`sendEmail` 组装主题与正文后委托 `messageDelivery.sendEmail(email, subject, text)`，并将公共返回结果原样交回调用方，不做本地结果重分类。`Sender` 为 `@Component`，由 `Operations` 构造器注入，`Sender` 构造器注入 `MessageDelivery`。触发轮次只读，不写 outbox、队列、去重账本、补偿记录、审批决定或业务表；日志/结果不记录手机号、邮箱明文。测试扩展现有 `EmployeeContractReminderBatchTest`，Mockito 只 mock 公共发送 bean，验证 `Reminder` 字段、模板、路由与结果转交；公共能力真实 HTTP/SMTP 协议测试由 `add-textbelt-smtp-delivery` 覆盖。
6. **短信与邮件独立触发。** 对每份命中合同生成一个 `Reminder`，并对每位当前管理员独立判断渠道：手机号非空白时调用 `sendSms(reminder, phone)`，邮箱非空白时调用 `sendEmail(reminder, email)`；两渠道都有则分别调用两个方法，缺一个只跳过该渠道，两者都缺失则不调用；空白联系方式按缺失处理，不做手机号优先或回退，也不因一个渠道缺失而跳过另一渠道。调用返回公共 `MessageDelivery.SendResult`，业务层不重试、不落库；任一渠道返回 `FAILED` 不阻断另一渠道、下一管理员或下一合同的发送。

## Risks / Trade-offs

- `Asia/Shanghai` 调度与 `BUSINESS_ZONE` 固定偏移是两处时区来源；默认 `+08:00` 一致，但部署覆盖 `BUSINESS_ZONE` 会造成 09:00 与业务日错位。缓解：不新增第二套日期计算，测试覆盖注入时钟业务日、目标日期及薄入口委托与 `@Scheduled` cron/zone 元数据，部署维持 `+08:00`。
- 无 outbox/队列/持久去重/补偿：应用停机错过 09:00 不会补发，多实例或重启可能重复触发；公共能力实际发送失败不自动重试，未来需单独的补发/去重决策，当前范围不扩展运维系统或审批决定。
- 发送结果直接使用公共 `MessageDelivery.SendResult`：`ACCEPTED` 仅表示上游接收而非终端送达，`UNCONFIGURED` 表示渠道未配置，`FAILED` 不阻断另一渠道或下一收件人；不新增本地同名结果 enum 或结果分类框架。
- 同一员工可命中多份未停用固定合同，且每位管理员按当前手机号/邮箱分别触发两个渠道，调用次数随合同、管理员和渠道组合增加；这是已确认的独立提醒语义，本轮不引入去重账本，实际外发由公共能力承担。
