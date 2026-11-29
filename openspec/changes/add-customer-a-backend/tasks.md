# Tasks

## 1. 数据与权限基础

- [x] 1.1 按 design D1/D2 新增五个 schema 实体和对应领域 Repository，追加五表/外键/唯一键/索引迁移，关系失效只写 disabled_at；验证 backend--customer / 客户基础字段与类型 / 客户类型往返，以及 backend--customer-membership / 客户会员记录独立保存 / 多次签约与日期事实，运行各域真实 MySQL 测试。
- [x] 1.2 扩展 PermissionResource 与现有配置迁移，追加 cust/memb 五职位矩阵，保留既有资源并与 ectr 增量取并集；验证 backend--role-permission / 客户与会员权限矩阵增量 / 五职位矩阵与组织层级隔离及原后缀回归，运行 CustomerPermissionMysqlTest。

## 2. 客户资料及投影

- [x] 2.1 在 CustomerService/CustomerOperations/CustomerDtos/CustomerController 实现创建、PATCH、列表与详情，支持企业/普通和 D1 字段上限/清空语义，严格 DTO 不污染其它模块；验证 backend--customer / 客户基础字段与类型 / 字段边界与整单拒绝，运行 MySQL 与 HTTP 字段边界测试。
- [x] 2.2 在权限后统一查询和序列化五分组，先过滤再分页/count；验证 backend--customer / 客户范围与字段裁剪 / 创始人全量且普通关联只读、逐组字段不泄露、撤销后分页与详情一致；HTTP 逐组断言隐藏键不存在，覆盖五个 bool 的32种组合和不同职位。

## 3. 会员、合同及授权事实

- [x] 3.1 实现 MembershipService、MembershipDtos 和会员目录端点；验证 backend--membership / 会员定义由创始人维护 / 会员定义与客户投影分离、会员定义长度边界，运行 MembershipMysqlTest，普通人直接目录请求必须被拒。
- [x] 3.2 实现 CustomerMembershipService 及嵌套客户端点，保存多份日期/编号事实、校验真实引用；验证 backend--customer-membership / 客户会员记录独立保存 / 多次签约与日期事实、两个授权维度独立、非法引用日期和编号不写入，运行 CustomerMembershipMysqlTest。
- [x] 3.3 实现 CustomerUserService 授权/五开关/逻辑撤销与明确重授，持客户锁且不从组织调动补关系；验证 backend--customer-user / 显式授权与五项查看范围 / 默认只见基本信息、撤销重授和组织变化、普通人与管理员不能授权，运行 CustomerUserMysqlTest。
- [x] 3.4 按 design D3 接 management/benefits/contracts 三种客户会员 GET 投影，详情内嵌各可见组首批20条及分页元信息；验证 backend--customer-membership / 会员读取投影与历史稳定分页 / 投影跨页和维护隔离，使用21条以上记录核对第二页、total与隐藏键。
- [x] 3.5 在三投影HTTP测试同时断言详情内嵌各组首批至多20条及完整分页元信息，无权组连total键都不存在；对应 backend--customer-membership / 会员读取投影与历史稳定分页 / 投影跨页和维护隔离。

## 4. 任务连接与原子性

- [x] 4.1 实现 CustomerTaskService/CustomerTaskOperations 的候选及 GET 集合，复用 TaskPermission 和普通 getter；验证 backend--customer-task / 任务客户查看不扩大资格 / 审核人看任务不看客户、任务与客户双侧失权，运行 CustomerTaskMysqlTest，含缺客户关系的创始人。
- [x] 4.2 实现 PUT/DELETE 幂等关系写入及规定锁序，接现有审计但不调用任务 edit/reopen/version；验证 backend--customer-task / 绑定解绑直接生效且双重核验 / 负责人绑定后不重审、审核人和缺关联的创始人被拒、重复调用与只读任务，断言状态/负责人/轮次/版本/通知不变。
- [x] 4.3 用两条真实 MySQL 连接实现 backend--customer-task / 任务客户查看不扩大资格 / 绑定与撤销并发，并注入关系/审计失败验证原事务回滚；不得用 mock 并发或放弃普通/归档隔离。
- [x] 4.4 按 design D4 实现失效 customer_task 原行重绑及候选/授权稳定排序，补128/129码点边界；验证 backend--customer-task / 关系候选与分页排序明确 / 解绑后重绑保留唯一行、分页补序与候选输入边界，真实MySQL并发重放仍只有原主键一行。

## 5. 契约及交付

- [x] 5.1 按 D3 固定端点导出 OpenAPI并运行现有 generate-clients 工具，提交生成客户端；补 HTTP 字段裁剪、错误族及请求形状测试，完成相关契约检查。
- [x] 5.2 按客户B约定端口完成 A 侧列表/详情/会员/授权/候选/任务客户绑定与解绑的真实 HTTP 与生成客户端全路径对接验证，逐条核对 test-plan 实际定位和 THEN 后才勾映射；B 更新客户时使用 lib/core/api/customer_update_patch.dart 的 CustomerUpdatePatch（仍调用生成方法）；B 页面 UI 联调由 B 后续接入，未在本分支实施或声称通过。运行相关后端、权限和任务回归，保持未完成和未运行工作为未勾选。

## Workflow follow-up

- 实施完成后运行官方 verify，核对真实断言并维护主规格对应的 Anvil test-plan，再同步和归档；计划交付不勾选实施工作。
- 界面分工提交实际截图供用户审核，审核通过后提交；按可审查阶段分批提交。
- Requirement、Scenario、设计或测试映射需要变化时，先更新所属计划并重新独立审查，不弱化测试匹配实现。
