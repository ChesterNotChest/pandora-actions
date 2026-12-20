# Spec Delta

## ADDED Requirements

### Requirement: 合同到期管理员每日提醒触发

系统 SHALL 在北京时间每天 09:00 触发一轮管理员合同到期提醒，并以同一次触发读取的业务今天的三个目标到期日（当天、后 30 天、后 60 天）精确匹配 `ends_on` 批量读取候选合同。候选 SHALL 为在职员工的全部未停用固定期限合同，剩余天数分别为 0/30/60；离职员工、已停用合同、无固定期限及非目标结束日 MUST NOT 进入候选，且 MUST NOT 因已续签或尚未生效而额外抑制。定时与业务日 MUST 复用注入时钟和 BusinessDate，MUST NOT 使用 JVM 默认时区、浏览器日期或另算一套自然日；现有页面 0–30 天到期提醒分类 MUST 保持不变。

#### Scenario: 三档到期日与在职范围

- **WHEN** 业务今天为 T，存在结束日为 T、T+30、T+60 及相邻日期的未停用固定合同，并含已停用、无固定期限或非目标日期记录
- **THEN** 仅结束日为 T、T+30、T+60 的未停用固定合同被批量取出，剩余天数分别为 0、30、60；邻近日期、已停用和无固定期限不取出；目标合同经由 `ends_on in` 一次批量读取，不逐人查询，且不写入状态或剩余天数

#### Scenario: 离职员工与已停用合同排除

- **WHEN** 命中目标结束日的固定合同属于已离职员工，或合同本身已停用
- **THEN** 两者均不产生管理员提醒；只有当前在职员工的未停用固定合同进入提醒

#### Scenario: 未来合同与已续签合同不抑制

- **WHEN** 在职员工存在尚未生效（开始日晚于业务今天）但结束日命中目标日的未停用固定合同，或存在后续已续签合同而原未停用固定合同仍命中目标日
- **THEN** 命中目标日的未停用固定合同仍产生提醒，不因尚未生效或已续签而额外过滤或抑制

#### Scenario: 员工姓名批量读取

- **WHEN** 候选合同 userId 集合需要解析员工姓名，且用户中存在启用、停用或缺失用户
- **THEN** 仅以去重后的候选 userId 集合调用 `UserRepository.findByIdIn` 一次批量读取当前用户姓名；不调用 `UserNamesAdapter`、不逐合同查询；非在职或缺失用户不进入提醒

#### Scenario: 北京时间09:00与业务日一致

- **WHEN** 调度在北京时间 09:00 触发，注入时钟跨过业务午夜而 UTC 或 JVM 默认日期尚未切换
- **THEN** 调度按 `Asia/Shanghai` 的 09:00 执行，目标日期仅由本次触发的 `BusinessDate.today` 计算为 T、T+30、T+60；不读取 JVM 默认时区或另算北京时间自然日，业务日继续使用既有配置

#### Scenario: 现有页面 0–30 天提醒不变

- **WHEN** 合同剩余 0、30、31、60 天并读取现有页面到期提醒分类
- **THEN** 0–30 天沿用现有即将到期分类与 `daysRemaining`，31 和 60 天不新增为页面即将到期；不修改现有页面提醒分类器、接口或数据库状态/天数字段

### Requirement: 管理员联系方式读取

提醒 SHALL 通过按 `Position.ADMIN` 查询的当前管理员读取手机号与邮箱，MUST NOT 扩大到创始人等其他职位，且 MUST NOT 读取配置快照或逐人附加查询；手机号、邮箱为空白时按缺失处理。

#### Scenario: 管理员当前联系方式

- **WHEN** 提醒轮次读取收件人及联系方式
- **THEN** 仅按 `Position.ADMIN` 读取当前管理员，不含创始人与其他职位；手机号与邮箱取当前用户值，不读快照、不按人新增查询

### Requirement: 短信与邮件发送对接公共能力

