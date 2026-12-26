# Proposal

## Why

移动端创始人给员工维护客户细致权限时，现有“添加授权人员”一次只能选择并配置一名员工；为新员工批量开通同一组字段权限和同一收回时刻需要重复多次选择和配置，容易漏配、配错或产生不同收回时间。现有后端已提供按客户+人员维度的创建/更新接口和六项整组覆盖语义，前端可在不新增批量接口、不引入跨人原子事务的前提下完成多选统一配置。

## What Changes

- 移动端客户详情的“添加授权人员”入口改为复用现有顶部已选人员标签可叉移除的树形人员选择器，支持跨部门/搜索多选；选择列表初始为空，只显示本次新选择的人员，不预标记或预选当前已授权人员。
- 选择多人确认后进入统一配置弹窗，显示本次选择的人员，共用六个权限开关（联系方式、地址、备注、会员权益、活动参与次数、未中奖次数）和同一个收回时刻；收回时刻初始/清空为“长期有效”（`null`），保留现有长期有效与显式清空语义，选定时复用现有 APP 日期时间选择器。
- 提交时按选中员工逐个调用现有接口，不使用新 batch 接口，也不把多人写入做成原子事务：先以整组六开关+统一收回时刻 `POST` 创建；若返回 `409`（已存在有效授权或并发创建），改为对该员工 `PUT` 更新并显式提交同一整组六开关与统一收回时刻（含显式 `null` 清空为长期有效），覆盖原授权组。返回 `404`、`400`、网络失败等不自动回滚已成功员工，也不自动重建被收回的授权；逐人记录成功/失败，界面明确列出成功人员与失败人员及原因，并允许只重试未成功人员、复用同一配置草稿。
- 保留现有单人编辑、单人收回、授权名单分页、有效关系过滤、失权/切换客户隔离、创建/编辑/收回既有接口与后端行为不变；不写业务代码到本次规划范围。
- 更新 `frontend--field-customer-detail` 规格，明确多选入口、统一配置、逐人写入、部分失败可见与仅重试剩余人员的可观察行为；无需修改后端规格或 OpenAPI。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

- `frontend--field-customer-detail`: 新增移动端客户授权批量配置交互与逐人 create/update（含 409 转 update、部分成功/失败明示与仅重试剩余人员）要求；保持单人编辑/收回、长期有效收回时间与既有权限/失权语义。

## Impact

- 前端：`pandora_actions/lib/field/features/customer/widgets/customer_user_access_section.dart` 及对应客户授权 widget 测试/预览；复用 `pandora_actions/lib/core/people_lookup/people_lookup_page.dart` 现有选择模式与顶部可移除标签，复用 `CustomerRepository.createCustomerUser`/`setCustomerUser`、现有日期时间选择器与错误提示，不新增公开 API、生成客户端或业务后端代码。
- 后端：不改接口、DTO、数据库、事务边界或权限矩阵；依赖既有 `POST /api/customers/{id}/users`（有效重复 409）与 `PUT /api/customers/{id}/users/{userId}`（六项整组覆盖、收回时间显式 null 清空、缺失/到期 404）。
- 文档与测试：仅新增/修改本 change 的 proposal、`frontend--field-customer-detail` delta spec、design、test-plan；实现阶段按测试计划补充 Flutter widget/交互测试，不改 OpenAPI 契约。
