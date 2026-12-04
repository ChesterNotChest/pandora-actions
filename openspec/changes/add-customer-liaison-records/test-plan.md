# Test Plan

## backend--customer-liaison

### Requirement: 对接记录读取沿用客户详情授权

#### Scenario: 创始人与普通关联读取

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::创始人与普通关联读取
- Assertion scope: `mng` 创始人无个人关联也可读任意存在客户；普通人员只读本人有效 `customer_user` 客户的记录；不因组织层级、任务审核或客户管理范围扩大；响应带 `customerId`。

#### Scenario: 授权撤销或到期即时拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::授权撤销或到期即时拒绝
- Assertion scope: 人工撤销 `disabled_at` 或到达 `revoke_at` 后，普通人员读取对接记录按客户详情失权语义拒绝；不返回 items/total/客户摘要；清理未运行也相同。

#### Scenario: 越权与不存在不泄露

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::越权与不存在不泄露
- Assertion scope: 无关联员工在客户存在性检查前被拒；创始人请求不存在客户得到不存在错误；两者均不泄露客户存在性、名称或其它客户记录。

### Requirement: 对接记录最小字段与稳定排序

#### Scenario: 最小字段往返

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::最小字段往返
- Assertion scope: 写入并读取一条记录，只返回 id/customerId/liaisonAt/content；不存在作者、附件、历史、通知、createdAt/updatedAt/deletedAt 字段或列；liaisonAt 为 UTC `Z` 毫秒。

#### Scenario: 同毫秒排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::同毫秒排序
- Assertion scope: 同一客户多条相同 liaisonAt 按 id DESC 返回；两页之间不重复、不跳过；不同客户记录不混入。

#### Scenario: 正文完整返回

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::正文完整返回
- Assertion scope: 接近 4000 码点、含内部换行的正文原样返回，不截断、不转 HTML；空串或超过 4000 码点不能落库。

### Requirement: 客户对接记录只读分页

#### Scenario: 分页与排序

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::分页与排序
  - [ ] pandora_actions/test/api_field/customer_api_repository_test.dart::liaison 路径与 customerId 映射
- Assertion scope: GET `/api/customers/{id}/liaisons` 返回 items/page/size/total/last；默认 20、最大 100；第 0/1 页按 liaisonAt DESC、id DESC 连续，total 正确；APP 仓储调用该路径并把每项 `customerId` 写入模型。

#### Scenario: 空集合与末页

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonHttpTest.java::空集合与末页
- Assertion scope: 无记录时 items 为空数组；page*size>=total 时返回空页；page/size 回显实际值，last 正确；不跨客户返回。

#### Scenario: 只读查询

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerLiaisonTest/CustomerLiaisonMysqlTest.java::只读查询
- Assertion scope: 成功、空集合和失败重试均不新增/修改/删除 liaison、customer_user、customer 行；不补建授权关系；失败后重试仍只读。

## frontend--field-customer-detail

### Requirement: 客户详情底部对接记录列表

#### Scenario: 列表折叠与行内展开

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_liaison_test.dart::列表折叠与行内展开
- Assertion scope: 客户详情底部显示“对接记录”；每项模型含 `customerId`；默认折叠正文；点击某行在原位置展开完整正文，再点收起；其它行状态不变；无弹窗/跳转/维护动作。

#### Scenario: 分页、空态与失败

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_liaison_test.dart::分页、空态与失败
- Assertion scope: 超过 20 条后“加载更多”追加下一页且 total 正确；空列表显示“暂无对接记录”；失败显示重试并保留已加载内容和当前客户。

#### Scenario: 切换客户与失权隔离

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_liaison_test.dart::切换客户与失权隔离
- Assertion scope: 请求在途时切换客户，旧响应不追加到新客户；失权关闭可操作内容并按既有详情失权处理，不显示旧客户记录。

#### Scenario: 正文完整展示

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_liaison_test.dart::正文完整展示
- Assertion scope: 含多行或接近上限的正文在展开态完整可滚动阅读，不截断、不按 HTML 渲染；折叠态只做视觉摘要。
