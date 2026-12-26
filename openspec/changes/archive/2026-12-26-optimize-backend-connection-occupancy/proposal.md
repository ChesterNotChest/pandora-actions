# Proposal

## Why

同机 200 并发证据显示，后端连接池被两类长占用拖满：任务写事务在拿到全局组织写门闩前就占用连接并排队等锁，登录事务在持连接期间执行 BCrypt 等 CPU 校验。`outputs/load-test/gui/20261217t075053Z` 的 200 人档中，`task-calendar-changed` 200 个样本有 155 个 HTTP 500，失败耗时 10.5–14.5 秒；登录 1000 个样本首批 200 个有 12 个失败、空闲等待约 10.5 秒。`application-dev.yml` 为最大 10 连接、获取超时 10 秒，JMX 采样显示 active 触顶 10、pending 峰值 190。需在不弱化鉴权、并发一致性与既有业务规则的前提下降低连接占用。

## What Changes

- 任务普通写事务不再取得全局 `organization_write_guard` 门闩，也不再把创始人用户行作为每次任务写的无条件锁；改为按任务相关用户行（负责人、任务所属部门负责人及本次目标/关联/操作者，按 id 升序）→ 部门共享锁 → 任务行的既有锁序取得锁，并在取得任务行后校验当前负责人仍在已锁用户集合内。
- 组织人事写命令继续保留全局组织写门闩和用户→部门→团队→任务锁序；部门归档、团队变更、人员调岗/离职、交接与负责人顺延通过重叠的用户行锁和部门共享/排他锁继续与受影响任务写串行，保持锁后当前事实语义。
- 登录与管理端登录不再由外层事务包住整个认证过程：账号读取放在短只读事务，BCrypt 校验、未知账号等价比对及升级散列在事务外执行；签发前在同一短写事务内锁定并当前读复核账号存在/启用、当前散列仍等于已验证散列及管理端职位准入，再完成必要的条件式散列更新与会话写入；失败频控、统一 401/429、管理端准入、会话摘要与撤销语义保持不变。
- 不新增表、迁移、接口、DTO、配置开关或数据库兼容分支；不调整开发/测试/生产 Hikari 连接数或获取超时；不新增跨请求缓存或进程内锁替代数据库锁。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `backend--task`: 新增任务写锁范围与锁后覆盖复核对并发及一致性的要求，保留组织变更、归档、交接、顺延和同一任务串行语义。
- `backend--user`: 新增登录哈希校验/升级不占用数据库事务连接、会话写入使用短事务的要求，保留认证失败、频控、会话与口令升级合同。

## Impact

影响任务写协调与写入口：`TaskWriteDepartmentLock`、`TaskOperations`、`TaskHandoverOperations`、`TaskResponsibleSuccessionService`、`TaskUserOperations`、`TaskHistoryOperations`、`TaskPinService`、`CustomerTaskOperations`、`TagService`、`TargetAccess`；以及登录认证路径：`AuthService`、`AuthOperations`、`UserRepository`。无数据库迁移、无 API/OpenAPI 变化、无连接池配置变化。既有锁结构单元测试与并发测试需按新锁集合/等待对象对齐，业务断言保持。
