# Design

## Context

Web 已使用 `POST /api/admin/auth/login`，APP 使用 `POST /api/auth/login`；`BackendAuthRepository.login` 按 `ClientEndpoint.isAdmin` 选路。服务端分别进入 `AuthService.loginAdminConsole` 和 `AuthService.login`，共用 `UserModule.AuthOperations` 校验凭据，签发 ADMIN/FIELD 通道会话。

`AuthOperations` 的会话写事务提交后才返回 `LoginResult`，其中 `user.position` 来自本轮签发的当前职位。`AuthService` 门户可衔接登录成功后的跨模块调用。当前尚无计划中的提醒发送器、业务操作与调度门户，本轮实施需新建。

日期沿用注入的 `BusinessDate.today()`，部署偏移为 `+08:00`。现有 Web 0–30 天分类器用于表格徽标。公共消息能力由 `add-textbelt-smtp-delivery` 的 `services.shared.messaging.MessageDelivery` 提供。

## Goals / Non-Goals

**Goals:**

- 每轮汇总全部命中合同，每个目标管理员的每个可用渠道各发送一次。
- 每天北京时间 09:00 及管理员每次成功登录网站后触发，登录提醒面向本次登录者。
- 两入口共用筛选、聚合及发送，后台外发独立于登录响应。

**Non-Goals:**

- 公共协议和配置继续由消息发送 change 承担。
- 现有合同字段、Web 0–30 天徽标及登录请求响应结构保持原样。
- 提醒按每次触发执行，沿用现有数据模型及运行日志。

## Decisions

1. **门户与后台执行。** 新建 `services/EmployeeContractExpiryReminderService`。`scheduled()` 使用 `@Scheduled(cron = "0 0 9 * * *", zone = "Asia/Shanghai")` 委托 `EmployeeContractModule.EmployeeContractExpiryReminderOperations.runDaily()`。`onAdminLogin(long adminId)` 通过构造器注入的现有 `TaskScheduler.schedule(Runnable, clock.instant())` 投递 `operations.runForAdmin(adminId)`，任务捕获管理员 ID。生产环境复用既有 Spring 调度配置及生命周期。test profile 下，既有 `tests/shared/ModuleTestConfiguration` 提供可控测试 TaskScheduler bean；受影响的 SpringBootTest 引入该配置，直接构造测试注入同类可控调度器，捕获任务后由测试显式执行。后台异常及任务提交异常由提醒门户记录，认证结果保持成功。

2. **登录接线。** `AuthService.loginAdminConsole` 先取得 `operations.loginAdminConsole(...)` 的成功结果，再按可信结果 `Position.ADMIN.label().equals(result.user().position())`（现有标签为“管理员”） 调用提醒门户一次，参数为本次 `user.userId`，随后原样返回登录结果。此时会话写事务已经提交。失败路径保持原异常；`AuthService.login`、当前会话校验、恢复、刷新与退出沿用原行为。实施时同步调整 AuthService 注入及现有直接构造测试，使用真实 loginAdminConsole 成功结果及可控测试调度器验证触发。

3. **收件人。** 项目采用单管理员设计。每日入口通过 `UserRepository.findByPosition(Position.ADMIN)` 读取当前有效管理员；登录入口通过本次管理员 ID 读取当前用户，并确认 `Position.ADMIN`、`AccountStatus.ENABLED`。手机号与邮箱读取当前值；登录入口以本次登录者为目标。管理员缺失、离职或职位已变化时结束该目标的提醒。

4. **共用读取。** 每轮业务操作开始时读取一次 `BusinessDate.today()` 为 T，目标为 T、T+30、T+60；调度时区为 Asia/Shanghai，部署 BUSINESS_ZONE 沿用 +08:00。新增 `EmployeeContractRepository.findByEndsOnIn(Collection<LocalDate>)` 一次读取三个结束日，筛选未停用、FIXED 且有结束日期的合同。候选员工 ID 去重后复用现有 `UserRepository.findByIdInAndStatus(ids, AccountStatus.ENABLED)` 一次批量读取当前在职用户，姓名取当前 realName，缺失用户自然排除。尚未生效或已续签仍按结束日命中。两入口复用同一个读取/聚合方法；原 Web 分类器保持 0–30 天。

5. **聚合与模板。** 新建 `EmployeeContractModule.EmployeeContractExpiryReminderSender`（@Component），明细采用 `Reminder(Long contractId, Long userId, String employeeName, String contractNo, LocalDate endsOn, int daysRemaining)`，remaining 为 0/30/60。每轮将全部命中合同组成同一个 `List<Reminder>`，按 endsOn、contractId 升序；同一员工多份命中合同保留多行，空集合结束。业务签名为 `sendSms(LocalDate businessDate, List<Reminder> reminders, String phone)`、`sendEmail(LocalDate businessDate, List<Reminder> reminders, String email)`。模板包含 Pandora、业务日期、合同总数和每份合同的姓名、编号、到期日、剩余天数；邮件主题固定为 `Pandora 劳动合同到期提醒`，正文为 UTF-8 纯文本。短信也以整份汇总一次提交。

6. **渠道和公共能力。** Sender 构造器注入 MessageDelivery，各委托公共 `sendSms(phone, text)` / `sendEmail(email, subject, text)` 一次，原样返回公共 SendResult（UNCONFIGURED/ACCEPTED/FAILED）。每个目标管理员有非空白手机号时发送一条汇总短信，有非空白邮箱时发送一封汇总邮件，两渠道分别判断；缺少联系方式的渠道发送次数为零。某渠道返回 FAILED 或抛出发送异常时记录失败并继续另一渠道及后续目标管理员。日志记录管理员 ID、触发来源、业务日期与结果，联系方式沿用脱敏约定。

7. **重复触发语义。** 每次登录与每日调度分别重新读取当前合同，独立发送。同日已发送的结果保留在运行日志，后续触发照常执行；数据模型沿用现有表。外发使用公共能力现有超时与一次调用语义。

## Risks / Trade-offs

- 同一管理员当天多次登录、或登录与 09:00 调度同日发生时，会收到多份按各次当前事实生成的汇总。
- 停机错过 09:00 后，登录按照登录当日 T/T+30/T+60 执行；此前日期漏发沿用现有范围。
- 短信供应商对长文本有自身限制；汇总一次提交，渠道失败照常记录，邮件渠道继续执行。
- 后台发送复用现有 Spring 调度线程，耗时受公共能力已有超时控制，调度资源配置保持原样。
