# Test Plan

## backend--task

### Requirement: 任务审核人按当前任务负责人与组织事实解析

#### Scenario: 部门老总与团队长创建任务需要审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::部门老总与团队长创建任务需要审核
- Assertion scope: 任务进入待审核，不因职位较高而免审
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 顶级职位创建任务免审

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/TaskTest/TaskServiceTest.java::topLevelCreatesInProgress
  - [x] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 任务进入进行中，不创建待处理的审核申请；管理员创建不依赖是否存在创始人
- Coverage note: 已验证管理员和创始人创建直接进行中，以及有创始人时管理员创建不发起审核。无创始人的独立用例待补。

#### Scenario: 无实际上级账号不影响判定

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::无实际上级账号不影响判定
- Assertion scope: 仍按结构树负责人与创始人兜底解析，不因账号集合改变；不生成“缺少审核人”提示
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 审核范围不可配置

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::审核范围不可配置
- Assertion scope: 验证普通角色提交仍按当前审核人进入待审核。
- Coverage note: 部署配置和运行期覆盖入口的缺失由实现后人工审查配置绑定与任务路由；业务测试只验证现有角色路径。

#### Scenario: 当前负责人是普通团队成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::当前负责人是普通团队成员
- Assertion scope: Z 团队负责人是唯一审核人；Z 空缺或离职时依次回退部门负责人、创始人，不选择同部门其他团队负责人
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 当前负责人是部门直属成员

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::当前负责人是部门直属成员
- Assertion scope: 部门有效负责人是唯一审核人；部门负责人空缺或离职时由创始人审核，不虚构团队负责人
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 当前负责人是部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::当前负责人是部门负责人
- Assertion scope: 不选择本人作为上级，由创始人审核
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 当前负责人是创始人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::当前负责人是创始人
- Assertion scope: 创始人兜底为本人，允许按实际操作者自审；管理员负责人仍由创始人审核
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 同部门换团队后审核人变化但负责人不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::同部门换团队后审核人变化但负责人不变
- Assertion scope: 任务负责人不替换，审核人按 Z 团队负责人、部门负责人、创始人顺序重新解析
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 离职顺延后创始人审核部门负责人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::离职顺延后创始人审核部门负责人
- Assertion scope: 该部门负责人之上没有更近负责人，由创始人审核；不由原团队负责人或旧创建人审核
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 旧审核人不能继续审核

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/TaskTest/AdminTaskCreationMysqlTest.java::旧审核人不能继续审核
- Assertion scope: 服务端按操作时当前审核人拒绝，任务状态与处理结果不变；旧通知或详情投影不放行
- Coverage note: 计划定位，待实现或核对对应断言。

## backend--notification

### Requirement: 请求按处理权限投递而结果按任务相关性投递

#### Scenario: 部门老总与团队长共同收到请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::部门老总与团队长共同收到请求
- Assertion scope: 只有团队长（当前唯一审核人）建立请求收件关系；部门老总、同部门其他负责人、历史创建人及仅有查看权的关联人不因可见或更高层级收到请求
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 结果接收者去重

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::结果接收者去重
- Assertion scope: 当前负责人仅有一条结果收件关系，仍可见的有效关联人可请求读取；失去查看权者不建立本次新增关系，其既有历史行保留但不提供列表条目、详情或未读资格
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 没有合法处理人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::没有合法处理人
- Assertion scope: 按当前任务负责人/创始人兜底继续解析，不自动通过、不新建审核轮次，也不为无权人员制造通知
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 创始人经部门锚点收到管理员任务的审核请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::创始人经部门锚点收到管理员任务的审核请求
- Assertion scope: 即使创始人能查看任务，也不为该次创建建立待处理的审核请求或请求收件关系
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 负责人顺延后请求改投新审核人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::负责人顺延后请求改投新审核人
- Assertion scope: 现有开放请求的当前收件资格切换到新审核人，旧审核人移出当前集合；不新增审核轮次、不自动处理、不改任务状态
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 历史创建人不是结果收件人

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::历史创建人不是结果收件人
- Assertion scope: 结果通知不投给该历史创建人；只有其按当前查看锚点重新成为有效关系时才可能因当前身份获得资格
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 自审结果包含本人且不生成请求

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::自审结果包含本人且不生成请求
- Assertion scope: 不生成待处理审核/验收请求；审核/验收结果集合仍包含当前负责人本人（即使其是实际操作者）和有效关联人，去重后各一条
- Coverage note: 计划定位，待实现或核对对应断言。

