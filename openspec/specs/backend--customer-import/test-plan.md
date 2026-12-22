# backend--customer-import Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 导入全有或全无

#### Scenario: 创建、更新和跳过一次提交

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
- Assertion scope: 同一事务创建、更新、跳过各一行，计数与库中资料一致。OLDER 行号和名称对应，金额及源时间未改变，重复提交两行均为 UNCHANGED。

#### Scenario: 任一失败整单回滚

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::任一行失败整单回滚`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::数据库写入失败回滚已落库的新建和更新`
- Assertion scope: 验证字段非法、同名歧义、同键冲突与目标变化均无部分写入，HTTP 过期提交返回 409 并定位源行。事务内确认新建和更新已写入后触发真实主键冲突，验证两笔写入均回滚且仅留失败审计。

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
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 新客户以正常服务端 ID 创建，类型个人（PERSONAL）、备注/联系方式/地址为空；既有客户未编辑时联系方式、电话、地址、备注、类型保留。

#### Scenario: 同名歧义与精确比较

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
- Assertion scope: 去除首尾空白后多个同名客户返回 CONFLICT。大小写或重音不同的名称仍可创建。

#### Scenario: 既有类型与备注主动编辑

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::新客户默认与既有联系方式保留`
- Assertion scope: 未编辑时保留原类型、备注、联系信息和地址。主动改为企业并提交 notes=null 后读回企业类型和空备注，较旧行仍跳过。
- Coverage note: 联系方式保留由未编辑类型和备注的路径覆盖，主动编辑路径未再次检查联系方式。

### Requirement: 管理员只读导入预览

#### Scenario: 管理员预览创建、更新、跳过和歧义

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::创建更新跳过摘要`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::同名歧义与二进制精确比较`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::existingTypeAndNotesApplyOnlyWhenEdited`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportMysqlTest.java::到期日优先且整行更新`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
- Assertion scope: MySQL 用例断言 CREATE/UPDATE 状态、提交前不创建客户、无 CUSTOMER_IMPORT 成功审计、重复同名返回 CONFLICT；`到期日优先且整行更新` 断言较早到期日的行返回 SKIP、同日期更晚 sourceOrderAt 的行返回 UPDATE；HTTP 用例断言管理员 preview/commit 成功和重复提交 `IMPORT_PREVIEW_STALE`。
- Coverage note: 创始人仅通过普通客户接口创建测试资料和读回结果。预览与提交由管理员执行。

#### Scenario: 预览结果不扩大客户读取权限

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::预览只返回导入白名单字段且不扩大读取`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::fivePositionMatrixAndOrganizationIsolation`
- Assertion scope: HTTP 用例让管理员 preview 命中唯一既有客户，逐项断言 `rows[]` 仅 `row/status/matchedCustomerId/existing/errors`，`existing` 仅 `customerType/notes/membershipExpiresOn/sourceOrderAt/updatedAt`，顶层仅 `rows`/`summary`；断言响应不含完整客户、名称集合、联系人/电话/地址、授权/created 或可分页结果。再用同一管理员调用客户列表/详情，断言仍按 `cust` 的 `slf` 只返回本人关联客户，而非导入命中客户；不用 preview 替代列表/详情/搜索。矩阵用例继续断言 founder=mng、admin=slf/stp，读矩阵未因导入改变。

#### Scenario: 非管理员预览拒绝

- Test/check:
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::非管理员预览与提交403`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerImportTest/CustomerImportHttpTest.java::管理员预览与提交通过`
  - [X] `pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::fivePositionMatrixAndOrganizationIsolation`
- Assertion scope: 创始人、部门老总、团队长、员工和仅获客户查看授权者预览和提交均返回 403，不返回匹配或草稿数据，客户、授权、对接和任务数量不变。管理员导入成功，普通客户权限矩阵不变。
