# Design

## Context

当前无客户或会员实体。任务查看和维护分别由 `TaskModule/TaskPermission.canView/canEdit` 提供；普通与归档 getter 已分离。权限来自 `role_permission`，不得在控制器单独按职位放行。前端源目录为 `pandora_actions/lib`，生成客户端由现有 OpenAPI 工具维护。

本分工实施分支建议 `feat/customer-backend`；APP 分工 `feat/customer-app`。A 的契约和生成结果先合入，B 再联调。不得复制本 change 的后端规格另立合同。

## Goals / Non-Goals

**Goals:** 五表真实事实、字段级查看、创始人维护、任务关系无重审、真实 MySQL 并发及 HTTP 投影测试。

**Non-Goals:** 客户删除、导入导出、会员计费/自动履约、劳动合同、Web 客户页、按组织树授权客户、自动补客户关系。

## Decisions

### D1. 五表字段及索引

全部主键使用现有 Long/BIGINT，自增由数据库生成；外键指向真实业务表，删除行为 RESTRICT。正文用 utf8mb4；绝对时刻使用 Instant / DATETIME(3)，日期用 LocalDate / DATE。

| 表 / 实体 | 字段与约束 |
|---|---|
| customer / Customer | id；name VARCHAR(128) 非空；customer_type VARCHAR(16) 非空、ENTERPRISE/ORDINARY；contact_name VARCHAR(64)、contact_phone VARCHAR(32)、address VARCHAR(512)、notes TEXT 可空；created_at/updated_at 非空 |
| membership / Membership | id；name VARCHAR(64) 非空；benefits_content TEXT 非空、最多 4000 码点；created_at/updated_at |
| customer_membership / CustomerMembership | id；customer_id、membership_id 非空 FK；contract_no VARCHAR(64) 非空；signed_on/starts_on/ends_on 非空 DATE；created_at/updated_at；索引 customer_id,starts_on,id |
| customer_user / CustomerUser | id；customer_id、user_id 非空 FK；五个 can_view_* 非空 BOOLEAN DEFAULT false；granted_by 非空 FK app_user；created_at/updated_at；disabled_at 可空；UNIQUE(customer_id,user_id)，索引 user_id,disabled_at,customer_id |
| customer_task / CustomerTask | id；customer_id、task_id 非空 FK；bound_by 非空 FK app_user；bound_at 非空 DATETIME(3)；disabled_at 可空；UNIQUE(customer_id,task_id)，索引 task_id,disabled_at,customer_id |

`disabled_at` 是明确撤销/解绑的事实，沿用现有关系只逻辑失效的规范；不是有效资格缓存。不增加 current_member_id、is_member、can_edit、客户归属部门等字段。客户会员允许多条历史且不额外规定会员期间互斥。会员没有客户专属权益副本；投影读对应定义当前内容。

新建客户 name、customerType 必填；可选文本 trim 空白保存 null。PATCH 更新只修改实际出现的允许字段，空文本清除可选值，缺省保持，name/type 的 null 拒绝。所有长度按 Unicode 码点判断，联系人和客户电话不套用员工大陆手机号限制。会员 name 和 benefitsContent 必填且非空；客户会员编号及三个日期必填。仅新 DTO 拒绝未知字段，不更改全局 Jackson 行为。

### D2. 文件落点与最少拆分

```text
pandora_server/src/com/pandora/server/
  schema/{Customer,Membership,CustomerMembership,CustomerUser,CustomerTask}.java
  repositories/CustomerRepository/CustomerRepository.java
  repositories/MembershipRepository/MembershipRepository.java
  repositories/CustomerMembershipRepository/CustomerMembershipRepository.java
  repositories/CustomerUserRepository/CustomerUserRepository.java
  repositories/CustomerTaskRepository/CustomerTaskRepository.java
  services/{CustomerService,MembershipService,CustomerMembershipService,
            CustomerUserService,CustomerTaskService}.java
  services/CustomerModule/CustomerOperations.java
  services/CustomerTaskModule/CustomerTaskOperations.java
  requests/{CustomerDtos,MembershipDtos}.java
  controller/{CustomerController,MembershipController,CustomerTaskController}.java
  tests/{CustomerTest,MembershipTest,CustomerMembershipTest,
         CustomerUserTest,CustomerTaskTest}/
```

CustomerOperations 集中客户范围、字段投影及基础资料实现；CustomerTaskOperations 集中任务连接和事务内双侧资格。三个简单的会员/客户会员/授权 Service 可直接实现，不为满足目录形状增加空 Module 或转发类。控制器只解析请求；公开 Service 保留认证上下文和事务门面，跨域复用真实 TaskPermission、TaskWriteDepartmentLock 与仓储普通 getter。Repository 不提供业务实体物理删除。

### D3. 固定接口及形状

所有接口认证沿用现有会话；集合 page 从 0 开始、size 默认 20 上限 100，响应沿用 PageResult。非法输入 400 VALIDATION_FAILED，关系权限不足 403 FORBIDDEN，已建立无条件 mng 后引用不存在 404 NOT_FOUND，合法性/并发冲突 409 STATE_CONFLICT。

