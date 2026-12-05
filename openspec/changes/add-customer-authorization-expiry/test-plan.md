# Test Plan

<!-- 场景映射；本次语义修订后的测试需由实现分支更新，未沿用旧状态合同的完成勾选。 -->

## backend--customer-user

### Requirement: 显式授权与四项查看范围

#### Scenario: 默认只见基本信息

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::默认只见基本信息
- Assertion scope: 四项false、有效授权仅可见客户基本信息且不能编辑。

#### Scenario: 撤销重授和组织变化

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::收回后重新创建不复用旧行
- Assertion scope: 人工收回行不存在，调动复职不补建，再次POST生成新id。

#### Scenario: 普通人与管理员不能授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserMysqlTest.java::普通人与管理员不能授权
- Assertion scope: 管理员/员工不能创建、编辑、收回或修改收回时刻。

#### Scenario: 受控名单姓名与访问边界

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserQueryCountTest.java::有效名单批量姓名与访问边界
- Assertion scope: 只含有效行、姓名一次join，停用姓名保留、缺失为空；非创始人403。

#### Scenario: 收回时间边界与即时失权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::收回时间边界与即时失权
- Assertion scope: 创建前拒绝，前1ms有效、等于及之后失权，读取无写入。

#### Scenario: 收回时间为空长期有效与显式清空

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserWriteSerializationTest.java::缺键显式NULL与非空
- Assertion scope: 创建省略/NULL长期，PUT三态；到期/缺失404，前后端真实请求体一致。

#### Scenario: 人工收回立即删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::人工收回立即删除且重复幂等
- Assertion scope: 组合关系删除，不改其它实体，成功审计随事务，重复不记成功。

### Requirement: 自动到期清理的窄删除

#### Scenario: 到期行后台删除

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::到期清理仅删除授权行
- Assertion scope: 只删到期授权，尚未清理已无权限、不展示。

#### Scenario: 延期与删除并发

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::延期删除与再次创建并发
- Assertion scope: 锁后复核，迟到PUT404，旧清理不删新建id。

#### Scenario: 有界批次、游标推进与失败隔离

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserExpiryCleanupMysqlTest.java::游标推进与失败隔离
- Assertion scope: 首批全失败仍推进，逐行新事务，下一轮绕回重试，有界。

### Requirement: 创建、编辑与收回分离

#### Scenario: 创建重复与更新缺失

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::创建重复与更新缺失
- Assertion scope: 有效重复409，缺失/到期PUT404，不插入恢复。

#### Scenario: 到期未清理也能再次授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::到期旧行清除与新建同事务
- Assertion scope: 旧行删除新建原子事务，有效新id唯一，失败回滚。

#### Scenario: 迟到更新不重建

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtConcurrencyMysqlTest.java::迟到更新不重建
- Assertion scope: 人工/自动删除后旧PUT404，无重建或成功审计。

### Requirement: 共用有效授权谓词

#### Scenario: 客户目录与详情即时收束

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::客户目录与详情即时收束
- Assertion scope: 人工/到期后列表、搜索、详情、total即时失权，不等待清理。

#### Scenario: 任务候选、绑定与创建任务

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::任务候选绑定与创建即时失权
- Assertion scope: 收回后候选排除、绑定拒绝、创建整单回滚。

#### Scenario: 会员读取与过期授权

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/CustomerUserTest/CustomerUserRevokeAtMysqlTest.java::会员读取与过期授权
- Assertion scope: 收回后会员读取403，不泄漏名称权益total。

## standard--backend-data-model-common

### Requirement: 实体与关系只做逻辑删除并保留历史

#### Scenario: 删除即标记

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 按该实体的业务合同处理：任务进入已完成且保留负责人、关联和个人顺序，不设置独立删除标记；其他允许停用的实体才置失效，记录仍在存储中；部门归档不删除任务或业务历史，只清空本部门任务的 `task_user.display_order`

#### Scenario: 数据访问层仅保留窄删除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 不存在针对业务实体表或 `task_user` 的通用物理删除方法；显式移除也只置失效；客户当前会员关系只按客户+会员组合物理删除；customer_user 只提供按客户+用户组合的人工收回窄删除及带 `revoke_at IS NOT NULL AND revoke_at <= now` 条件的到期删除，不提供其它通用或批量删除

#### Scenario: 显式手动关系行物理移除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 关系行被置失效并保留，用户与任务实体保留；不存在业务实体物理移除路径

#### Scenario: 客户当前会员关系物理删除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 该 `customer_membership` 行按唯一组合物理删除，不写停用标记、合同或历史；同一客户的其他会员关系、客户与会员定义不变

#### Scenario: 自动失效不是物理删除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 任务关联、通知收件关系与历史行按各自合同保留；任务负责人顺延也不新增/删除普通任务关联；部门归档仅清空本部门任务的 `display_order`，保留关系行/`disabled`；客户授权收回按独立的物理删除例外执行

#### Scenario: 客户授权自动到期物理删除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 自动到期清理按行物理删除该 customer_user；不删除客户、任务关联、通知或其它实体

#### Scenario: 客户授权人工收回物理删除

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 该customer_user关系物理不存在，不保留disabled_at；重复操作幂等，客户与其它关系不变；查询不写库，不触发物理清理

#### Scenario: 旧归属表退役是模型退役例外

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 两张旧表允许被 `DROP`，其历史只保留在 `business_audit_log`；业务实体、任务关联、通知与任务版本不被物理删除

#### Scenario: 评论无逻辑删除回退

- Test/check:
  - [ ] 代码走审：CustomerUserRepository 的组合收回和到期条件窄删除；其它实体与旧主规格既有用例保持
- Assertion scope: 不提供删除、停用或恢复方法，公共逻辑删除约定不为禁删评论新增能力；旧 disabled 仅作不可写历史数据过滤标记

## frontend--field-customer-detail

### Requirement: 授权维护显示收回时刻并只展示有效关系

#### Scenario: picker 分钟向上取整与立即收回

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::picker 分钟向上取整与立即收回
- Assertion scope: 最早分别为10:23、10:24，仅早于下界的时分不可选，同日更晚仍可选；合法过去时刻提示立即收回；提交精确值不早于created_at

#### Scenario: 已有收回时刻完整编辑与取消

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::已有收回时刻完整编辑与取消
- Assertion scope: 日历和滚轮均初始化为现有值；只改小时不改日期和分钟；确认后整体写回，取消/遮罩/返回保持原草稿

#### Scenario: 清空收回时刻长期有效

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::清空收回时刻长期有效
- Assertion scope: 发送显式revokeAt=null，列表显示长期有效；已收回或到期关系不能被旧编辑清空恢复，404后提示重新添加并刷新

#### Scenario: 创建、更新与冲突分流

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::创建、更新与冲突分流
- Assertion scope: 新增走POST、已有行走PUT；409提示已有授权并刷新，404提示授权已收回请重新添加并关闭失效编辑，400显示收回时间错误并保留草稿

#### Scenario: 人工与定时收回后名单消失

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::人工与定时收回后名单消失
- Assertion scope: 相应人员不再展示，不存在历史分组或重授；再次添加走新建，后台尚未清理的到期行也不阻挡新建

#### Scenario: 到期刷新与当前用户失权

- Test/check:
  - [ ] pandora_actions/test/field/customers/customer_user_access_test.dart::到期刷新与当前用户失权
- Assertion scope: 立即按当前有效集合更新；本人失权时清草稿并关闭可操作内容，不保留旧权限
