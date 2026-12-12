# backend--customer-liaison Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 可查看客户的人员新增对接记录

#### Scenario: 有效关联人员新增并读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes
- Assertion scope: 创始人与有效关联员工可新增，返回六字段；正文 trim 后完整保存，作者取认证身份，成功审计只有一条。

#### Scenario: 失权拒绝与认证作者

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
- Assertion scope: 无授权及撤销后提交被拒绝；客户端作者或记录标识无法覆盖认证作者和服务端标识。

#### Scenario: 正文与时间校验

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::createLiaisonContract
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::createPersistsAndEchoes
- Assertion scope: 空白、超长、缺失时刻及亚毫秒输入拒绝；合法多行及 Unicode 码点边界完整落库。

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
- Assertion scope: `mng` 创始人无个人关联也可读任意存在客户；普通人员只读本人有效 `customer_user` 客户的记录；不因组织层级、任务审核、客户管理范围或作者身份扩大；响应带 `customerId`、`authorUserId`、`authorName`，且每项作者与记录正确对应。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::授权撤销或到期即时拒绝
- Assertion scope: 人工撤销 `disabled_at` 或到达 `revoke_at` 后，普通人员读取对接记录按客户详情失权语义拒绝；不返回 items/total/客户摘要；清理未运行也相同。
- Coverage note: 当前 `customer_user` 还没有 `revoke_at`，实际断言只覆盖人工撤销（`disabled_at`）；到期后联验待 `add-customer-authorization-expiry` 落地，联验前保持本行未勾选，不削弱本场景原 THEN 的到期分支。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::越权与不存在不泄露
- Assertion scope: 无关联员工在客户存在性检查前被拒；创始人请求不存在客户得到不存在错误；两者均不泄露客户存在性、名称或其它客户记录。

#### Scenario: 作者身份不授予额外权限

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
- Assertion scope: 某在职人员是记录作者但没有该客户有效 `customer_user` 关系且不是 `mng` 时，读取仍为 403；作者身份不参与授权，不返回 items/total/客户摘要；作者有客户关系时只按该关系范围读取。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
- Assertion scope: 写入并读取一条记录，只返回 id/customerId/authorUserId/authorName/liaisonAt/content；`authorName` 等于当前 `app_user.real_name`；数据库列含 `author_user_id` 但没有作者姓名快照列；不存在附件、历史、通知、createdAt/updatedAt/deletedAt 字段或列；liaisonAt 为 UTC `Z` 毫秒。

#### Scenario: 作者投影与历史可见性

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
- Assertion scope: 同页多条记录分别由不同作者书写时，每项 `authorUserId`/`authorName` 正确对应；作者 `status=DISABLED`（离职/停用）仍返回姓名且历史记录不被过滤；写入后修改 `app_user.real_name`，列表按当前姓名投影而非快照；`real_name` 空白时回退为 `authorUserId` 十进制字符串；不逐条查询用户。

#### Scenario: 同毫秒排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::同毫秒排序
- Assertion scope: 同一客户多条相同 liaisonAt 按 id DESC 返回；两页之间不重复、不跳过；不同客户记录不混入。

#### Scenario: 正文完整返回

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::正文完整返回
- Assertion scope: 接近 4000 码点、含内部换行的正文原样返回，不截断、不转 HTML；空串或超过 4000 码点不能落库。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::分页与排序
  - [X] pandora_actions/test/api_field/customer_api_repository_test.dart::liaison 路径与 customerId 映射
- Assertion scope: GET `/api/customers/{id}/liaisons` 返回 items/page/size/total/last；默认 20、最大 100；第 0/1 页按 liaisonAt DESC、id DESC 连续，total 正确；每项携带作者字段；APP 仓储调用该路径并把每项 `customerId`、`authorUserId`、`authorName` 写入模型。

#### Scenario: 空集合与末页

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::空集合与末页
- Assertion scope: 无记录时 items 为空数组；page*size>=total 时返回空页；page/size 回显实际值，last 正确；不跨客户返回。

#### Scenario: 只读查询

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::只读查询
- Assertion scope: 成功、空集合和失败重试均不新增/修改/删除 liaison、customer_user、customer 行；不补建授权关系；失败后重试仍只读。
