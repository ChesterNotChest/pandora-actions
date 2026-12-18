# Proposal

## Why

现有劳动合同到期提示只存在于 Web 表格徽标（0–30 天），管理员在合同到期前 60 天、30 天及当天没有主动提醒入口。需要增加后端每日定时触发能力，固定触发窗口、收件人读取与空白发送边界，在未确定筛选范围和双渠道策略时保持空白发送边界。

## What Changes

- 新增北京时间每天 09:00 的合同到期管理员提醒触发器，围绕业务今天、今天后 30 天、今天后 60 天三个到期日按 `ends_on in (...)` 批量读取未停用固定合同。
- 复用 `BusinessDate`/`Clock` 计算业务日；明确 09:00 `Asia/Shanghai` 调度与可配置业务日边界的一致性问题。
- 员工姓名按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取，不复用仅返回在职姓名的 `UserNamesAdapter`，不提前裁决 Q11。
- 通过实际管理员枚举 `Position.ADMIN` 读取当前手机号与邮箱；`EmployeeContractExpiryReminderSender` 为 `@Component`，在类内定义最小 `Reminder` record（合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60）和仅 `UNCONFIGURED` 的结果类型，预留 `sendSms(reminder, phone)`、`sendEmail(reminder, email)` 两个空白方法，并由 `EmployeeContractExpiryReminderOperations` 构造器注入；两方法均返回 `UNCONFIGURED` 而不是已发送，何时都调用或优先调用仍按待决项确认。
- 保持现有 `EmployeeContractReminderClassifier` 的 Web 0–30 天分类和 `EmployeeContractStatus.daysUntilExpiry` 语义不变。
- 不接实际短信/邮件，不新增通知中心、EMAS、outbox、队列、持久去重账本或补偿平台；不改 Web 提醒。
- 两项待决事项集中记入 `QUESTIONS.md` 并在 `design.md` 标明，未确认前不固化对应分支。

## Capabilities

### New Capabilities

- 无。复用现有 `backend--employee-contract`。

### Modified Capabilities

- `backend--employee-contract`: 新增管理员每日合同到期提醒触发、员工姓名与当前管理员联系方式批量读取及 `UNCONFIGURED` 发送桩要求；现有页面 0–30 天到期提醒要求不变。

## Impact

影响后端劳动合同模块、合同仓储、`UserRepository`（新增无状态过滤的批量 `findByIdIn`）与对应测试；`QUESTIONS.md` 记录筛选范围及渠道策略待确认项。日期与状态沿用现有合同事实，发送接口预留短信与邮件接入点。
