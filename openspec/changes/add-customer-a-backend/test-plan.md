# Test Plan

本计划为实施待办；每个定位为拟新增或扩展的具体测试，未执行前不勾选。Assertion scope 列明输入与可观察结果；实施时逐个核对真实测试正文后才能确认映射。

## backend--customer

### Requirement: 客户基础字段与类型

#### Scenario: 客户类型往返
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::客户类型往返
- Assertion scope: 输入：创始人创建企业和普通客户后读取。断言：类型、名称和合法可选字段准确返回；不出现客户表会员 id 或资格缓存。

#### Scenario: 字段边界与整单拒绝
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::字段边界与整单拒绝
- Assertion scope: 输入：名称输入 128 和 129 码点，或类型为空和非法枚举，并同时修改电话。断言：128 合法值接受；非法输入返回 VALIDATION_FAILED 并定位字段，其它字段不写入。

### Requirement: 客户范围与字段裁剪

#### Scenario: 创始人全量且普通关联只读
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::创始人全量且普通关联只读
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::创始人全量且普通关联只读的HTTP状态与键裁剪
- Assertion scope: 输入：创始人无关联而管理员仅关联一个客户，二者列举并尝试修改。断言：创始人全量读写；管理员仅看本人关联客户，所有客户写请求为 FORBIDDEN。
- Coverage note: MySQL定位验证真实持久化/授权集合，HTTP定位在同一输入上验证状态码及隐藏JSON键不存在；两者共同覆盖本场景。

#### Scenario: 逐组字段不泄露
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::逐组字段不泄露
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::逐组字段不泄露的HTTP状态与键裁剪
- Assertion scope: 输入：普通人员只有联系方式和合同信息为 true。断言：仅联系人/联系电话及客户会员合同编号/签订日期可见；地址、备注、会员名称/权益/资格日期及其隐藏数据均不序列化。
- Coverage note: MySQL定位验证真实持久化/授权集合，HTTP定位在同一输入上验证状态码及隐藏JSON键不存在；两者共同覆盖本场景。

#### Scenario: 撤销后分页与详情一致
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::撤销后分页与详情一致
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerHttpTest.java::撤销后分页与详情一致的HTTP状态与键裁剪
- Assertion scope: 输入：创始人撤销关联后原用户搜索、翻页及使用旧详情地址。断言：列表和 total 排除该客户，单项读取拒绝；原缓存响应不能恢复授权。
- Coverage note: MySQL定位验证真实持久化/授权集合，HTTP定位在同一输入上验证状态码及隐藏JSON键不存在；两者共同覆盖本场景。

## backend--customer-membership

### Requirement: 客户会员记录独立保存

#### Scenario: 多次签约与日期事实
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::多次签约与日期事实
- Assertion scope: 输入：创始人为同一客户建立两条不同会员合同后读取。断言：两条记录分别保留引用、编号与 DATE，不覆盖历史，也不写客户表当前会员。

#### Scenario: 两个授权维度独立
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::两个授权维度独立
- Assertion scope: 输入：分别以仅合同 bool 和仅权益 bool 的人员读取同一客户。断言：前者只得关系标识、合同编号和签订日期；后者只得会员名称、权益内容与资格起止，不互相泄露。

#### Scenario: 非法引用日期和编号不写入
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::非法引用日期和编号不写入
- Assertion scope: 输入：提交不存在的客户或会员、结束早于开始或 65 码点编号。断言：返回稳定的引用或字段错误，整单不新增记录。

### Requirement: 会员读取投影与历史稳定分页

#### Scenario: 投影跨页和维护隔离
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipMysqlTest.java::投影跨页和维护隔离
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerMembershipTest/CustomerMembershipHttpTest.java::三种投影第二页权限与JSON裁剪
- Assertion scope: 输入：客户有超过20条签约记录，创始人读management、仅权益bool员工读benefits、仅合同bool员工读contracts的第二页，并分别访问无权投影及写入。断言：三种投影均按startsOn DESC,id DESC得到正确第二页及total；各只读组仅含授权字段，普通人无权的投影及全部写入拒绝；客户详情各可见组首批至多20条并带分页元信息，无权组及其total键完全不存在。
- Coverage note: MySQL定位验证真实持久化/授权集合，HTTP定位在同一输入上验证状态码及隐藏JSON键不存在；两者共同覆盖本场景。

## backend--customer-task

### Requirement: 绑定解绑直接生效且双重核验

#### Scenario: 负责人绑定后不重审
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::负责人绑定后不重审
- Assertion scope: 输入：有客户关联的任务当前负责人绑定再解绑客户。断言：关系立即变化，任务状态、审核验收轮次、负责人及版本数保持不变。