| 接口 | 输入 / 输出与资格 |
|---|---|
| GET /api/customers | keyword（客户名称字面包含，最多128码点）、page/size；返回授权后 Summary 与 total，name ASC,id ASC |
| POST /api/customers | name,customerType,contactName,contactPhone,address,notes；创始人；返回 Detail |
| GET/PATCH /api/customers/{id} | 同一权限投影 Detail / 上述可写字段；只有创始人可 PATCH |
| GET/POST /api/memberships；PATCH /api/memberships/{id} | 创始人；name,benefitsContent；目录分页，id ASC |
| GET /api/customers/{id}/memberships；POST同路径；PATCH /api/customers/{id}/memberships/{relationId} | GET支持projection=management/benefits/contracts，management及写入仅创始人，另两种按客户关系对应bool；写membershipId,contractNo,signedOn,startsOn,endsOn；各投影page/size，startsOn DESC,id DESC，日期 ISO yyyy-MM-dd |
| GET /api/customers/{id}/users | 创始人；分页授权人员、五项bool与关系状态，仅当前有效关系，userId ASC,id ASC |
| PUT/DELETE /api/customers/{id}/users/{userId} | 创始人；PUT 全量五项bool，缺省 false；DELETE 逻辑撤销；重复撤销成功，显式重授更新原行 |
| GET /api/customers/task-candidates | taskId,keyword（trim、最多128码点，空白不限制、超限400定位keyword）,page,size；先 task edit，再仅本人有效 customer_user；name ASC,id ASC；连创始人也不得返回未关联客户 |
| GET /api/tasks/{taskId}/customers | 先 task view，再有效 task/customer/user 三侧交集，分页且 total 为交集，customer.name ASC,customer.id ASC；不扩大任务详情 DTO |
| PUT/DELETE /api/tasks/{taskId}/customers/{customerId} | 双重资格下幂等绑定/逻辑解绑；返回成功空体，由 B 刷新客户区 |

Detail/Summary 总含 id,name,customerType。按本人关系返回可见分组：contact{contactName,contactPhone}、address、notes、membershipBenefits{items:[{relationId,name,benefitsContent,startsOn,endsOn}],page,size,total}、membershipContracts{items:[{relationId,contractNo,signedOn}],page,size,total}。会员两组首批均至多20条，后续用对应projection分页端点；组无权时键不存在且不能查询该projection，有权但字段未填才允许 null。创始人普通客户目录/detail 得全分组；任务内统一以显式 customer_user 判断且按该关系 bool 投影。列表可只选择摘要所需字段，但不得提前返回全对象后由 APP 隐藏。授权管理结果中的 bool 是事实；canEdit 等 UI 资格只派生响应，不落库。

同一客户可见字段全文不放入任务、任务版本或通知；任务绑定也不把客户身份拼入任务标题/正文。审核不需要客户权，审核 DTO 与客户区读取分开。

### D4. 锁序、审计与读取

客户、会员写入先字段验证，再矩阵授权。授权/客户会员/客户资料写入持 customer 行锁；授权变更锁后读取 user 仍在职且真实，不允许向不存在用户造关系。普通员工调动不改变其客户授权；离职账号不能认证，复职不自动创建新授权。

任务绑定/解绑先走现有任务写协议取得必要用户/部门/任务锁，锁后读普通任务，再 TaskPermission.canEdit，最后锁 customer 行并复核本人有效授权；关系转移固定为：无行PUT则创建；有效行PUT幂等且不改bound_by/bound_at；解绑只首次写disabled_at；已失效行重新PUT须重新双重授权，复用唯一行、清disabled_at、刷新bound_by/bound_at；无有效行DELETE在双重授权后幂等成功。每次真实请求审计照既有规范，重复请求不制造第二条关系或任务版本。多个客户按 id 升序。授权撤销只锁 customer，不反向锁任务；读取走当前事实，不触发修正。一次写成功用既有 AdminAuditRecorder 同事务记录 CUSTOMER_CREATE/UPDATE、MEMBERSHIP_CREATE/UPDATE、CUSTOMER_MEMBERSHIP_CREATE/UPDATE、CUSTOMER_USER_SET/REMOVE、CUSTOMER_TASK_BIND/UNBIND；失败在原事务回滚后记录，不含电话、正文、完整客户名单。绑定不调用 TaskOperations.edit 或 TaskReviewReopener，不写任务内容版本。

追加新 Flyway，实施时同步最新 dev 后确定版本号，不改既有迁移。仅创建五表、外键/索引和追加 cust/memb 矩阵；现有人事、任务、通知及历史不回填、不清空。权限资源登记的通用增量与劳动合同 change 使用相同基础表述，合入时 enum/配置取并集，不能用最后一个补丁覆盖另一组资源。

### D5. 测试与交付

五个领域测试分别验证字段/引用/关系；CustomerPermissionMysqlTest 验证五职位、五 bool 组合、list/total/detail 同谓词；CustomerTaskMysqlTest 用两个真实 MySQL 事务覆盖绑定与撤销竞争、只读任务、审核无客户权及回滚。HTTP 测试断言 JSON 隐藏键不存在而不是值为空。使用现有导出和客户端生成脚本，A 提交契约及生成物，B 不手写服务端 DTO。测试映射全部先未勾选，实施后核对真实断言再勾选。

## Risks / Trade-offs

- 全量客户与任务内客户的资格刻意不同：创始人全量查看客户不意味着可给任何任务连接任意客户，必须测试这条显式约束。
- 撤销授权后客户端可能持有旧显示；所有新请求按当前关系拒绝，前端需清掉该目标状态，不能为读缓存补授权。
- 与已有角色登记并行修改需取并集；只追加新资源，不重写既有任务/归档/审计矩阵。
