# Proposal

## Why

现有劳动合同到期提示只存在于 Web 表格徽标（0–30 天），管理员在合同到期前 60 天、30 天及当天没有主动提醒入口。需要增加后端每日定时触发能力，明确筛选范围、管理员联系方式读取与短信/邮件空白发送边界。

## What Changes

- 新增北京时间每天 09:00 的合同到期管理员提醒触发器，围绕业务今天、今天后 30 天、今天后 60 天精确匹配 `ends_on`，分别对应剩余 0/30/60 天。
- 候选范围为在职员工的全部未停用固定期限合同；不因已续签或尚未生效而额外抑制，排除离职员工、已停用合同、无固定期限及非目标结束日合同。
- 复用 `BusinessDate`/`Clock` 计算业务日；明确 09:00 `Asia/Shanghai` 调度与可配置业务日边界的一致性问题。
- 员工姓名按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取当前用户，不使用仅提供姓名且会过滤在职状态的 `UserNamesAdapter`。
- 通过实际管理员枚举 `Position.ADMIN` 读取当前手机号与邮箱；`EmployeeContractExpiryReminderSender` 为 `@Component`，初始化由 `EmployeeContractExpiryReminderOperations` 构造器注入；类内定义最小 `Reminder` record（合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60）和仅 `UNCONFIGURED` 的单值结果类型，预留 `sendSms(reminder, phone)`、`sendEmail(reminder, email)` 两个返回 `UNCONFIGURED` 的空方法。
- 短信与邮件分别独立触发：管理员有手机号调用 `sendSms`，有邮箱调用 `sendEmail`，缺哪个跳过哪个，两个都有则分别调用，都缺失则不调用；不接真实发送。
- 保持现有 `EmployeeContractReminderClassifier` 的 Web 0–30 天分类、`EmployeeContractStatus.daysUntilExpiry` 语义及上传即同页预览流程不变。
- 不新增通知中心、EMAS、outbox、队列、持久去重账本或补偿平台。

## Capabilities

### New Capabilities

- 无。复用现有 `backend--employee-contract`。

### Modified Capabilities

- `backend--employee-contract`: 新增管理员每日合同到期提醒触发、员工姓名与当前管理员联系方式批量读取、双渠道独立触发及 `UNCONFIGURED` 发送桩要求；现有页面 0–30 天到期提醒要求不变。

## Impact

影响后端劳动合同模块、合同仓储、`UserRepository`（新增批量 `findByIdIn`）与对应测试；不改上传即同页预览、Web 提醒、数据库状态/字段或外部发送系统。