### Requirement: 自审通过产生即时审核通过结果

#### Scenario: 免审创建即时通过

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/integration/TaskPersonnelBusinessPathsMysqlTest.java::administratorCreatesWithoutReviewButEditRequiresFounder
- Assertion scope: 任务进入进行中，当前负责人与有效关联人中仍在职且可查看者各收到一条审核通过通知；不产生审核申请
- Coverage note: 已验证持久化一条审核通过事件及无审核申请。收件人权限组合待逐项核对。

#### Scenario: 免审实际编辑即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::免审实际编辑即时通过
- Assertion scope: 每次实际业务变更产生一条审核通过结果，按变更后当前负责人与有效关联人投递；不产生内容更新或审核申请事件
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 无变化保存不通知

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::无变化保存不通知
- Assertion scope: 不新增审核通过、审核申请或内容更新通知
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 免审重新提交隔离旧轮次

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::免审重新提交隔离旧轮次
- Assertion scope: 任务进入进行中并仅产生一次新的通过结果，旧请求不能再次处理，不制造等待人工处理的新请求
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 即时通过通知失败回滚

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::即时通过通知失败回滚
- Assertion scope: 创建、实际编辑或重新提交连同通知整体回滚，不保留已变更业务或半条结果
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 最高层本人验收即时完成

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::最高层本人验收即时完成
- Assertion scope: 同事务生成一条 `TASK_CLOSED` 自动结果，向当前负责人与有效关联人中可查看者投递，不生成 `TASK_CLOSE_REQUESTED`；旧开放请求失效，失败整体回滚
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 最高层实际编辑待审核任务即时通过

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::最高层实际编辑待审核任务即时通过
- Assertion scope: 原子发布一次 `TASK_REVIEW_APPROVED` 自动结果并失效旧请求；不是当前审核人时保持待审核
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 非负责人审核人不能编辑触发自审

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::非负责人审核人不能编辑触发自审
- Assertion scope: 返回 `FORBIDDEN`，内容、状态、轮次和通知均不改变；只能通过审核动作接受或驳回，不以审核身份取得编辑权或触发自审
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 顺延不产生自审结果

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/NotificationTest/AdminTaskNotificationMysqlTest.java::顺延不产生自审结果
- Assertion scope: 不产生审核通过/驳回/完成结果，不新建轮次，只刷新现有事件收件资格
- Coverage note: 计划定位，待实现或核对对应断言。

## backend--role-permission

### Requirement: 管理端登录不按职位拦截

#### Scenario: 员工以有效凭据登录管理端

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::nonAdminsCannotLoginToWeb
- Assertion scope: 仅管理员获得 Web 会话，其余职位返回明确准入拒绝且不签发会话；员工端登录保持原资格
- Coverage note: 控制器测试已通过，员工端令牌另由真实 HTTP 流程验证。

#### Scenario: 职位变化不使管理端会话失效

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::demotedAdminCannotRestoreWebSession
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 旧 Web 会话在 GET /api/admin/auth/me 和 GET /api/users/active-count 均得到准入拒绝。
- Coverage note: 控制器和隔离 MySQL HTTP 测试均已通过。历史场景标题保留作 OpenSpec 锚点。

#### Scenario: 凭据错误与停用账号仍被拒绝

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::adminLoginFailuresAreIndistinguishable
- Assertion scope: 返回同一既有认证失败，不签发会话，也不泄露账号存在性
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 资源权限矩阵保持不变

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::businessDenialKeepsAdminAdmission
- Assertion scope: 管理员调用创始人专用 POST /api/customers 被普通业务规则拒绝，响应无准入拒绝标记；随后 GET /api/admin/auth/me 仍成功。
- Coverage note: 定位待确认。

### Requirement: Web 准入不赋予额外服务权限

#### Scenario: 员工登录与受限服务

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::businessDenialKeepsAdminAdmission
- Assertion scope: 有效员工端令牌对 GET /api/admin/auth/me 被拒，对 GET /api/profile 可用；管理员 POST /api/customers 被业务拒绝后，GET /api/admin/auth/me 仍成功。
- Coverage note: 历史场景标题保留作 OpenSpec 锚点，断言以变更后行为为准。定位待确认。

