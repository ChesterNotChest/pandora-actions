# Test Plan

## backend--employee-contract

### Requirement: 合同到期管理员每日提醒触发

#### Scenario: 三档到期日与批量读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::adminReminderTargetDatesCoverToday30And60
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderBatchesTargetDatesAndFiltersIneligibleContracts
- Assertion scope: 拟断言业务今天 T 精确匹配 T、T+30、T+60，邻近的 T-1、T+29、T+31、T+59、T+61 不匹配；仓储按三个日期集合一次 `findByEndsOnIn` 批量读取，不逐人查询；已停用与无固定期限记录被排除，不写入状态或剩余天数。
- Coverage note: 计划扩展现有 `EmployeeContractTest` 文件并新增上述方法，尚未创建或确认，保持未勾选；不新增 SPEC 检查器或 CI。候选合同的员工在职/当前/未续签筛选属于 `QUESTIONS.md` `feat-better-for-eyes-11` 待决项，本场景不预先断言，测试夹具避免依赖该选择。

#### Scenario: 员工姓名批量读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::employeeNamesBatchReadWithoutStatusPrefilter
- Assertion scope: 拟断言候选合同 userId 去重集合只调用一次 `UserRepository.findByIdIn` 批量读取，返回的启用与停用用户姓名均被使用，不调用 `UserNamesAdapter`、不按在职状态裁剪传入集合、不逐合同查询；缺失用户时 `reminder.employeeName` 为空。
- Coverage note: 计划方法尚未创建或确认，保持未勾选；Q11 候选合同范围仍待用户回复，本场景只断言姓名批量读取不提前按在职状态裁决，不选定候选范围。

#### Scenario: 北京时间09:00与业务日一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::dailyReminderUsesBusinessDateAcrossMidnight
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::scheduledReminderDelegatesOnceWithAsiaShanghaiCron
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderBatchesTargetDatesAndFiltersIneligibleContracts
- Assertion scope: 拟断言注入时钟在 `+08:00` 业务午夜两侧分别得到当天的 T、T+30、T+60，目标日期随 `BusinessDate.today()` 切换而不随 UTC 或 JVM 默认日期切换；单次触发只取一次业务今天；在现有 `AdjustableClock` 注入下直接调用薄门户 `scheduled()`，断言只委托 `EmployeeContractExpiryReminderOperations.runDaily()` 一次，并读取 `scheduled` 的 `@Scheduled` 元数据断言 cron 为 `0 0 9 * * *`、zone 为 `Asia/Shanghai`。
- Coverage note: 计划方法尚未创建或确认，保持未勾选；cron/zone 元数据断言放在现有业务日测试文件方法中，不新增独立 SPEC 检查器或 CI；`BUSINESS_ZONE` 被覆盖时的错位风险按设计说明处理，不在本测试静默修正。

#### Scenario: 现有页面 0–30 天提醒不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::webReminderWindowRemainsZeroToThirty
- Assertion scope: 拟断言现有 `EmployeeContractReminderClassifier` 对 0、1、30 天仍返回即将到期及准确天数，31 和 60 天不返回页面即将到期；`EmployeeContractStatus.REMINDER_WINDOW_DAYS` 与 `daysUntilExpiry` 的 0–30 天语义保持不改为 60 天。
- Coverage note: 现有相关用例已覆盖部分 0/1/30/31 边界；拟新增方法补 60 天回归，尚未创建，保持未勾选。

### Requirement: 管理员联系方式读取

#### Scenario: 管理员当前联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminRecipientsUseCurrentPositionAndContacts
- Assertion scope: 拟断言收件人通过 `UserRepository.findByPosition(Position.ADMIN)` 读取，只含 `Position.ADMIN` 而不含创始人或其他职位；读取当前 `User.getPhone()`、`User.getEmail()` 值，不读取配置快照、不使用逐人附加查询。
- Coverage note: 计划方法尚未创建或确认，保持未勾选；双渠道编排属于 `QUESTIONS.md` `feat-better-for-eyes-12` 待决项，本场景不断言双渠道优先级或独立发送次数，仅验证收件人读取范围与当前值。

### Requirement: 空白短信与邮件发送桩

#### Scenario: 未配置发送不冒充已发送

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::unconfiguredSenderReturnsUnconfiguredForSmsAndEmail
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::reminderPassesMinimalFieldsAndChannelTargets
- Assertion scope: 拟断言直接调用 `sendSms(Reminder, phone)` 与 `sendEmail(Reminder, email)` 均只返回 `SendResult.UNCONFIGURED`；短信/邮件调用分别收到当前手机号/邮箱参数，`Reminder` 仅含合同 id、员工 id、员工姓名、合同编号、到期日及剩余天数 0/30/60；`Reminder` 与 `SendResult` 为 `EmployeeContractExpiryReminderSender` 内部类型，不新增接口类层次或额外字段；不发起实际短信、邮件或外部网络调用，不写入 outbox、队列、持久去重账本、补偿记录或合同数据。
- Coverage note: 计划方法尚未创建或确认，保持未勾选；`feat-better-for-eyes-12` 未确认前不断言两个方法是否都调用、调用先后或手机号优先；无真实发送提供方，测试不使用 schema 检查。
