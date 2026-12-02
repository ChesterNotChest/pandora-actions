# backend--customer-task Test Plan

Spec: [spec.md](spec.md)

## Current Mapping

### Requirement: 绑定解绑直接生效且双重核验

#### Scenario: 负责人绑定后不重审

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::负责人绑定后不重审
- Assertion scope: 输入：有客户关联的任务当前负责人绑定再解绑客户。断言：关系立即变化，任务状态、审核验收轮次、负责人及版本数保持不变。

#### Scenario: 审核人和缺关联的创始人被拒

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::审核人和缺关联的创始人被拒
- Assertion scope: 输入：任务审核人没有 task edit，或创始人有 task edit 但无该客户关联。断言：两者均不能绑定或解绑；创始人的客户 mng 不绕过本条关系前提。

#### Scenario: 重复调用与只读任务

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::重复调用与只读任务
- Assertion scope: 输入：重复绑定解绑，或对已完成、待验收不可编辑及归档任务操作。断言：重复合法操作只保留一条逻辑关系；只读任务拒绝且不走管理员归档 getter。

### Requirement: 任务客户查看不扩大资格

#### Scenario: 审核人看任务不看客户

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::审核人看任务不看客户
- Assertion scope: 输入：当前审核人可看任务但没有客户用户关系。断言：任务仍可读取与按资格审核；客户集合不含该客户及名称、数量提示。

#### Scenario: 任务与客户双侧失权

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::任务与客户双侧失权
- Assertion scope: 输入：分别撤销 task view 或客户用户关系后请求任务客户列表。断言：前者整项拒绝，后者成功返回过滤集合；不补关系、不改审核事实。

#### Scenario: 绑定与撤销并发

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::绑定与撤销并发
- Assertion scope: 输入：负责人绑定客户与创始人撤销该客户授权并发提交。断言：按锁后事实串行决定；不能在撤销已先提交后继续用旧授权成功绑定。

### Requirement: 关系候选与分页排序明确

#### Scenario: 解绑后重绑保留唯一行

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::解绑后重绑保留唯一行
- Assertion scope: 输入：合法操作者绑定、解绑再绑定同一客户任务，并并发重放最后绑定。断言：复用原关系主键、仅实际重绑更新绑定事实与清失效时间；不重复记录、不改任务版本和审核事实。

#### Scenario: 分页补序与候选输入边界

- Test/check:
  - [X] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::分页补序与候选输入边界
- Assertion scope: 输入：同名客户与相同展示名用户跨页，候选 keyword 为 128 与 129 码点。断言：分页按规定 id 补序且 total 一致；128 可查询，129 字段错误不执行候选查询。