## backend--user

### Requirement: 不泄露账号存在性且凭据失败先于准入

#### Scenario: 无枚举入口

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::无枚举入口
- Assertion scope: 覆盖认证控制器已注册的登录与会话路由，未知账号无额外状态或存在性字段。
- Coverage note: 仓库全部路由的无枚举入口说法不由独立控制器夹具证明，需实现后审阅鉴权相关公开路由。

#### Scenario: 凭据失败先于任何登录规则

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::凭据失败先于任何登录规则
- Assertion scope: 返回统一认证失败，不读取或返回职位、登录规则或账号存在性信息
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 有效凭据不因职位被额外拒绝

- Test/check:
  - [ ] pandora_server/src/com/pandora/server/tests/UserTest/AuthControllerTest.java::有效凭据不因职位被额外拒绝
- Assertion scope: 按当前职位校验 Web 准入，非管理员得到准入拒绝并且不签发 Web 会话
- Coverage note: 计划定位，待实现或核对对应断言。

### Requirement: 管理员账号最多一个

#### Scenario: 已有管理员业务记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::keepsLatestSuccessfulBusinessActor
- Assertion scope: 成功业务记录优先，更新的失败、改密、重置记录不入选。同时间按用户 ID 决定；降级者和其历史保留，保留者哈希不变。
- Coverage note: 已在隔离 MySQL 通过。

#### Scenario: 已有管理员均无业务记录

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::keepsLowestIdAndConsumesResetOnce
- Assertion scope: 确认 ID 和待办标记，重置后旧密码及会话失效、数据库只存哈希，重复操作不改密。
- Coverage note: 自动测试已在隔离 MySQL 验证重置与持久状态，目标环境临时口令交付须单独核对。

#### Scenario: 第二名管理员写入被拒

- Test/check:
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/SingleAdminMigrationMysqlTest.java::rejectsSecondAdministrator
- Assertion scope: 持久化约束保证最终最多一名管理员
- Coverage note: 已在隔离 MySQL 验证插入与更新均受唯一约束。

## frontend--admin-shell

### Requirement: 管理端登录不按职位拦截

#### Scenario: 非管理员以有效凭据登录

- Test/check:
  - [ ] pandora_actions/test/admin/shell/single_admin_web_test.dart::非管理员以有效凭据登录
- Assertion scope: 仍停留在登录页，不保存 Web 会话或显示工作区
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 职位变更不触发登录资格拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/shell/single_admin_web_test.dart::职位变更不触发登录资格拒绝
- Assertion scope: 清理 Web 会话并回到登录页，不影响员工端会话
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 未知账号、错误密码与停用账号同一失败

- Test/check:
  - [ ] pandora_actions/test/admin/shell/single_admin_web_test.dart::未知账号、错误密码与停用账号同一失败
- Assertion scope: 三种情况均展示同一认证失败提示且不能进入工作区
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 凭据错误仍被拒绝

- Test/check:
  - [ ] pandora_actions/test/admin/shell/single_admin_web_test.dart::凭据错误仍被拒绝
- Assertion scope: 保持在登录页并显示统一认证失败
- Coverage note: 计划定位，待实现或核对对应断言。

#### Scenario: 登录开放不扩大业务权限

- Test/check:
  - [ ] pandora_actions/test/admin/shell/single_admin_web_test.dart::登录开放不扩大业务权限
- Assertion scope: 页面提示该业务动作无权执行
- Coverage note: 计划定位，待实现或核对对应断言。

### Requirement: 管理员在 Web 修改本人密码

#### Scenario: 管理员本人改密

- Test/check:
  - [x] pandora_actions/test/admin/shell/single_admin_web_test.dart::管理员本人改密
  - [x] pandora_server/src/com/pandora/server/tests/UserTest/FrontendCredentialFlowMysqlTest.java::realSessionsConnectBusinessFlowsAndAreRevokedAfterPasswordResetAndLogout
- Assertion scope: 确认不一致不发送请求；匹配时复用本人改密接口，服务端确认成功后返回登录；服务端拒绝时仍保持登录并显示错误
- Coverage note: 表单测试已通过。隔离 MySQL HTTP 流程已验证旧会话撤销、旧密码拒绝及新密码登录。实际浏览器改密后跳回登录待审阅。
