# Tasks

## 1. 可空字段、单向迁移与唯一约束

- [ ] 1.1 按 design D-C8 新增单向迁移：为 `customer_user` 添加可空 `revoke_at DATETIME(3)`（NULL=长期有效）及到期扫描索引，保留 `disabled_at`，不填默认日期、不备份、不做旧库兼容；迁移序号取当前 head 的下一个可用值。用真实 MySQL 核对列可空性、索引、外键和现有行 `revoke_at IS NULL`，并确认 `uk_customer_user_pair` 仍唯一。
- [ ] 1.2 更新 `CustomerUser` 实体：保留 `disabled_at` 首次写入语义，增加 `revokeAt`、`isActiveAt(now)`、`updateRevokeAt(nullable)`；更新 `CustomerUserRepository` 的窄到期删除条件，不新增通用 `delete`/批量删除。由 `CustomerUserRevokeAtMysqlTest` 的 `NULL长期有效与显式清空`、`人工撤销动作不删除` 验证；删除入口边界对照 `standard--backend-data-model-common` →「实体与关系只做逻辑删除并保留历史」→「数据访问层仅保留窄删除」。

## 2. 有效谓词及各调用入口

- [ ] 2.1 将共用有效谓词落到 `CustomerUserRepository` 与 `CustomerRepository`：`disabled_at IS NULL AND (revoke_at IS NULL OR :now < revoke_at)`，由服务层按注入 `Clock` 取一次毫秒时刻；更新 `CustomerOperations.get`、`CustomerUserService.page`、`CustomerMembershipService.requireReadable`，查询不得写库。验证 `backend--customer-user` →「显式授权与四项查看范围」→「收回时间为空长期有效与显式清空」「受控名单姓名与访问边界」及「共用有效授权谓词」→「客户目录与详情即时收束」「会员读取与过期授权」。
- [ ] 2.2 更新 `CustomerTaskOperations` 的客户候选、绑定、任务内客户集合和创建任务客户复核，全部消费同一有效谓词，不保留只判断 `disabled_at` 的分支；验证 `backend--customer-user` →「共用有效授权谓词」→「任务候选、绑定与创建任务」，运行 `CustomerTaskMysqlTest` 与 `TaskCreateCustomerTransactionMysqlTest` 对应用例。
- [ ] 2.3 执行并核验跨入口回归：客户列表/搜索/详情/total、任务候选/绑定/创建、当前会员读取在 `revoke_at` 前 1 毫秒仍有效、到期当时及之后立即失权，且不等待清理任务、不产生读取写入。对应同一 Requirement 的三个共用谓词场景；未运行通过前不勾选。

## 3. 创建、编辑、重授、三态序列化与生成契约

- [ ] 3.1 在 `CustomerUserService`/`CustomerController` 拆分写入口：`POST /api/customers/{id}/users` 创建，`PUT /api/customers/{id}/users/{userId}` 仅编辑现存行，独立 regrant 动作恢复人工撤销；统一客户→关系行锁序，创建重复 409、更新缺失 404、重授到期未给未来时间/NULL 409，失败整单回滚。验证 `backend--customer-user` →「创建、更新与重授分离」→「创建重复与更新缺失」「重授时收回时间已过」「迟到更新不重建」。
- [ ] 3.2 将 `CustomerDtos.CustomerUserWrite` 从 record 改为同文件 `UpdateRequest` 的 `@JsonSetter`+presence 类：四项 bool 缺省/NULL=false，`revoke_at` 缺键保持、显式 null 清空、非空设置；创建请求缺省/NULL 保存 NULL；`CustomerUserView`、审计快照补 `revokeAt/disabledAt`。实现并运行 `CustomerUserWriteSerializationTest` 与 `CustomerUserRevokeAtHttpTest`，验证「收回时间为空长期有效与显式清空」的真实 JSON 三态和 setter。
- [ ] 3.3 导出 OpenAPI 并确认生成契约保留可空 `revokeAt`、创建与更新请求的省略/显式 null 语义、`CustomerUserView` 新字段；不手写机器契约、不改生成器。由 3.4 的 Dart 请求体测试和生成代码编译验证。
- [ ] 3.4 在 `pandora_actions/lib/core/api/customer_update_patch.dart` 增加 `CustomerUserWritePatch extends api.CustomerUserWriteRequest`，用 `toJson` 表达缺键/显式 null/非空三态；`CustomerApiRepository.setCustomerUser` 继续调用生成 PUT 端点。实现并运行 `customer_user_write_patch_test.dart` 与 `customer_api_repository_test.dart`，断言真实请求体缺键、`revokeAt:null`、UTC 非空三态，不只断言假仓储参数。

## 4. 自动清理锁、事务与游标

- [ ] 4.1 新增 `CustomerUserExpiryCleanupService`：Spring `@Scheduled` 有界批量；keyset `(revoke_at,id)` 游标逐行推进；每行通过 `TransactionTemplate` 的 `PROPAGATION_REQUIRES_NEW` 执行，事务内锁行、复核 `revoke_at IS NOT NULL AND now >= revoke_at` 后调用窄条件删除；不跳过已人工撤销的到期行，单行失败继续且游标前进。验证 `backend--customer-user` →「自动到期清理的窄删除」→「到期清理包含已人工撤销行」「有界批次、游标推进与失败隔离」。
- [ ] 4.2 实现并运行 `CustomerUserExpiryCleanupMysqlTest` 与 `CustomerUserRevokeAtConcurrencyMysqlTest`：断言首批全部失败时后续到期行仍被处理；清理与延期并发时更新先提交则跳过、清理先删则迟到更新统一 404；逐行新事务不存在 self-invocation。对应「延期与删除并发」及「有界批次、游标推进与失败隔离」。
- [ ] 4.3 对照 `standard--backend-data-model-common` →「实体与关系只做逻辑删除并保留历史」→「客户授权自动到期物理删除」「客户授权非到期路径仍保留」「数据访问层仅保留窄删除」，确认只删除到期 `customer_user` 行，人工撤销动作、读取和其它实体不受影响；由 4.2 用例及仓储接口检查验证。

## 5. APP picker、长期有效与维护名单

- [ ] 5.1 更新 `customer_models.dart`、`customer_repository.dart`、`customer_api_repository.dart` 和 `customer_user_access_section.dart`：授权模型带 `active/revokeAt/disabledAt`；维护名单支持 `includeInactive=true` 的三态分组；picker 显示到分钟并按 `created_at` 向上取整，提供“清空收回时间（长期有效）”动作；新增走创建、已存在行走更新、已撤销行走显式重授。验证 `frontend--field-customer-detail` →「授权维护显示收回时间与状态分组」→「picker 分钟向上取整与立即收回」「清空收回时间长期有效且不恢复撤销」「创建、更新与冲突分流」「已撤销与已到期分组重授」「到期刷新与当前用户失权」。
- [ ] 5.2 实现并运行 `customer_user_access_test.dart` 上述场景：断言分钟边界与同日合法过去时间、清空发送显式 null 并显示长期有效、三态分组/重授、创建/更新/409/404/400 分流、失权刷新；运行对应 API 仓储测试确认生成端点调用。

## 6. 实际测试与必要验证

- [ ] 6.1 运行 `openspec validate add-customer-authorization-expiry --strict` 及本任务引用的后端/前端测试；确认 `revoke_at NULL` 长期有效、非空边界和即时失权/到期物理删除未改变，无备份/兼容/无关清理或生成器改动，所有场景映射仍与 test-plan 一致；运行失败时按计划修正，不改弱断言。
