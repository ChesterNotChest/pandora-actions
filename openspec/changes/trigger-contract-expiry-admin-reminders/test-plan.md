# Test Plan

## backend--employee-contract

### Requirement: 合同到期管理员每日提醒触发

#### Scenario: 三档到期日与在职范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::adminReminderTargetDatesCoverToday30And60
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderBatchesTargetDatesAndFiltersIneligibleContracts
- Assertion scope: 拟断言业务今天 T 精确匹配 T、T+30、T+60，对应剩余天数 0、30、60，邻近的 T-1、T+29、T+31、T+59、T+61 不匹配；仓储按三个日期集合一次 `findByEndsOnIn` 批量读取，不逐人查询；已停用与无固定期限记录被排除，不写入状态或剩余天数。
- Coverage note: 计划扩展现有 `EmployeeContractTest` 文件并新增上述方法，尚未创建或确认，保持未勾选；不新增 SPEC 检查器或 CI。

#### Scenario: 离职员工与已停用合同排除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderExcludesDepartedEmployeeAndDisabledContract
- Assertion scope: 拟断言候选合同属于已离职（`User.status=DISABLED`）员工或合同自身 `disabled_at` 非空时均不生成提醒；在职员工的未停用固定合同不受影响。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

#### Scenario: 未来合同与已续签合同不抑制

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderDoesNotSuppressFutureOrRenewedContracts
- Assertion scope: 拟断言在职员工的未停用固定合同即使 `starts_on` 晚于业务今天（尚未生效），或员工另有后续已续签合同，只要 `ends_on` 命中 T/T+30/T+60 仍生成提醒；不额外按生效状态或已续签抑制。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

#### Scenario: 员工姓名批量读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::employeeNamesBatchReadFromCandidateUserIds
- Assertion scope: 拟断言候选合同 userId 去重集合只调用一次 `UserRepository.findByIdIn` 批量读取当前用户；使用当前 `User.getRealName()` 填入 `reminder.employeeName`，在职用户进入提醒，非在职或缺失用户不进入提醒；不调用 `UserNamesAdapter`、不逐合同查询。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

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
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

### Requirement: 空白短信与邮件发送桩

#### Scenario: 未配置发送不冒充已发送

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::unconfiguredSenderReturnsUnconfiguredForSmsAndEmail
- Assertion scope: 拟断言直接调用 `sendSms(Reminder, phone)` 与 `sendEmail(Reminder, email)` 均只返回 `SendResult.UNCONFIGURED`；`Reminder` 与 `SendResult` 为 `EmployeeContractExpiryReminderSender` 内部类型，`Reminder` 仅含合同 id、员工 id、员工姓名、合同编号、到期日及剩余天数 0/30/60，不新增接口类层次或额外字段；不发起实际短信、邮件或外部网络调用，不写入 outbox、队列、持久去重账本、补偿记录或合同数据。
- Coverage note: 计划方法尚未创建或确认，保持未勾选；无真实发送提供方，测试不使用 schema 检查。

### Requirement: 管理员短信与邮件分别触发

#### Scenario: 两渠道均有联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::reminderPassesMinimalFieldsAndChannelTargets
- Assertion scope: 拟断言管理员同时有手机号与邮箱时，同一 `Reminder` 分别调用 `sendSms(reminder, phone)` 与 `sendEmail(reminder, email)`，分别传入当前手机号与邮箱；`Reminder` 的合同 id、员工 id 与姓名、合同编号、到期日、剩余天数 0/30/60 正确；两个方法均返回 `UNCONFIGURED`，无实际发送。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

#### Scenario: 缺少任一联系方式跳过对应渠道

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderSkipsMissingChannelContact
- Assertion scope: 拟断言管理员只有手机号时只调用 `sendSms(reminder, phone)` 且不调用 `sendEmail`；只有邮箱时只调用 `sendEmail(reminder, email)` 且不调用 `sendSms`；空白联系方式按缺失跳过对应渠道。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。

#### Scenario: 两渠道均无联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderNoContactsCallsNoSender
- Assertion scope: 拟断言管理员手机号与邮箱均为空或空白时不调用 `sendSms` 也不调用 `sendEmail`，不产生实际发送或错误。
- Coverage note: 计划方法尚未创建或确认，保持未勾选。
