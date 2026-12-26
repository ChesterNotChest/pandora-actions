# Proposal

## Why

客户、任务、用户当前以自增 BIGINT 作为主键并直接暴露在路由、JSON、缓存键、权限集合与会话主体中。外部标识不可安全生成、枚举和跨环境合并，且数字 ID 诱导客户端做 Long 解析、范围假设和短前缀查找。用户已确认这三类资源统一改为完整 UUID，并且不在 Long 主键之外另保留 displayUid 旁路。

## What Changes

- **BREAKING**：`customer.id`、`task.id`、`app_user.user_id` 在数据库主键、外键、Java 类型、路由参数、查询参数、请求/响应 JSON、缓存键、Map/Set、批量筛选与会话主体中统一为规范 UUID 字符串；不保留 Long 主键加 displayUid 双轨，不保留兼容 Long 路由。
- 数据库采用 `CHAR(36)`（ASCII、二进制排序）保存规范小写 UUID，Java 采用 `java.util.UUID`，生成策略由实体 UUID 生成器完成；不硬编码创始人/管理员 1/2，不依赖自增顺序。
- 只替换这三类资源自身的业务 ID；department、team、membership、goal、journal、comment、notification、合同等实体自身 ID 保持数值。所有指向这三类资源的 typed/FK 引用（含 `customer_user`、`customer_task`、`customer_membership`、`task_user`、`task_version`、`task_handover_request`、`task_pin`、`task_home_slot`、评论作者/目标、通知、审计、部门/团队负责人、劳动合同、日志、目标、每日事项、AI 报告、会话等）同步为 UUID。
- 同一多态 target 字段同时承载 UUID 资源与数值资源时，按 `target_type` 精确编解码：USER/TASK/CUSTOMER 为规范 UUID 字符串，其它资源为无前导零十进制字符串；严格按类型校验，不把其它资源强转 UUID，也不让 UUID 资源回落 Long。
- OpenAPI 中这三类 ID 的 schema 为 `string` + `format: uuid`；生成客户端字段为 String。所有路由、JSON、缓存/MapKey、请求与批量筛选、JWT 不适用（本仓库会话为不透明令牌，无 JWT 声明），但 `auth_session.user_id`、当前操作者、刷新/撤销与权限上下文全部改 UUID。
- APP 与 Web 所有客户/任务/用户 ID 在列表只显示完整 UUID 的前 6 位，不要求新增列表复制入口，并保留既有与 ID 展示无关的复制/操作；姓名/标题仍是主文本，不被 ID 替代。详情统一使用共享复制图标组件（只有 icon，无可见配文；tooltip/无障碍 label 可说明），复制完整值，成功反馈简短。日志/通知的 resourceId 按资源类型处理：三类资源短前缀，其它资源完整不截断，不要求新增 ID 复制。短前缀只用于显示，不得用于路由、查找、请求或唯一性校验，6 位相同不得混认；完整 ID 可在详情复制/辅助访问。
- UUID 前向迁移直接丢弃受影响的假数据，清除三类资源及其引用表数据，不重建旧 BIGINT、不保留旧 ID 映射表/备份/双读/兼容路由；固定首页、标签、会员定义、权限矩阵等不受影响的行保留。迁移在 A/B/C 之后实施；B 的最终 `customer_membership` 四列多对多契约和 A 的可选 `customerIds` 是前置基线。
- 不实现、不部署、不提交、不修改源码或 CI；不写 review/tasks；不创建 checks/scripts/PNG；不新增公共 OSS 能力。

## Capabilities

### New Capabilities

- `standard--backend-resource-identifiers`：客户/任务/用户 UUID 主标识、全量引用、多态 target 编解码、会话主体、API/生成契约与前向迁移的统一技术标准。
- `frontend--resource-id-display`：APP/Web 三类资源 ID 短前缀、共享复制组件、日志/通知资源类型化显示及完整 ID 路由/查找边界。

### Modified Capabilities

- `backend--task`：`associatedUserId` 从正整数改为完整 UUID；A 的“创建任务可原子写入客户关联”8 个场景改 `customerIds` 为 UUID 列表，保留缺省/重复/混合去重、任务 edit 错误分离、整单回滚、创始人范围与不触发重审通知语义。非法格式 400、不存在/停用 404。
- `backend--comment`：评论 target_id 按目标类型编码，TASK 为 UUID、JOURNAL 为十进制字符串；非法格式 400，合法但不存在/不可见按 404/403。
- `backend--ai-report`：日志引用任务标识从正整数改为规范 UUID 字符串，重复/非 UUID/不可见/超限计数语义保持。
- `backend--customer-task`：`customer_id/task_id/user_id` 为 UUID；客户/任务候选排序与分页改 UUID 字典序，非法 UUID 400，不存在 404，无权 403。
- `standard--backend-data-model-common`：系统迁移审计 actor 改为 nullable UUID + `数据迁移/SYSTEM` 快照，保留旧模型退役场景，删除数字 0 主体。

## Impact

- 数据库：31 张当前表中 25 张含三类资源引用或本身是核心表，6 张保持自身数值 ID；采用一次前向迁移清除受影响假数据、改列/主键/索引/外键，保留无关固定行。
- 服务端：全部控制器路径参数/查询参数、DTO、实体、仓储 JPQL/原生 SQL、权限集合、会话、审计/通知多态 target、排序与锁序；启动 schema 校验；大量现有测试需改 UUID fixture。
- 客户端：共享生成客户端、路由、模型、codec、缓存 Map、人员查找、客户/任务/用户各页面、日志/通知/审计 resourceId、复制组件与测试。
- 顺序：UUID 最后合入 ABC 之后；B 的 `customer_membership` 最终四列、A 的 `customerIds` 批量筛选和 C 的明暗/按钮能力均以最新契约为准。
