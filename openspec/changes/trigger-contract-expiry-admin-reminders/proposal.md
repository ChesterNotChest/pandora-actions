# Proposal

## Why

现有劳动合同到期提示只存在于 Web 表格徽标（0–30 天），管理员在合同到期前 60 天、30 天及当天没有主动提醒入口。需要增加后端每日定时触发能力，明确筛选范围、管理员联系方式读取，并通过公共消息发送能力对接短信/邮件渠道。

## What Changes

- 新增北京时间每天 09:00 的合同到期管理员提醒触发器，围绕业务今天、今天后 30 天、今天后 60 天精确匹配 `ends_on`，分别对应剩余 0/30/60 天。
- 候选范围为在职员工的全部未停用固定期限合同；不因已续签或尚未生效而额外抑制，排除离职员工、已停用合同、无固定期限及非目标结束日合同。
- 复用 `BusinessDate`/`Clock` 计算业务日；明确 09:00 `Asia/Shanghai` 调度与可配置业务日边界的一致性问题。
- 员工姓名按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取当前用户，不使用仅提供姓名且会过滤在职状态的 `UserNamesAdapter`。
- 通过实际管理员枚举 `Position.ADMIN` 读取当前手机号与邮箱；保留 `@Component EmployeeContractExpiryReminderSender` 与原 `Reminder` 字段（合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60），构造器注入 `services.shared.messaging.MessageDelivery`；`sendSms(reminder, phone)`、`sendEmail(reminder, email)` 保持业务签名，内部组装提醒正文/邮件主题后委托公共 `sendSms(phone, text)` / `sendEmail(email, subject, text)`，返回公共 `MessageDelivery.SendResult`（`UNCONFIGURED`/`ACCEPTED`/`FAILED`），不新增本地同名结果 enum。短信含 Pandora、员工姓名、合同编号、到期日、剩余天数；邮件主题为 `Pandora 劳动合同到期提醒`，UTF-8 纯文本同事实；模板在合同模块，公共能力接受原文。
- 短信与邮件分别独立触发：管理员有手机号调用 `sendSms`，有邮箱调用 `sendEmail`，缺哪个跳过哪个，两个都有则分别调用，都缺失则不调用；一个渠道返回 `FAILED` 不阻断另一渠道与下一收件人，不新增去重/队列/补偿/审批决定。
- 依赖新 change `add-textbelt-smtp-delivery` 提供公共 `MessageDelivery` 接口与真实协议实现；本变更只对接接口契约与合同提醒模板/路由，不实现公共发送能力。
- 保持现有 `EmployeeContractReminderClassifier` 的 Web 0–30 天分类、`EmployeeContractStatus.daysUntilExpiry` 语义及上传即同页预览流程不变。
- 不新增通知中心、EMAS、outbox、队列、持久去重账本或补偿平台。

## Capabilities

### New Capabilities

- 无。复用现有 `backend--employee-contract`。

### Modified Capabilities

- `backend--employee-contract`: 新增管理员每日合同到期提醒触发、员工姓名与当前管理员联系方式批量读取、双渠道独立触发及委托公共 `MessageDelivery` 发送要求；现有页面 0–30 天到期提醒要求不变。

## Impact

影响后端劳动合同模块、合同仓储、`UserRepository`（新增批量 `findByIdIn`）与对应测试；依赖新 change `add-textbelt-smtp-delivery` 提供公共消息发送能力，不改上传即同页预览、Web 提醒、数据库状态/字段或公共发送协议本身。
