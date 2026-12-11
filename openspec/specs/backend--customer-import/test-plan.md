# backend--customer-import Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 创始人只读导入预览

#### Scenario: 创始人预览创建、更新、跳过和歧义

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 新名称 CREATE、唯一较新 UPDATE、唯一较旧 SKIP、多个同名 CONFLICT；逐行目标/既有类型/备注/既有键/错误和摘要正确；数据库、授权、对接、任务不变。

#### Scenario: 非创始人预览拒绝

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非创始人预览与提交403`
- Assertion scope: 管理员/员工/仅客户查看者 preview/submit 均 403，不返回匹配、数量或草稿内容，无写入。

### Requirement: 导入全有或全无

#### Scenario: 创建、更新和跳过一次提交

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
- Assertion scope: 同一事务创建新客户、整行更新较新客户、跳过较旧客户；created/updated/skipped 计数与真实库一致；skippedRows 的原 Excel 行号、客户名称、跳过原因与实际跳过逐行对应，无漏项或混入更新行；更新后 sourceOrderAt 为新行 UTC 毫秒，跳过不改写。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
- Assertion scope: 字段非法、同名歧义、同键冲突、预览目标变化或 DB 失败时返回定位错误；所有创建/更新回滚，跳过无残留。

### Requirement: 同名判新与整行更新

#### Scenario: 到期日优先于下单时间

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
- Assertion scope: 较晚到期日胜过较新 sourceOrderAt；到期日相同才比 sourceOrderAt；更新使用胜出整行字段，不拼接不同行。
- Coverage note: 已实现；覆盖库内既有客户的日期/时间优先级，文件内同名选新由前端测试覆盖。

#### Scenario: 空到期日与同键冲突

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::空日期排序与同键冲突`
- Assertion scope: null 到期日排在有效日期前；同日期下 null sourceOrderAt 排在有效时间前；同键同内容跳过；同键不同内容返回逐行冲突且不写入；已过期日期仍可读无自动副作用。

### Requirement: 客户名称与字段写入边界

#### Scenario: 新客户默认与既有资料保留

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 新客户正常服务端 ID、普通类型、备注/联系方式/地址为空；既有客户未在草稿修改的类型/备注及联系方式/电话/地址/备注保留；无关源列不导致行拒绝。
- Coverage note: 已实现；不按序号、ID 或外键绑定。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
- Assertion scope: trim 后大小写/重音不同按不同客户；多个完全同名客户返回逐行歧义，不选择、不合并、不改 ID；无客户名称唯一约束。
- Coverage note: 已实现；用真实 MySQL BINARY/TRIM 查询。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [x] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
- Assertion scope: 较新同名行未提交类型/备注时保留旧值；主动提交企业类型和新备注时写入新值；notes=null 清空；每种情况 contactName/contactPhone/address 不变；同键比较使用省略字段回填后的实际内容，主动编辑导致实际内容不同时仍判冲突。
- Coverage note: 已实现，覆盖真正提交后的库值，不只检查草稿。
