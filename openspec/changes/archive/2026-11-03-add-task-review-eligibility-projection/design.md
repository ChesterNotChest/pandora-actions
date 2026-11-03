# Design

## Context

`TaskService.detail` 已经知道查看者和任务创建者，`TaskPermission.canReview` 已经是审核写入与 `OrganizationSubordinateSqliteTest` 验证的唯一判定入口。任务详情响应目前没有审核资格投影，前端只能根据职位与组织接口自行推断；这会重复权限逻辑、暴露组织扫描，并把辅助读取失败放大为详情失败。

任务详情与创建/编辑/审核/终止响应共用 `TaskDetailResponse`，因此投影应进入该响应形状，而不是新增独立接口。

## Goals / Non-Goals

**Goals:**

- 详情响应提供单一 `reviewEligible` 布尔投影，和实际审核使用同一个 `TaskPermission.canReview`。
- 只对待审核/待关闭、非本人且当前组织范围内合格的查看者返回 true。
- 每次读取实时计算；已关闭、进行中、已驳回和本人走快速 false 分支。
- 前端删除组织/人员目录扫描，投影缺失时安全回退 false。
- 更新 OpenAPI、生成客户端和前后端测试；主规格 test-plan 用 Anvil 映射并诚实标注缺口。

**Non-Goals:**

- 不改变审核写入接口的授权逻辑、状态机或错误码。
- 不新增独立审核资格接口或缓存表。
- 不把 `reviewEligible` 作为客户端可信授权或替代服务端审核校验。
- 不改动人员查找的日志探测、任务列表或其他页面。

## Decisions

- 在 `TaskDetailResponse` 增加 `boolean reviewEligible`。它随详情/提交响应一起返回，避免额外往返；旧 JSON 缺字段时前端按 false 处理。
- 在 `TaskService.toDetail` 计算：`isReviewable(status) && viewerId != creatorId && taskPermission.canReview(viewerId, creatorId)`。`isReviewable` 仅包含 `PENDING_REVIEW`、`TO_BE_CLOSED`，因此关闭/进行中/已驳回无需组织查询。
- 复用 `TaskPermission.canReview` 而不是复制职位/组织比较。该方法已经处理职位严格更高、本人排除、当前有效部门/团队与负责人事实；投影自然实时。
- `TagProjection.detail` 必须保留 `reviewEligible`，否则标签装配会静默把它重置为 false。
- 前端 `_view` 只读取 `raw.reviewEligible ?? false`；当前用户是创建者时仍标为 creator，否则 true 才是 strictSuperior。删除 `_withinSuperiorScope`、`_querySuperiorScope`、`_strictlyHigher` 和组织接口调用。该 `?? false` 只处理成功解码后的 null/缺失；若生成 DTO 因字段类型畸形而整体解码失败，仍按既有畸形响应错误处理，不宣称详情成功。
- 投影不新增缓存。详情每次由服务端重新查询当前权限；前端也不缓存投影结果。账号停用由既有用户事实端口过滤；测试计划如实标注“账号状态变化后的投影重算”尚未直接构造投影级用例。
- 契约由 `check_contract.py --refresh` 从运行中的服务端导出，更新两份 OpenAPI 快照与生成客户端，避免手改漂移。

## Risks / Trade-offs

- 详情读取待审核/待关闭任务会多一次 `canReview` 组织查询；已关闭/进行中/已驳回和本人已短路，避免无意义查询。
- 旧客户端忽略新字段仍安全；新客户端对旧服务端缺字段按 false，审核按钮可能暂时隐藏，但不会越权。
- 投影和审核写入之间存在极短的时间差；写入仍重新校验，所以权限收紧不会因旧投影而放行。
- 详情层的组织事实读取仍是服务端调用；若数据库整体不可用，详情请求本身会失败。本轮不把基础设施故障伪装成“投影为 false”，测试计划只把组织事实缺失/范围拒绝作为可验证降级。
- 生成客户端与 OpenAPI 必须一起提交；契约检查会阻止只改后端字段的手工漂移。
- 组织事实的真实 SQLite 覆盖已在 `OrganizationSubordinateSqliteTest`；本变更新增服务层状态/本人/实时投影测试，不把单元替身当作组织 SQL 验证。
