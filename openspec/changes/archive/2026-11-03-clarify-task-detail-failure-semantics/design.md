# Design

## Context

服务端 `TaskService.toDetail` 计算 `reviewEligible` 时调用 `TaskPermission.canReview`。`UserFactsAdapter` 对缺失/停用的组织事实返回空集，`canReview` 得到 false；数据库或 JPQL 查询异常则向上抛出，详情请求按既有服务端错误失败。前端只在成功解码的响应上把 `null`/缺失投影按 false 处理；生成 DTO 整体畸形同样按既有错误处理。

上一 Anvil change 的场景写成“组织事实缺失或不可用”，覆盖范围比设计与代码更宽。该 change 的 review 结论是历史记录，不能改写；本 change 以新的 delta 修正主规格语义，并在测试计划中明确数据库/查询异常不在“详情仍可用”的保证内。

## Goals / Non-Goals

**Goals:**

- 把保证范围精确限定为：组织事实缺失、范围拒绝或投影字段缺失/为 false 时，详情仍可读并按不可审核收窄。
- 明确数据库/查询异常按既有服务端错误处理，不承诺详情可用，也不伪装成 `reviewEligible=false` 的成功响应。
- 在真实 MySQL 组织 E2E 中补 `reviewEligible` true/false 断言，使用生产 `UserFactsAdapter` 和真实组织表。

**Non-Goals:**

- 不改变生产代码、OpenAPI 或权限判定。
- 不修改既有归档的 proposal/design/test-plan/review 结论。
- 不为数据库异常新增降级逻辑或把异常吞掉。

## Decisions

- 保留场景名 `组织范围读取失败仍展示详情`（避免删除既有 scenario），只把 WHEN 收窄为“组织事实缺失或范围拒绝（不含数据库/查询异常）”，并在 requirement 文本明确数据库/查询异常不保证详情可用。
- MySQL E2E 复用 `0fb877c` 的组织夹具：在 `assertTaskDetails` 中对可见创建者的待审核任务断言 `reviewEligible` 期望值；在 `assertReviewAllowed` 中先读详情断言 true，再执行审核。期望值规则与真实权限一致：待审核、非本人且审核者严格高于创建者时为 true；本人、创始人/管理员已免审的进行中任务为 false。
- 测试计划把数据库/查询异常列为未模拟、未承诺覆盖；不把缺失事实场景外推为数据库故障降级。

## Risks / Trade-offs

- MySQL E2E 需要隔离测试库和 `PANDORA_MYSQL_TEST=true`；未执行时该测试跳过，不能替代本地执行。
- `reviewEligible` 断言依赖真实组织夹具的可见范围；夹具变化时必须同步期望规则。
- 旧归档仍保留“不可用”的历史措辞；新主规格以本 change 为准，历史 review 不被改写。