`EmployeeContractExpiryReminderSender` SHALL 保持 `@Component`，构造器注入 `services.shared.messaging.MessageDelivery`；保留原 `Reminder` 字段及 `sendSms(reminder, phone)`、`sendEmail(reminder, email)` 业务签名，返回公共 `MessageDelivery.SendResult`（`UNCONFIGURED`/`ACCEPTED`/`FAILED`），MUST NOT 新建本地同名结果 enum。内部组装后委托公共 `sendSms(phone, text)` / `sendEmail(email, subject, text)`：短信含 Pandora、员工姓名、合同编号、到期日、剩余天数；邮件主题为 `Pandora 劳动合同到期提醒`，UTF-8 纯文本正文含同事实；模板留在合同模块，公共能力接受原文。MUST NOT 引入通知中心、EMAS、outbox、队列、持久去重账本、补偿平台或审批决定。

#### Scenario: 短信模板与结果转交

- **WHEN** `sendSms(reminder, phone)` 被调用，公共发送 bean 分别返回 `UNCONFIGURED`、`ACCEPTED` 或 `FAILED`
- **THEN** 方法按 `reminder` 组装含 Pandora、员工姓名、合同编号、到期日、剩余天数的短信正文，调用一次 `MessageDelivery.sendSms(phone, text)`，并将公共结果原样返回；保留原 `Reminder` 字段且不新增本地同名结果 enum，不写 outbox、队列、持久去重、补偿记录或合同数据

#### Scenario: 邮件主题与 UTF-8 纯文本模板

- **WHEN** `sendEmail(reminder, email)` 被调用，公共发送 bean 返回任一 `MessageDelivery.SendResult`
- **THEN** 方法组装主题 `Pandora 劳动合同到期提醒` 与含 Pandora、员工姓名、合同编号、到期日、剩余天数的 UTF-8 纯文本正文，调用一次 `MessageDelivery.sendEmail(email, subject, text)`，并将公共结果原样返回；不新增本地同名结果 enum 或外部协议实现

### Requirement: 管理员短信与邮件分别触发

每个命中目标结束日的合同 SHALL 生成提醒并按当前管理员分别触发短信与邮件渠道：管理员手机号存在时 MUST 调用 `sendSms(reminder, phone)`，邮箱存在时 MUST 调用 `sendEmail(reminder, email)`；两个渠道 MUST 独立判断，二者都有时 MUST 分别调用，缺任一渠道时 MUST 跳过该渠道，两者都缺失时 MUST NOT 调用发送方法。任一渠道返回 `FAILED` MUST NOT 阻断另一渠道、下一管理员或下一合同；不得以手机号优先或回退替代独立判断，不重试、不入队、不写补偿或去重账本。

#### Scenario: 两渠道均有联系方式

- **WHEN** 当前管理员同时有手机号与邮箱，且存在命中目标结束日的合同提醒
- **THEN** 同一提醒分别调用 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)`，分别传入当前手机号与邮箱，并各自转交公共 `MessageDelivery.SendResult`

#### Scenario: 缺少任一联系方式跳过对应渠道

- **WHEN** 当前管理员只有手机号或只有邮箱
- **THEN** 有手机号时只调用 `sendSms(reminder, phone)` 而不调用 `sendEmail`，只有邮箱时只调用 `sendEmail(reminder, email)` 而不调用 `sendSms`；空白联系方式按缺失处理

#### Scenario: 两渠道均无联系方式

- **WHEN** 当前管理员的手机号与邮箱均为空或空白
- **THEN** 不调用 `sendSms` 也不调用 `sendEmail`，不产生实际发送或错误

#### Scenario: 单渠道失败仍继续其他渠道与收件人

- **WHEN** 某管理员或合同的短信渠道返回 `FAILED`（或邮件渠道返回 `FAILED`），且仍存在另一渠道、下一管理员或下一合同的提醒
- **THEN** 另一渠道与下一收件人仍被调用，不因失败中止；不自动重试、不入队、不写去重或补偿记录
