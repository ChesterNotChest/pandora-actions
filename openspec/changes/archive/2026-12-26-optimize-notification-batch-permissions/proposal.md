# Proposal

## Why

通知未读数、列表与详情当前会按通知逐条重取资源权限与事件细筛事实；同一资源被多条通知引用时，相同权限和事实被重复读取，未读数在通知量增长时尤其明显。历史性能证据（`origin/test/backend-performance-200:performance/office.md`、`performance/report.md`，50 人正式运行）记录未读数平均 196ms/P95 538ms，列表 52ms、详情 19ms、触发 22ms。优化优先处理重复权限事实读取和组装，以实现前后的调用链、SQL 次数与响应耗时记录优化收益。本次保持现有对外行为，把同一请求内相同资源的权限判断和事实读取收敛为批量路径。

## What Changes

- 通知读取按 `targetType + targetId` 聚合候选通知，同一请求内每个不同资源只做一次纯资源查看权限判断，再把结果映射回每条通知；每条通知仍执行各自事件类型的细筛。
- 各资源模块复用现有 facts、provider、evaluator 与仓储能力，提供自身权限所需事实的批量获取；角色权限模块复用原有规则求值，不复制权限矩阵或归档例外；客户对接请求的操作者级管理判定在当前请求内复用一次准则读取，列表 SQL 谓词、事件细筛与渲染共用同一结果。
- 优先优化未读数，并让列表、详情的读取与渲染复用同一请求级批量事实和权限结果；保留列表数据库谓词分页、排序、total、last 与未读计数口径。
- 复用现有公开接口、DTO、返回字段、数据库表与部署配置；权限事实与计算结果在当前请求内复用，公共权限规则维持统一。
- 不改变认证、当前组织、在职、任务关联、归档、通知读态、个人删除、授权撤销及事件细筛语义；个人删除保持幂等且不新增资格检查。

## Capabilities

### New Capabilities

- 无。

### Modified Capabilities

- `backend--notification`: 新增通知读取在单次请求内按资源去重权限判断、仍逐事件细筛的约束，并要求读取结果与查询规模符合批量事实合同。
- `backend--role-permission`: 新增批量权限能力复用单项规则求值、同请求同资源只判定一次且不跨请求缓存权限结果的约束。

## Impact

影响通知读取路径与其批量事实读取：`NotificationOperations`、`NotificationDeliveryRules`、`NotificationRepository`；共享目标访问 `TargetAccess`；任务权限/审核解析与组织事实 `TaskPermission`、`TaskReviewerResolver`、`TaskOrganizationFacts`；日志访问 `JournalAccess`；客户与对接权限 `CustomerOperations`；公共权限求值与用户事实 `PermissionService`、`UserFactsPort`/`UserFactsAdapter`；以及相关仓储批量方法。无 API、OpenAPI、数据库迁移或部署配置变化。
