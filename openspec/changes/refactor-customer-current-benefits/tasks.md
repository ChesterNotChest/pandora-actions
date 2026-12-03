# Tasks

## 1. 客户手机号

- [x] 1.1 按 design D5 在 `CustomerOperations` 及 DTO 元数据统一可空手机号规则，保持 PATCH 缺省、清空和整单拒绝；实现并运行 test-plan：`backend--customer` →「客户基础字段与类型」→「客户类型往返」「字段边界与整单拒绝」的 HTTP/MySQL 用例，核对 trim 后 11 位合法值与非法值定位。
- [x] 1.2 同步客户新建与原位编辑字段的长度、格式和提交前静态校验，运行 `customer_forms_test.dart` 与 `customer_list_page_test.dart` 的映射用例；对应 test-plan：`frontend--field-customer-list` →「会员目录子流程静态校验」→「边界输入不请求」「草稿与权限变化」，同时检验空白清空及未触碰电话时 PATCH 不发送该字段。

## 2. 四列当前会员关系

- [x] 2.1 按 design D1/D7 编写新增前向迁移及实体修改：关系严格四列、定义五列、组合唯一，删除合同字段与 `can_view_contract`；电话按新格式归一化，旧合同关系及指定旧审计假数据直接丢弃。运行 test-plan 映射的 `CustomerFoundationMigrationMysqlTest` 等迁移用例，对应 `backend--customer-membership` →「客户当前会员关系四字段与唯一组合」→「同一客户多个会员」「重复组合与非法引用」，以及 `backend--customer` →「客户基础字段与类型」→「字段边界与整单拒绝」。不改既有迁移，不建备份、映射或兼容路径。
- [x] 2.2 按 D3/D8 修改现有 `CustomerMembershipRepository`，仅暴露按客户/会员组合的窄删除与所列读取方法；实现并运行 `CustomerMembershipMysqlTest` 的唯一组合、物理移除和仓储边界测试。对应 test-plan：`standard--backend-data-model-common` →「实体与关系只做逻辑删除并保留历史」→「数据访问层仅保留窄删除」「客户当前会员关系物理删除」。
- [x] 2.3 实现 `CustomerMembershipService` 与控制器的 PUT/DELETE、当前关系分页和创始人维护边界，客户行锁下处理幂等，不做唯一键异常后的补偿重读；运行对应 MySQL/HTTP 测试。对应 test-plan：`backend--customer-membership` →「当前会员关系直接增删」→「新增幂等与移除重加」「非创始人与非法引用拒绝」，检查正常并发各自成功、关系唯一、删除不存在组合成功及毫秒时间允许相等。
- [x] 2.4 改审计动作/目标/快照为当前会员关系 ADD/REMOVE，成功与失败记录真实终态，不保留旧合同动作；运行 test-plan：`backend--admin-audit-log` →「客户当前会员关系增删留痕」→「当前会员关系增删留痕」「拒绝与幂等不伪造成功」的映射测试，检查回滚、并发与幂等审计一致。
- [x] 2.5 运行 test-plan 中通用逻辑删除 Requirement 的既有映射测试，确认物理删除只新增当前会员关系这一窄例外；对应「删除即标记」「显式手动关系行物理移除」「自动失效不是物理删除」「旧归属表退役是模型退役例外」「评论无逻辑删除回退」。保留任务完成负责人冻结与评论禁删，不新建无关测试组，不扩大这些既有场景的 Assertion scope。

## 3. 四项授权、姓名与投影

- [x] 3.1 按 D4/D8 修改 `CustomerUser`、授权请求/快照/响应为四 bool，保留 `disabled_at` 与原撤销/重授语义；在现有 `CustomerUserRepository` 内批量投影真实姓名，不新增独立 Query 文件。运行 test-plan：`backend--customer-user` →「显式授权与四项查看范围」→「默认只见基本信息」「撤销重授和组织变化」「普通人与管理员不能授权」「受控名单姓名与访问边界」的映射测试，验证创始人按客户列举、停用用户姓名、缺失引用空姓名及无 N+1。
- [x] 3.2 修改 `CustomerOperations.detail/project` 与会员分页，只返回当前权益，删除合同组、日期资格和旧 projection；运行 test-plan：`backend--customer` →「客户范围与字段裁剪」的全部三个场景，以及 `backend--customer-membership` →「当前会员关系读取与稳定分页」→「多会员可见与第二页」「无权益授权不泄露」。必须覆盖普通关联员工的正向第二页，以及无 bool 时详情不带组键/total、专门列表拒绝。
- [x] 3.3 保留会员定义目录仅创始人维护、普通人员只经客户上下文读权益；运行 test-plan：`backend--membership` →「会员定义由创始人维护」→「会员定义与客户投影分离」「会员定义长度边界」，及 `backend--role-permission` →「客户与会员权限矩阵增量」→「五职位矩阵与组织层级隔离」，不改其它矩阵格或增加外部会员源同步。

## 4. APP、生成契约与中文审计

- [x] 4.1 按现有导出/生成命令更新 OpenAPI 快照和生成客户端，删除旧合同 DTO/投影/路由及严格 JSON 登记，同步适配器；运行 `customer_api_contract_test.dart`、`customer_api_repository_test.dart` 与后端 HTTP 映射测试。对应 test-plan：`backend--customer-membership` →「当前会员关系直接增删」→「新增幂等与移除重加」，以及「当前会员关系读取与稳定分页」→「多会员可见与第二页」。不手改生成物，不保留旧别名。
- [x] 4.2 修改客户模型、codec、controller 与会员区为当前会员多选/逐项移除，清除客户合同维护/只读组及日期资格控件；运行 test-plan：`frontend--field-customer-detail` →「当前会员关系与四项授权由创始人维护」→「多会员新增与移除」，及「普通人员可见当前会员关系不被管理入口隐藏」→「仅会员 bool 与无 bool」「第二页与切客户不串数据」。员工劳动合同保持不变。
- [x] 4.3 授权分区改四项开关并以真实姓名为主、未知引用用中性提示；运行 `customer_user_access_test.dart` 的映射测试。对应 test-plan：`frontend--field-customer-detail` →「当前会员关系与四项授权由创始人维护」→「四项授权与姓名」。普通人不构建授权维护区或枚举名单。
- [x] 4.4 运行客户原位编辑、非创始人只读、失权和来源返回的映射测试；对应 test-plan：`frontend--field-customer-detail` →「客户详情原位编辑且非创始人只读」→「原位编辑和只读身份」「失权和切换不串数据」。不影响 A 的创建客户选择和既有任务客户关系。
- [x] 4.5 同步管理端审计枚举、中文动作标签及筛选，运行 test-plan：`frontend--admin-operation-audit` →「已知日志动作的中文映射」→「现有动作码完整映射」；保留 USER_RESTORE 等其它既有动作及未知码呈现。

## Workflow follow-up

- 实现后使用官方 verify；同步时更新三个 delta 已给出的 Purpose，清退当前主规格中的合同/五 bool 旧说明，保留员工劳动合同与历史归档。归档时维护主规格的 Anvil 映射。
