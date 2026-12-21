# Test Plan

## backend--employee-contract

### Requirement: 合同到期管理员每日提醒触发

#### Scenario: 三档到期日与在职范围

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractStatusTest.java::adminReminderTargetDatesCoverToday30And60
- Assertion scope: 输入为存在结束日为 T、T+30、T+60 及相邻日期的合同；断言本轮一次批量读取三个目标结束日，剩余天数为 0、30、60；T-1、T+29、T+31、T+59、T+61 排除，合同字段保持原样。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 离职员工与已停用合同排除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderExcludesDepartedEmployeeAndDisabledContract
- Assertion scope: 输入为候选合同属于离职或缺失用户，或合同已停用、无固定期限、结束日期为空；断言上述合同排除，当前在职员工的未停用固定合同进入汇总。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 未来合同与已续签合同不抑制

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::adminExpiryReminderDoesNotSuppressFutureOrRenewedContracts
- Assertion scope: 输入为命中合同尚未生效，或员工已有后续续签合同；断言该命中的未停用固定合同仍进入汇总。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 员工姓名批量读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::employeeNamesBatchReadFromCandidateUserIds
- Assertion scope: 输入为本轮需要解析候选合同的姓名及在职状态；断言按去重候选员工 ID 调用现有 findByIdInAndStatus(ids,AccountStatus.ENABLED) 一次；多份合同共用当前姓名与状态结果，离职或缺失用户排除。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 北京时间09:00与业务日一致

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::scheduledReminderDelegatesOnceWithAsiaShanghaiCron
- Assertion scope: 输入为北京时间09:00触发，且注入时钟跨过 +08:00 业务午夜；直接调用 scheduled 验证仅委托 runDaily 一次，并核对 cron=0 0 9 * * *、zone=Asia/Shanghai；注入时钟跨午夜验证每轮一次 BusinessDate.today 和 T/T+30/T+60 切换。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 现有页面 0–30 天提醒不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderClassifierTest.java::webReminderWindowRemainsZeroToThirty
- Assertion scope: 输入为读取剩余 0、30、31、60 天合同的 Web 提醒；断言0–30 天继续采用既有即将到期分类与天数，31 和 60 天采用原有分类，接口与合同字段保持原样。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

### Requirement: 管理员网站登录触发提醒

#### Scenario: 管理员网站登录成功

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::adminWebLoginSchedulesContractDigestAfterSessionCommit
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractBusinessDateTest.java::reminderPortalUsesControlledSchedulerInTestProfile
- Assertion scope: 使用真实 loginAdminConsole 成功结果并断言其 user.position 为 Position.ADMIN.label()（管理员）；用可控 TaskScheduler 捕获 Runnable，断言投递前会话已提交、登录已得到原会话结果，任务未执行时合同查询和发送次数为零；执行任务后使用本次管理员 ID 调用 runForAdmin 一次。SpringBootTest 引入既有 tests/shared/ModuleTestConfiguration 的可控 TaskScheduler bean，验证 test profile 关闭假日远程源和生产 OSS 装配时提醒门户仍能装配，捕获任务仅由测试显式执行。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: APP登录与会话恢复保持原行为

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::fieldLoginAndSessionOperationsDoNotScheduleContractDigest
- Assertion scope: 输入为管理员通过 APP 登录，或客户端校验、恢复、刷新已有会话；断言请求按现有会话流程完成，合同提醒任务投递次数为零。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 失败登录保持原行为

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::failedAdminLoginDoesNotScheduleContractDigest
- Assertion scope: 输入为网站登录因凭据错误、停用状态或职位准入被拒绝；断言返回既有失败响应，合同提醒任务投递次数为零。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 发送等待或失败与登录分离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthServiceTest.java::contractDigestFailureOrPendingTaskKeepsLoginSuccessful
- Assertion scope: 输入为提醒任务尚未执行、渠道响应较慢、发送失败或任务投递失败；断言登录返回已签发的成功会话；后台任务可在登录请求结束后执行，提醒失败由提醒处理记录。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 每次登录分别触发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::dailyAndEachLoginRunIndependentDigests
- Assertion scope: 输入为同一管理员当日多次成功登录，或当天已有09:00提醒；断言每次登录分别按当前合同事实触发汇总，先前触发结果保持原样。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

### Requirement: 管理员联系方式读取

#### Scenario: 管理员当前联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::dailyAndLoginRecipientsUseCurrentAdminContacts
- Assertion scope: 输入为每日或登录入口确定收件人及联系方式；断言使用当前在职 ADMIN 的手机号和邮箱；登录以本次登录者为目标；创始人及其他职位、已离职或缺失目标排除。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

### Requirement: 合同到期提醒聚合发送

#### Scenario: 多份合同聚合为一次发送

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::multipleContractsProduceOneDigestPerChannel
- Assertion scope: 输入为一轮命中不同员工或同一员工的多份合同，覆盖0/30/60天节点；断言每个目标管理员每个可用渠道接收一次汇总；全部合同各占一行，数量、日期、字段和排序正确。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 空结果结束本轮

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::emptyContractDigestDoesNotSend
- Assertion scope: 输入为筛选后没有合资格合同；断言本轮邮件和短信发送次数均为零。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

### Requirement: 短信与邮件发送对接公共能力

#### Scenario: 短信模板与结果转交

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::smsSenderBuildsDigestAndForwardsPublicResult
- Assertion scope: 输入为向目标管理员发送非空合同汇总短信；断言文本包含Pandora、业务日期、合同总数和全部明细，公共短信能力调用一次，分别返回UNCONFIGURED/ACCEPTED/FAILED时原样转交；Mockito仅mock公共MessageDelivery，直接调用真实Sender。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 邮件主题与UTF-8纯文本模板

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::emailSenderBuildsDigestAndForwardsPublicResult
- Assertion scope: 输入为向目标管理员发送非空合同汇总邮件；断言主题为Pandora 劳动合同到期提醒；UTF-8正文含业务日期、总数及全部明细；公共邮件能力调用一次，分别返回UNCONFIGURED/ACCEPTED/FAILED时原样转交；Mockito仅mock公共MessageDelivery，真实MIME/SMTP由公共发送change覆盖。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

### Requirement: 管理员短信与邮件分别触发

#### Scenario: 两渠道均有联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestCallsBothAvailableChannelsOnce
- Assertion scope: 输入为管理员同时有手机号和邮箱，且存在合资格合同；断言同一汇总分别发送一条短信及一封邮件，各调用一次公共能力。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 缺少任一联系方式跳过对应渠道

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestSkipsMissingChannelContact
- Assertion scope: 输入为管理员仅有手机号或仅有邮箱；断言现有联系方式对应渠道发送一次汇总，缺失渠道发送次数为零。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 两渠道均无联系方式

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::digestNoContactsCallsNoSender
- Assertion scope: 输入为管理员的手机号和邮箱均为空或空白；断言两渠道发送次数均为零。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。

#### Scenario: 单渠道失败仍继续其他渠道与收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/EmployeeContractTest/EmployeeContractReminderBatchTest.java::failedDigestChannelDoesNotBlockRemainingTargets
- Assertion scope: 输入为一个渠道返回FAILED或抛出发送异常；断言记录失败并继续另一渠道和后续目标，保持认证结果及合同事实。
- Coverage note: 扩展现有测试文件；计划方法和断言待实施核对。
