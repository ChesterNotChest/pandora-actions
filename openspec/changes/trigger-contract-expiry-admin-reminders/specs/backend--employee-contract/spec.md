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

### Requirement: 空白短信与邮件发送桩

`EmployeeContractExpiryReminderSender` SHALL 标注为 `@Component` 并由业务操作通过构造器注入；其内部 SHALL 仅定义最小 `Reminder` record（合同 id、员工 id 与姓名、合同编号、到期日、剩余天数仅 0/30/60）和仅 `UNCONFIGURED` 的单值结果类型，仅预留 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)` 两个返回 `UNCONFIGURED` 的方法；MUST NOT 增加额外字段、接口或类层次。两个方法 MUST NOT 调用实际短信或邮件服务，亦 MUST NOT 引入通知中心、EMAS、outbox、队列、持久去重账本、补偿平台或新的运维系统。

#### Scenario: 未配置发送不冒充已发送

- **WHEN** `sendSms(reminder, phone)` 或 `sendEmail(reminder, email)` 被调用
- **THEN** 两个方法均仅返回 `UNCONFIGURED` 单值结果且不存在已发送结果值；接收的 `reminder` 仅含合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60，无额外字段或额外接口类层次；不发起实际短信/邮件或外部网络请求，不写 outbox、队列、持久去重、补偿记录或合同数据

### Requirement: 管理员短信与邮件分别触发

每个命中目标结束日的合同 SHALL 生成提醒并按当前管理员分别触发短信与邮件渠道：管理员手机号存在时 MUST 调用 `sendSms(reminder, phone)`，邮箱存在时 MUST 调用 `sendEmail(reminder, email)`；两个渠道 MUST 独立判断，二者都有时 MUST 分别调用，缺任一渠道时 MUST 跳过该渠道，两者都缺失时 MUST NOT 调用发送方法。不得以手机号优先或回退逻辑替代两个渠道的独立判断，也不得进行实际发送。

#### Scenario: 两渠道均有联系方式

- **WHEN** 当前管理员同时有手机号与邮箱，且存在命中目标结束日的合同提醒
- **THEN** 同一提醒分别调用 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)`，分别传入当前手机号与邮箱；两个方法均返回 `UNCONFIGURED`

#### Scenario: 缺少任一联系方式跳过对应渠道

- **WHEN** 当前管理员只有手机号或只有邮箱
- **THEN** 有手机号时只调用 `sendSms(reminder, phone)` 而不调用 `sendEmail`，只有邮箱时只调用 `sendEmail(reminder, email)` 而不调用 `sendSms`；空白联系方式按缺失处理

#### Scenario: 两渠道均无联系方式

- **WHEN** 当前管理员的手机号与邮箱均为空或空白
- **THEN** 不调用 `sendSms` 也不调用 `sendEmail`，不产生实际发送或错误
