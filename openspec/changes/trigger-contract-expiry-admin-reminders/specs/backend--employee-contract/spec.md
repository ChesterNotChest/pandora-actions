# Spec Delta

## ADDED Requirements

### Requirement: 合同到期管理员每日提醒触发

系统 SHALL 在北京时间每天 09:00 触发一轮管理员合同到期提醒，并以同一次触发读取的业务今天的三个目标到期日（当天、后 30 天、后 60 天）批量读取未停用固定期限合同；已停用、无固定期限及非目标结束日合同 MUST NOT 进入候选。员工姓名 SHALL 按候选合同 userId 去重集合经 `UserRepository.findByIdIn` 一次批量读取，MUST NOT 复用仅返回在职姓名的 `UserNamesAdapter` 或逐合同查询，且 MUST NOT 在 Q1 确认前按在职状态过滤；缺失用户的姓名为空。人员在职、当前与未续签的筛选范围仍待用户确认，确认前 MUST NOT 擅自选定。定时与业务日 MUST 复用注入时钟和 BusinessDate，MUST NOT 使用 JVM 默认时区、浏览器日期或另算一套自然日；现有页面 0–30 天到期提醒分类 MUST 保持不变。

#### Scenario: 三档到期日与批量读取

- **WHEN** 业务今天为 T，存在结束日为 T、T+30、T+60 及相邻日期的未停用固定合同，并含已停用或无固定期限记录
- **THEN** 仅结束日为 T、T+30、T+60 的未停用固定合同被批量取出，邻近日期、已停用和无固定期限不取出；目标合同经由 `ends_on in` 一次批量读取，不逐人查询，且不写入状态或剩余天数

#### Scenario: 员工姓名批量读取

- **WHEN** 候选合同 userId 集合需要解析员工姓名，且用户中存在启用、停用或缺失用户
- **THEN** 仅以去重后的候选 userId 集合调用 `UserRepository.findByIdIn` 一次批量读取，不调用 `UserNamesAdapter`、不按在职状态额外裁剪传入集合、不逐合同查询；缺失用户的 `employeeName` 为空

#### Scenario: 北京时间09:00与业务日一致

- **WHEN** 调度在北京时间 09:00 触发，注入时钟跨过业务午夜而 UTC 或 JVM 默认日期尚未切换
- **THEN** 调度按 `Asia/Shanghai` 的 09:00 执行，目标日期仅由本次触发的 `BusinessDate.today` 计算为 T、T+30、T+60；不读取 JVM 默认时区或另算北京时间自然日，业务日继续使用既有配置

#### Scenario: 现有页面 0–30 天提醒不变

- **WHEN** 合同剩余 0、30、31、60 天并读取现有页面到期提醒分类
- **THEN** 0–30 天沿用现有即将到期分类与 `daysRemaining`，31 和 60 天不新增为页面即将到期；不修改现有页面提醒分类器、接口或数据库状态/天数字段

### Requirement: 管理员联系方式读取

提醒 SHALL 通过按 `Position.ADMIN` 查询的当前管理员读取手机号与邮箱，MUST NOT 扩大到创始人等其他职位，且 MUST NOT 读取配置快照或逐人附加查询。

#### Scenario: 管理员当前联系方式

- **WHEN** 提醒轮次读取收件人及联系方式
- **THEN** 仅按 `Position.ADMIN` 读取当前管理员，不含创始人与其他职位；手机号与邮箱取当前用户值，不读快照、不按人新增查询

### Requirement: 空白短信与邮件发送桩

`EmployeeContractExpiryReminderSender` SHALL 标注为 `@Component` 并由业务操作通过构造器注入；其内部 SHALL 仅定义最小 `Reminder` record（合同 id、员工 id 与姓名、合同编号、到期日、剩余天数仅 0/30/60）和仅 `UNCONFIGURED` 的单值结果类型，仅预留 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)` 两个返回 `UNCONFIGURED` 的方法；MUST NOT 增加额外字段、接口或类层次。两个方法 MUST NOT 调用实际短信或邮件服务，亦 MUST NOT 引入通知中心、EMAS、outbox、队列、持久去重账本、补偿平台或新的运维系统。两个方法何时都调用或优先调用仍待用户确认，确认前 MUST NOT 擅自选定。

#### Scenario: 未配置发送不冒充已发送

- **WHEN** `sendSms(reminder, phone)` 或 `sendEmail(reminder, email)` 被调用
- **THEN** 两个方法均仅返回 `UNCONFIGURED` 单值结果且不存在已发送结果值；接收的 `reminder` 仅含合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60，无额外字段或额外接口类层次；不发起实际短信/邮件或外部网络请求，不写 outbox、队列、持久去重、补偿记录或合同数据；两个方法何时都调用或优先调用在待决确认前不固化