#### Scenario: 审核人和缺关联的创始人被拒
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::审核人和缺关联的创始人被拒
- Assertion scope: 输入：任务审核人没有 task edit，或创始人有 task edit 但无该客户关联。断言：两者均不能绑定或解绑；创始人的客户 mng 不绕过本条关系前提。

#### Scenario: 重复调用与只读任务
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::重复调用与只读任务
- Assertion scope: 输入：重复绑定解绑，或对已完成、待验收不可编辑及归档任务操作。断言：重复合法操作只保留一条逻辑关系；只读任务拒绝且不走管理员归档 getter。

### Requirement: 任务客户查看不扩大资格

#### Scenario: 审核人看任务不看客户
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::审核人看任务不看客户
- Assertion scope: 输入：当前审核人可看任务但没有客户用户关系。断言：任务仍可读取与按资格审核；客户集合不含该客户及名称、数量提示。

#### Scenario: 任务与客户双侧失权
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::任务与客户双侧失权
- Assertion scope: 输入：分别撤销 task view 或客户用户关系后请求任务客户列表。断言：前者整项拒绝，后者成功返回过滤集合；不补关系、不改审核事实。

#### Scenario: 绑定与撤销并发
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::绑定与撤销并发
- Assertion scope: 输入：负责人绑定客户与创始人撤销该客户授权并发提交。断言：按锁后事实串行决定；不能在撤销已先提交后继续用旧授权成功绑定。

### Requirement: 关系候选与分页排序明确

#### Scenario: 解绑后重绑保留唯一行
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::解绑后重绑保留唯一行
- Assertion scope: 输入：合法操作者绑定、解绑再绑定同一客户任务，并并发重放最后绑定。断言：复用原关系主键、仅实际重绑更新绑定事实与清失效时间；不重复记录、不改任务版本和审核事实。

#### Scenario: 分页补序与候选输入边界
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTaskTest/CustomerTaskMysqlTest.java::分页补序与候选输入边界
- Assertion scope: 输入：同名客户与相同展示名用户跨页，候选keyword为128与129码点。断言：分页按规定id补序且total一致；128可查询，129字段错误不执行候选查询。

## backend--customer-user

### Requirement: 显式授权与五项查看范围

#### Scenario: 默认只见基本信息
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 输入：创始人新增一条未选择可选范围的授权。断言：目标用户只能看到客户 id、名称、类型，五项均 false，不能编辑客户。

#### Scenario: 撤销重授和组织变化
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::撤销重授和组织变化
- Assertion scope: 输入：撤销后发生调动复职，再由创始人明确重授。断言：调动复职不补建或恢复授权；明确重授使用同一客户用户关系并按本次 bool 生效。

#### Scenario: 普通人与管理员不能授权
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 输入：管理员或关联员工修改 bool 或为别人建立关系。断言：均按矩阵拒绝，不产生授权、恢复或代授权副作用。

## backend--membership

### Requirement: 会员定义由创始人维护

#### Scenario: 会员定义与客户投影分离
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义与客户投影分离
- Assertion scope: 输入：创始人新增定义，普通关联用户有权益 bool 而直接请求会员目录。断言：创始人可维护；普通人员只能在获授权客户上下文读取对应权益，目录请求拒绝。

#### Scenario: 会员定义长度边界
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/MembershipTest/MembershipMysqlTest.java::会员定义长度边界
- Assertion scope: 输入：名称为 64 与 65 码点，权益为 4000 与 4001 码点。断言：各上限值接受，超限返回字段校验错误且无部分写入。

## backend--role-permission

### Requirement: 资源后缀覆盖八类资源

#### Scenario: 后缀取值
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::后缀取值
- Assertion scope: 输入：解析任一权限实体。断言：其后缀属于既有八类或本规格新增矩阵明确登记的业务资源；`audt` 只用于操作审计查看。

#### Scenario: 既有后缀含义不变
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::既有后缀含义不变
- Assertion scope: 输入：解析 `hie:edit:task`、`slf:edit:jrnl` 或任一既有权限实体。断言：仍分别表示任务增改、本人日志增改等原语义，不因新增 `audt` 改变。

#### Scenario: 审计后缀可解析
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::审计后缀可解析
- Assertion scope: 输入：解析 `mng:view:audt`。断言：得到完全放行、查看、操作审计三段语义，并仅用于只读审计读取。

### Requirement: 客户与会员权限矩阵增量

#### Scenario: 五职位矩阵与组织层级隔离
- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerTest/CustomerPermissionMysqlTest.java::五职位矩阵与组织层级隔离
- Assertion scope: 输入：逐职位核验客户及会员四种操作，并给关联人的上级访问同一客户。断言：结果严格符合新增矩阵；上级、管理员和审核身份不继承客户关联，未认证仍拒绝。
